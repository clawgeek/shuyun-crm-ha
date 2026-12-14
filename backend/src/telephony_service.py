"""
话务集成服务骨架（telephony-svc）
职责：
1. 对接 FreeSWITCH/openSIPS 事件（WebSocket/Event Socket/CDR 回调）。
2. 组装 CallRecord，经 Kafka 持久化后回写 CRM（幂等，按 sip_call_id 去重）。
3. 通话结束后上传录音到对象存储，回写 recording_url。
4. 对外提供坐席拨号、状态同步、通话记录查询接口。

说明：以下为结构示例，消息中间件/存储/事件客户端需按实际技术栈接入。
"""
from __future__ import annotations
import json
import logging
from dataclasses import asdict
from datetime import datetime

from models import CallRecord, Activity, Ticket

logger = logging.getLogger("telephony-svc")

# 事件 topic（Kafka）
TOPIC_CDR = "crm.call-record"
TOPIC_ACTIVITY = "crm.activity"
TOPIC_TICKET = "crm.ticket"

# 挂断原因映射：FreeSWITCH hangup_cause → CRM 状态
HANGUP_MAP = {
    "NORMAL_CLEARING": "answered",
    "NO_ANSWER": "noanswer",
    "BUSY": "busy",
    "CALL_REJECTED": "busy",
    "FAILURE": "failed",
    "NETWORK_OUTOFORDER": "failed",
}


class TelephonyService:
    def __init__(self, event_bus, record_repo, storage):
        self.events = event_bus          # Kafka 生产者/消费者抽象
        self.records = record_repo       # CallRecord 仓储
        self.storage = storage           # 对象存储（录音上传）

    # ---------- 事件接入：通话状态变化 ----------
    def handle_channel_event(self, raw: dict) -> None:
        """接收 FreeSWITCH 事件（CHANNEL_CREATE/ANSWER/HANGUP 等）。"""
        sip_call_id = raw.get("sip_call_id") or raw.get("Unique-Id")
        event_name = raw.get("Event-Name", "")
        logger.info("FS event %s call=%s", event_name, sip_call_id)

        if event_name == "CHANNEL_HANGUP":
            self._finalize_call(raw, sip_call_id)

    def _finalize_call(self, raw: dict, sip_call_id: str | None) -> None:
        record = self._build_record(raw, sip_call_id)
        # 幂等：同一 sip_call_id 只落一条 CDR
        if self.records.exists_sip_call(sip_call_id):
            logger.info("duplicate cdr ignored: %s", sip_call_id)
            return

        # 录音上传（若存在本地录音文件）
        local_recording = raw.get("recording_path")
        if local_recording:
            record.recording_url = self.storage.upload(local_recording, prefix="recordings")
            record.recording_dur = self._estimate_duration(record)

        self.records.save(record)
        # 异步事件：驱动跟进记录、意向标签、报表统计
        self.events.publish(TOPIC_CDR, asdict(record))
        self._sync_activity(record)

    def _build_record(self, raw: dict, sip_call_id: str | None) -> CallRecord:
        start = self._parse_dt(raw.get("Caller-Created-Time"))
        answer = self._parse_dt(raw.get("Answer-Time"))
        end = self._parse_dt(raw.get("End-Time"))
        duration = self._sec_between(answer, end)
        cause = raw.get("Hangup-Cause", "")
        return CallRecord(
            id=None,
            tenant_id=int(raw.get("tenant_id", 0)),
            activity_id=None,
            customer_id=raw.get("customer_id"),
            contact_id=raw.get("contact_id"),
            owner_id=raw.get("agent_id"),
            direction=raw.get("direction", "outbound"),
            caller=raw.get("Caller-Caller-ID-Number"),
            callee=raw.get("Caller-Destination-Number"),
            start_time=start,
            answer_time=answer,
            end_time=end,
            duration_sec=duration,
            status=HANGUP_MAP.get(cause, "failed"),
            hangup_cause=cause,
            recording_url=None,
            recording_dur=0,
            intent_tag=raw.get("intent_tag"),
            sip_call_id=sip_call_id,
            engine_node=raw.get("engine_node"),
        )

    def _sync_activity(self, record: CallRecord) -> None:
        """通话记录回写为跟进活动，关联客户/商机。"""
        activity = Activity(
            id=None,
            tenant_id=record.tenant_id,
            customer_id=record.customer_id,
            contact_id=record.contact_id,
            opportunity_id=None,
            type="call",
            channel="电话",
            direction=record.direction,
            content=f"通话 {record.duration_sec}s，状态：{record.status}",
            next_action=None,
            activity_time=record.start_time,
            owner_id=record.owner_id or 0,
        )
        self.events.publish(TOPIC_ACTIVITY, asdict(activity))

    # ---------- 对外接口示例 ----------
    def make_call(self, agent_id: int, customer_id: int, callee: str) -> dict:
        """坐席点击拨号：请求电话引擎发起外呼（经 openSIPS/FreeSWITCH）。"""
        # 实际通过 ESL/REST 下发拨号指令；此处返回受理结果骨架
        return {
            "agent_id": agent_id,
            "customer_id": customer_id,
            "callee": callee,
            "status": "accepted",
            "direction": "outbound",
        }

    def list_records(self, tenant_id: int, customer_id: int | None = None,
                     page: int = 1, size: int = 20) -> dict:
        return self.records.page(tenant_id, customer_id, page, size)

    # ---------- 时间工具 ----------
    @staticmethod
    def _parse_dt(v) -> datetime | None:
        if not v:
            return None
        if isinstance(v, datetime):
            return v
        for fmt in ("%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S", "%s"):
            try:
                return datetime.strptime(str(v), fmt)
            except ValueError:
                continue
        return None

    @staticmethod
    def _sec_between(a: datetime | None, b: datetime | None) -> int:
        if not a or not b:
            return 0
        return max(0, int((b - a).total_seconds()))

    @staticmethod
    def _estimate_duration(record: CallRecord) -> int:
        return record.duration_sec
