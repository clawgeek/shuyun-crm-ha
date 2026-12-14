# 亿销云 CRM · 高可用架构与电话接入方案

![亿销云 CRM Banner](docs/assets/banner.png)

> 面向销售团队的企业客户经营一体化平台：电话集成（SIP/呼叫中心）、客户资产沉淀、销售全流程闭环（线索 → 回款），并按高可用（HA）标准规划冗余、故障转移与可观测性。
>
> 本仓库提供**架构设计文档 + 部署配置 + 后端代码骨架**，可作为二次开发起点。所有业务与话务数据均为示例，落地需接入合规运营商线路与真实业务系统。

## ✨ 核心能力

- **电话集成**：openSIPS 信令负载均衡 + FreeSWITCH/Asterisk 通话引擎 + RTPProxy 媒体中继与旁路录音；CDR 经消息队列持久化回写 CRM。
- **销售全流程（L2C）**：线索、客户、联系人、商机、报价、合同、回款、跟进活动、通话记录、工单、报表 BI。
- **客户资产保护**：客户归属企业，沟通留痕，敏感行为预警，员工交接不流失客户关系。
- **高可用架构**：双可用区双活、无状态多副本跨区反亲和、数据库主从读写分离、缓存/消息/存储多副本、监控告警与故障转移手册。
- **可观测性**：指标、日志、链路追踪；话务看板（并发、接通率、时长、掉线率）。

## 📐 架构总览

```
运营商 SIP 中继 / 400 号码
        │  SIP
        ▼
   openSIPS（SIP 负载均衡 · 注册鉴权 · 健康摘除）
        │  SIP
        ├──► FreeSWITCH 引擎 A（录音 / 队列 / IVR / 外呼）
        └──► FreeSWITCH 引擎 B（热备，故障接管）
        │  RTP
        ▼
   RTPProxy 集群（媒体中继 · 旁路 fork 录音）
        │  录音文件 / CDR 事件
        ▼
   对象存储（录音归档） + Kafka（CDR / 跟进 / 通知事件）
        │
        ▼
   CRM 业务服务（呼叫控制 · 通话回写 · 报表 · 坐席状态）
```

### 分层部署（双 AZ 高可用）

| 层级 | 组件 | 高可用措施 |
|---|---|---|
| 接入层 | SLB/ALB、APISIX/Nginx | 双 AZ 负载均衡，健康检查自动摘除，SSL 终止 |
| 应用层 | 客户/商机/合同/话务集成等微服务 | 无状态多副本，跨 AZ 反亲和，HPA 弹性扩缩，Session 入 Redis |
| 中间件 | Redis、Kafka、Elasticsearch、对象存储 | 集群/多副本，自动故障转移，跨 AZ 冗余 |
| 数据层 | MySQL 主从 | 读写分离，GTID 复制，定时备份与恢复演练 |
| 电话层 | openSIPS、FreeSWITCH、RTPProxy | 信令前端负载与摘除，双引擎热备，旁路录音落对象存储 |
| 可观测 | Prometheus/Grafana、ELK/Loki、OpenTelemetry | 指标/日志/链路三位一体，分级告警 |

## 📂 仓库结构

```
.
├── README.md                         # 本说明（架构设计总览）
├── docker-compose.ha.yml             # 演示/预发高可用编排（MySQL主从、Redis、Kafka、FS、RTPProxy、应用多副本）
├── config/
│   ├── opensips/                     # openSIPS SIP 路由与健康检查配置示例
│   ├── freeswitch/                   # FreeSWITCH 拨号方案 / 录音配置示例
│   └── rtpproxy/                     # RTPProxy 媒体中继 / 录音 fork 配置示例
├── deploy/
│   ├── k8s/crm-backend.yaml          # K8s Deployment / Service / HPA 清单（跨 AZ 反亲和）
│   ├── nginx/nginx.conf              # Nginx 负载均衡与 WebSocket 示例
│   └── ha-ops.md                     # 备份、切换、巡检、监控与上线检查手册
├── backend/src/
│   ├── models.py                     # 领域模型骨架（全模块实体）
│   ├── telephony_service.py          # 话务集成服务（事件接入、CDR 回写、录音上传、拨号）
│   └── event_consumer.py             # 事件消费者（CDR/跟进/工单落地，幂等去重）
├── sql/
│   └── schema.sql                    # 全模块建表 DDL 骨架
└── docs/assets/banner.png            # README 横幅图
```

