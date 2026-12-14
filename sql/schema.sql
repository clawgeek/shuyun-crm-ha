-- ============================================================
-- 亿销云 CRM 全模块建表 DDL 骨架（MySQL 8.x / InnoDB / utf8mb4）
-- 说明：字段为示例骨架，上线前按业务补齐索引、约束、字典与审计字段。
-- 多租户：tenant_id 隔离；所有业务表均含 created_at/updated_at 审计时间。
-- ============================================================

CREATE TABLE IF NOT EXISTS tenant (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  name          VARCHAR(120) NOT NULL,
  status        TINYINT DEFAULT 1 COMMENT '1启用 0停用',
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) COMMENT='租户';

CREATE TABLE IF NOT EXISTS sys_user (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  username      VARCHAR(64) NOT NULL,
  real_name     VARCHAR(64) NOT NULL,
  role_code     VARCHAR(32) NOT NULL COMMENT 'admin/manager/agent/service',
  dept_name     VARCHAR(64),
  phone         VARCHAR(20),
  status        TINYINT DEFAULT 1,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uk_tenant_user (tenant_id, username),
  KEY idx_tenant (tenant_id)
) COMMENT='系统用户/坐席';

-- ---------- 线索 ----------
CREATE TABLE IF NOT EXISTS lead (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  source        VARCHAR(32) COMMENT '来源：广告/转介绍/展会/官网...',
  name          VARCHAR(64) NOT NULL,
  company       VARCHAR(120),
  phone         VARCHAR(20),
  email         VARCHAR(120),
  score         INT DEFAULT 0 COMMENT '线索评分',
  status        VARCHAR(20) DEFAULT 'new' COMMENT 'new/assigned/converted/lost',
  owner_id      BIGINT COMMENT '归属坐席',
  public_pool   TINYINT DEFAULT 0 COMMENT '是否公海',
  remark        TEXT,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_tenant_owner (tenant_id, owner_id),
  KEY idx_phone (phone)
) COMMENT='线索';

-- ---------- 客户 ----------
CREATE TABLE IF NOT EXISTS customer (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  lead_id       BIGINT,
  company       VARCHAR(120) NOT NULL,
  level         VARCHAR(16) COMMENT 'A/B/C',
  tag           VARCHAR(255) COMMENT '标签，逗号分隔',
  owner_id      BIGINT NOT NULL COMMENT '归属企业/坐席',
  status        VARCHAR(20) DEFAULT 'active' COMMENT 'active/follow/void',
  industry      VARCHAR(64),
  address       VARCHAR(255),
  remark        TEXT,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_tenant_owner (tenant_id, owner_id),
  KEY idx_company (company)
) COMMENT='客户（公司档案）';

-- ---------- 联系人 ----------
CREATE TABLE IF NOT EXISTS contact (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  customer_id   BIGINT NOT NULL,
  name          VARCHAR(64) NOT NULL,
  title         VARCHAR(64) COMMENT '职务',
  phone         VARCHAR(20),
  email         VARCHAR(120),
  preference    VARCHAR(255) COMMENT '偏好/关注点',
  owner_id      BIGINT,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_customer (customer_id),
  KEY idx_phone (phone)
) COMMENT='联系人';

-- ---------- 商机 ----------
CREATE TABLE IF NOT EXISTS opportunity (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  customer_id   BIGINT NOT NULL,
  name          VARCHAR(120) NOT NULL,
  stage         VARCHAR(20) COMMENT 'contact/need/quote/negotiate/won/lost',
  amount        DECIMAL(14,2) DEFAULT 0,
  probability   INT DEFAULT 0 COMMENT '成交概率 %',
  expected_date DATE COMMENT '预计成交日',
  owner_id      BIGINT NOT NULL,
  win_reason    VARCHAR(255),
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_customer (customer_id),
  KEY idx_owner_stage (owner_id, stage)
) COMMENT='商机';

-- ---------- 报价 ----------
CREATE TABLE IF NOT EXISTS quote (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  opportunity_id BIGINT NOT NULL,
  quote_no      VARCHAR(32) NOT NULL,
  version       INT DEFAULT 1,
  total_amount  DECIMAL(14,2) DEFAULT 0,
  discount      DECIMAL(5,2) DEFAULT 0,
  status        VARCHAR(20) DEFAULT 'draft' COMMENT 'draft/sent/accepted/rejected',
  valid_until   DATE,
  owner_id      BIGINT,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uk_quote_no (tenant_id, quote_no),
  KEY idx_opp (opportunity_id)
) COMMENT='报价单';

