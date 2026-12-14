"""
事件消费者骨架：消费 Kafka 话务/跟进/工单事件，落地 CRM 并驱动后续流程。
幂等原则：按业务唯一键（sip_call_id / activity 幂等键）去重；消费失败重试 + 死信队列。
"""
from __future__ import annotations
import logging

from models import CallRecord, Activity, Ticket

logger = logging.getLogger("event-consumer")


class CrmEventConsumer:
    def __init__(self, event_bus, record_repo, activity_repo, ticket_repo, storage):
        self.events = event_bus
        self.records = record_repo
        self.activities = activity_repo
        self.tickets = ticket_repo
        self.storage = storage

    def subscribe(self) -> None:
        self.events.subscribe("crm.call-record", self.on_call_record)
        self.events.subscribe("crm.activity", self.on_activity)
        self.events.subscribe("crm.ticket", self.on_ticket)

    def on_call_record(self, payload: dict) -> None:
        record = CallRecord(**payload)
        if self.records.exists_sip_call(record.sip_call_id):
            return
        self.records.save(record)
        logger.info("cdr saved: %s dur=%ss", record.sip_call_id, record.duration_sec)

    def on_activity(self, payload: dict) -> None:
        activity = Activity(**payload)
        self.activities.save(activity)
        # 可在此触发：待办提醒、意向评分、SOP 下一步建议

    def on_ticket(self, payload: dict) -> None:
        ticket = Ticket(**payload)
        self.tickets.save(ticket)
        # 呼入建工单后：分配坐席、SLA 计时、满意度回访