## 🚀 快速开始（演示环境）

> 下列命令用于本地/预发验证拓扑与依赖；生产建议 K8s 部署（见 `deploy/k8s`）。占位密码、IP 均为演示值，禁止直接用于生产。

```bash
# 1. 进入仓库目录
cd 亿销云-HA架构

# 2. 启动整套演示编排（MySQL 主从 / Redis / Kafka / openSIPS / FreeSWITCH×2 / RTPProxy / CRM 应用）
docker compose -f docker-compose.ha.yml up -d

# 3. 查看服务状态与日志
docker compose -f docker-compose.ha.yml ps
docker compose -f docker-compose.ha.yml logs -f crm-app-1
```

## 🔌 电话内核选型参考

| 方案 | 电话内核 | 技术栈 | 适用场景 |
|---|---|---|---|
| **FreeIPCC** | FreeSWITCH + OpenSIPS | Java/Spring Boot + Python，React/AntD | 全渠道客服（电话+短信+社媒+邮件+网页+工单） |
| **SmartCall** | Asterisk 22 + PJSIP | Java 21 / Spring Boot 3 + Python(LiveKit) | 电话能力嵌入既有 Java CRM、AI 智能外呼/IVR |
| **VICIdial** | Asterisk | 外呼预测拨号、呼入队列、Web 坐席 | 大规模外呼电销团队 |
| **openSIPS** | SIP 代理 | 高性能信令路由/鉴权/负载均衡 | 多通话引擎前的 SIP 负载与容灾 |
| **RTPProxy** | RTP 中继 | NAT 穿越、媒体 fork、SIPREC | 媒体 relay、旁路录音、WebRTC 互通 |
| **VoIPmonitor** | 旁路抓包 | SIP/RTP 解析、CDR、MOS 音质评分 | 通话质量监控与合规留痕 |

## 🗄️ 数据模型（核心实体关系）

```
Lead 1──N Customer 1──N Contact
                │
                ├──N Opportunity 1──N Quote 1──N Contract 1──N Payment
                │
                ├──N Activity（通话/拜访/微信/短信/待办）
                └──N Ticket
Activity 1──N CallRecord（号码/方向/时长/录音/渠道/意向）
```

完整建表语句见 [`sql/schema.sql`](sql/schema.sql)。

## 📊 高可用指标（建议目标）

| 指标 | 目标 |
|---|---|
| 系统可用性 | ≥ 99.9%（双 AZ），核心交易 ≥ 99.95% |
| 故障切换 | 应用节点秒级摘除；数据库主备切换分钟级以内 |
| 数据丢失 | RPO ≤ 1 分钟（Binlog 同步）；录音/附件多副本 |
| 接口响应 | 列表/详情 P95 < 500ms；报表异步生成 |
| 话务 | 并发通话按容量规划；接通率、掉线率纳入监控看板 |

## ⚠️ 合规与使用提醒

1. **线路资质**：开源电话内核只提供信令与媒体能力，对外呼叫需接入合规运营商 SIP 中继/400 号码，并遵守当地通信管理规定。
2. **录音合规**：通话录音需告知对方并取得同意，敏感数据加密存储、权限可控、保留期限合规。
3. **AI 外呼**：机器人外呼受营销通信规范约束，号码标识、拒接退订、时段限制需纳入业务流程。
4. **许可核对**：二次开发前核对各仓库 LICENSE（AGPL/GPL/MPL/Apache），商用闭源场景注意开源传染性条款。
5. **代码范围**：本仓库为架构设计与代码骨架，业务字段、校验、鉴权与真实中间件接入需按实际产品补齐。

## 📜 License

示例骨架代码按项目实际开源许可发布；引用的第三方开源组件遵循其各自 LICENSE。
