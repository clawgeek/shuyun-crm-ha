"""
CRM 领域模型骨架（示例）
对应 sql/schema.sql 中的核心实体；生产环境建议用 ORM（SQLAlchemy/MyBatis 等）落地。
"""
from __future__ import annotations
from dataclasses import dataclass, field
from datetime import datetime, date
from decimal import Decimal


@dataclass
class Lead:
    id: int | None
    tenant_id: int
    source: str | None
    name: str
    company: str | None
    phone: str | None
    email: str | None
    score: int = 0
    status: str = "new"          # new/assigned/converted/lost
    owner_id: int | None = None
    public_pool: int = 0
    remark: str | None = None
    created_at: datetime | None = None
    updated_at: datetime | None = None


@dataclass
class Customer:
    id: int | None
    tenant_id: int
    lead_id: int | None
    company: str
    level: str | None
    tag: str | None
    owner_id: int
    status: str = "active"
    industry: str | None = None
    address: str | None = None
    remark: str | None = None


@dataclass
class Contact:
    id: int | None
    tenant_id: int
    customer_id: int
    name: str
    title: str | None = None
    phone: str | None = None
    email: str | None = None
    preference: str | None = None
    owner_id: int | None = None


@dataclass
class Opportunity:
    id: int | None
    tenant_id: int
    customer_id: int
    name: str
    stage: str = "contact"       # contact/need/quote/negotiate/won/lost
    amount: Decimal = Decimal("0")
    probability: int = 0
    expected_date: date | None = None
    owner_id: int = 0
    win_reason: str | None = None


@dataclass
class Quote:
    id: int | None
    tenant_id: int
    opportunity_id: int
    quote_no: str
    version: int = 1
    total_amount: Decimal = Decimal("0")
    discount: Decimal = Decimal("0")
    status: str = "draft"
    valid_until: date | None = None
    owner_id: int | None = None


@dataclass
class Contract:
    id: int | None
    tenant_id: int
    customer_id: int
    opportunity_id: int | None
    quote_id: int | None
    contract_no: str
    title: str
    amount: Decimal = Decimal("0")
    status: str = "pending"
    approve_state: str | None = None
    sign_date: date | None = None
    expire_date: date | None = None
    file_url: str | None = None
    owner_id: int | None = None


@dataclass
class Payment:
    id: int | None
    tenant_id: int
    contract_id: int
    plan_amount: Decimal = Decimal("0")
    paid_amount: Decimal = Decimal("0")
    pay_date: date | None = None
    status: str = "planned"
    invoice_no: str | None = None
    remark: str | None = None
    owner_id: int | None = None


@dataclass
class Activity:
    id: int | None
    tenant_id: int
    customer_id: int | None
    contact_id: int | None
    opportunity_id: int | None
    type: str                     # call/visit/wechat/sms/todo
    channel: str | None = None
    direction: str | None = None
    content: str | None = None
    next_action: str | None = None
    activity_time: datetime | None = None
    owner_id: int = 0


@dataclass
class CallRecord:
    """话务集成回写的通话记录 / CDR。"""
    id: int | None
    tenant_id: int
    activity_id: int | None
    customer_id: int | None
    contact_id: int | None
    owner_id: int | None
    direction: str                 # inbound/outbound
    caller: str | None = None
    callee: str | None = None
    start_time: datetime | None = None
    answer_time: datetime | None = None
    end_time: datetime | None = None
    duration_sec: int = 0
    status: str | None = None     # answered/noanswer/busy/failed
    hangup_cause: str | None = None
    recording_url: str | None = None
    recording_dur: int = 0
    intent_tag: str | None = None
    sip_call_id: str | None = None
    engine_node: str | None = None


@dataclass
class Ticket:
    id: int | None
    tenant_id: int
    customer_id: int | None
    contact_id: int | None
    call_record_id: int | None
    category: str | None = None
    title: str = ""
    description: str | None = None
    priority: str = "normal"
    status: str = "open"
    assignee_id: int | None = None
    sla_deadline: datetime | None = None
    satisfaction: int | None = None
