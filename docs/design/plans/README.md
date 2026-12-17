# V2 计划书索引

基线文档：`docs/prd/PROJECT_SPEC_V2.md`（PRD V2.0，2026-12-17）。

| 计划书 | 覆盖 PRD 章节 | 内容 |
|--------|--------------|------|
| [rbac-plan.md](rbac-plan.md) | §二 全部（§2.2 授权依赖、§2.3 匹配规则、§2.4 权限码 19 条、§2.5 接口映射、§2.7 测试、§四 验收） | 后端 RBAC 授权落地：权限数据扩充 → `require_permission` 依赖 → `/users/me` 权限聚合 → 业务接口挂依赖 → 端到端测试 |
| [frontend-plan.md](frontend-plan.md) | §2.6 前端配套 + 数据库设计（概念类图 + 物理 ER 模型） | 前端权限收口（Context/通配判定/403 处理/菜单按钮隐藏）+ `docs/design/database/DB_DESIGN.md` 数据库设计文档（纯文档，不写代码） |

## 执行顺序

1. **rbac-plan.md 先行**（Task 1–5）：权限数据与后端鉴权是所有后续任务的安全边界。
2. **frontend-plan.md 随后**（Task 1–4）：Task 1–3 依赖 rbac-plan 的 Task 3（`/me` 下发权限码）；Task 4 数据库文档独立，可与前端任务并行。

## 本期范围外（PRD 明确不做）

- 智能助手（§五，仅占位，后续版本实现）。
- 会话/统计模块后端与 `conversation:list` / `analytics:list` 权限数据（§六 V3 规划；前端 v7/v8 维持 Mock）。
- API Key 管理、审计日志、告警规则、系统配置四个后端模块（V3）。
- 前端登录页、路由守卫改造（V1 已完成）。

## 全局架构约束（各计划书通用）

- 前后端分离：前端 React PC 端（无移动端/小程序）；后端 Python + FastAPI + SQLAlchemy + Pydantic。
- UI 原型：HTML + CSS + JS 静态页面（`docs/ui/v1~v9_*.html`），本 V2 增量不改视觉，仅补权限行为。
- 数据库：概念模型（类图）+ 物理模型（ER 模型），落地于 `docs/design/database/DB_DESIGN.md`。