-- ---------- 合同 ----------
CREATE TABLE IF NOT EXISTS contract (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  customer_id   BIGINT NOT NULL,
  opportunity_id BIGINT,
  quote_id      BIGINT,
  contract_no   VARCHAR(32) NOT NULL,
  title         VARCHAR(120) NOT NULL,
  amount        DECIMAL(14,2) DEFAULT 0,
  status        VARCHAR(20) DEFAULT 'pending' COMMENT 'pending/approved/effective/expired/terminated',
  approve_state VARCHAR(20) COMMENT '审批中/通过/驳回',
  sign_date     DATE,
  expire_date   DATE,
  file_url      VARCHAR(512) COMMENT '合同附件对象存储地址',
  owner_id      BIGINT,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uk_contract_no (tenant_id, contract_no),
  KEY idx_customer (customer_id)
) COMMENT='合同';

-- ---------- 回款 ----------
CREATE TABLE IF NOT EXISTS payment (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  contract_id   BIGINT NOT NULL,
  plan_amount   DECIMAL(14,2) DEFAULT 0,
  paid_amount   DECIMAL(14,2) DEFAULT 0,
  pay_date      DATE,
  status        VARCHAR(20) DEFAULT 'planned' COMMENT 'planned/paid/overdue',
  invoice_no    VARCHAR(32),
  remark        VARCHAR(255),
  owner_id      BIGINT,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_contract (contract_id),
  KEY idx_status (status)
) COMMENT='回款计划/到账';

-- ---------- 跟进活动（通话/拜访/微信/短信/待办） ----------
CREATE TABLE IF NOT EXISTS activity (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  customer_id   BIGINT,
  contact_id    BIGINT,
  opportunity_id BIGINT,
  type          VARCHAR(20) NOT NULL COMMENT 'call/visit/wechat/sms/todo',
  channel       VARCHAR(20) COMMENT '微信/企微/电话/短信',
  direction     VARCHAR(10) COMMENT 'inbound/outbound',
  content       TEXT,
  next_action   VARCHAR(255) COMMENT '下一步行动',
  activity_time DATETIME,
  owner_id      BIGINT NOT NULL,
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_customer_time (customer_id, activity_time),
  KEY idx_owner (owner_id)
) COMMENT='跟进/活动记录';

-- ---------- 通话记录（话务集成回写） ----------
CREATE TABLE IF NOT EXISTS call_record (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  activity_id   BIGINT,
  customer_id   BIGINT,
  contact_id    BIGINT,
  owner_id      BIGINT COMMENT '接/呼坐席',
  direction     VARCHAR(10) NOT NULL COMMENT 'inbound/outbound',
  caller        VARCHAR(20),
  callee        VARCHAR(20),
  start_time    DATETIME,
  answer_time   DATETIME,
  end_time      DATETIME,
  duration_sec  INT DEFAULT 0,
  status        VARCHAR(20) COMMENT 'answered/noanswer/busy/failed',
  hangup_cause  VARCHAR(64),
  recording_url VARCHAR(512) COMMENT '录音对象存储地址',
  recording_dur INT DEFAULT 0,
  intent_tag    VARCHAR(20) COMMENT 'high/understanding/follow',
  sip_call_id   VARCHAR(80),
  engine_node   VARCHAR(64) COMMENT '产生通话的 FreeSWITCH 节点',
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY idx_tenant_time (tenant_id, start_time),
  KEY idx_owner (owner_id),
  KEY idx_sip_call (sip_call_id)
) COMMENT='通话记录/CDR';

-- ---------- 工单 ----------
CREATE TABLE IF NOT EXISTS ticket (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT NOT NULL,
  customer_id   BIGINT,
  contact_id    BIGINT,
  call_record_id BIGINT,
  category      VARCHAR(64),
  title         VARCHAR(120) NOT NULL,
  description   TEXT,
  priority      VARCHAR(16) DEFAULT 'normal',
  status        VARCHAR(20) DEFAULT 'open' COMMENT 'open/processing/closed/satisfied',
  assignee_id   BIGINT,
  sla_deadline  DATETIME,
  satisfaction  INT COMMENT '满意度评分',
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_customer (customer_id),
  KEY idx_status (status)
) COMMENT='客服工单';

-- ---------- 操作审计 ----------
CREATE TABLE IF NOT EXISTS audit_log (
  id            BIGINT PRIMARY KEY AUTO_INCREMENT,
  tenant_id     BIGINT,
  user_id       BIGINT,
  action        VARCHAR(64),
  target_type   VARCHAR(32),
  target_id     VARCHAR(32),
  detail        JSON,
  ip            VARCHAR(45),
  created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY idx_tenant_time (tenant_id, created_at)
) COMMENT='操作审计日志';
