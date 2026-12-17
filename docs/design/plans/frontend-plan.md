# 前端权限收口 + 数据库设计 计划书

> **给执行者：** 按任务逐条执行，步骤用 `- [ ]` 跟踪。数据库设计部分为纯文档产出，不写代码。

**目标：** ① 前端依据 `/users/me` 下发的权限码收口菜单与按钮，统一处理 403；② 产出全平台数据库设计文档（概念类图 + 物理 ER 模型），作为后续模块落地的唯一数据模型基线。

**架构：** 前端沿用现有 React 19 + Vite 工程，不引入新状态库——`DashboardLayout` 顶层请求 `/users/me`，权限码经 Context 下发；按钮/菜单按权限码条件渲染（体验层），接口 403 由 `apiClient` 统一 toast（安全边界在后端）。静态 UI 原型已存在于 `docs/ui/v1~v9_*.html`（HTML+CSS+JS），本计划只补齐权限相关的页面行为说明，不改原型视觉。

**技术栈：** React 19、TypeScript strict、shadcn/Radix、Context；文档用 Mermaid（类图 / ER 图）。

**Spec：** `docs/prd/PROJECT_SPEC_V2.md` §2.6（前端配套）；数据库模型参照 `src/modules/*/model.py` 现状（概念）与 SQLite/MySQL 表结构（物理）。

## 全局约束

- 不引入新状态库（PRD §2.6 明确：沿用现有 useState/Context 方案）。
- TypeScript 严格模式：`strict`、`noUnusedLocals`、`noUnusedParameters` 均 true；组件 PascalCase 单文件一组件。
- Mock 模式（`VITE_USE_MOCK=true`）：`/me` mock 返回全量 19 条权限码，UI 全可见，行为不变。
- 隐藏只是体验层，后端 403 才是安全边界——前端不得以"隐藏按钮"替代鉴权。
- 数据库文档必须与 `src/modules/*/model.py` 实际 ORM 字段一致；PRD 预留的 `conversation:list` / `analytics:list` 本期不建表、不建权限数据。

## Review Focus

1. **权限 Context 未加载完即渲染菜单**：首屏闪烁或误隐藏——Task 1 要求加载前显示骨架/不渲染菜单项，测试场景固化。
2. **持有通配 `*` 的用户**：菜单/按钮判定必须支持通配匹配（`agent:*` 覆盖 `agent:list` 页面入口），不能只做字符串精确比较——Task 1 的判定函数单测。
3. **403 与 401 混淆**：401 应自动跳登录（现有 `AuthGuard` 行为），403 只 toast 不跳页——Task 2 固化。
4. **mock 全量权限掩盖真实缺失**：真实后端下 operator 登录，写按钮不可见且列表页"新建"入口隐藏——Task 3 用真实 token 冒烟。
5. **ER 文档与 ORM 漂移**：文档新增字段但 `model.py` 未改（或反之）——Task 4 逐字段核对。

---

## Task 1：权限 Context 与判定工具

**文件：**
- 修改：`app/src/layouts/DashboardLayout.tsx`（顶层请求 `/api/v1/users/me`，权限码入 Context）
- 新建：`app/src/hooks/usePermissions.tsx`（`PermissionsProvider` + `useHasPermission(code: string): boolean`，内含通配匹配：精确 / `module:*` / `*`，与 PRD §2.3 一致）

- [ ] 步骤 1：实现 `useHasPermission`：输入权限码集合 P 与目标码，返回 `P 含 code` 或 `P 含 module:*`（module = code 冒号前段）或 `P 含 "*"`。
- [ ] 步骤 2：`DashboardLayout` 挂载时请求 `/me`（真实模式；mock 模式直接取全量 19 码）；加载完成前侧边栏渲染骨架占位，不渲染权限敏感菜单项。
- [ ] 步骤 3：验证：`npm run lint` 0 错；`npm run build` 成功。
- [ ] 步骤 4：提交。`git commit -m "前端权限Context与通配判定工具"`

## Task 2：`apiClient` 403 统一处理

**文件：**
- 修改：`app/src/services/api/client.ts`（`app/src/services/` 中的 `apiClient`）

- [ ] 步骤 1：现状核对（审查发现，勿照字面跳过）：`client.ts:25` 现有跳转逻辑看的是 **HTTP status === 401**；而后端 401（`BizException`）实际是 **HTTP 200 + body `code=401`**（`src/core/exceptions.py` 处理器恒返 200）——即"登录态中途 token 过期"场景现有前端不会跳登录。本任务在两处分支：body `code === 401` → 清除本地 token 并跳登录（与现有 HTTP 401 分支同路径）；body `code === 403` → `toast("没有权限执行此操作")`（toast 沿用现有组件，不新造轮子），不跳页。
- [ ] 步骤 2：验证：`npm run build` 成功；mock 一个 body `code=403` 响应确认 toast 且不跳登录；mock `code=401` 确认清 token 跳登录。
- [ ] 步骤 3：提交。`git commit -m "apiClient统一403无权限提示，补body级401跳登录"`

## Task 3：菜单与按钮按权限码收口

**文件（修改）：** `DashboardLayout.tsx` 侧边栏菜单项 + 各列表页操作列按钮。映射（按 PRD §2.5，读入口→`list` 码，写操作→`*` 码）：

| 页面 | 菜单可见条件 | 写按钮隐藏条件（无对应 `*` 码时隐藏） |
|------|--------------|----------------------------------------|
| Agent（v2） | `agent:list` | 新建/编辑/删除/发布/回滚/启停/测试 → `agent:*` |
| 模型（v3） | `model:list` | 写操作 → `model:*` |
| Prompt（v4） | `prompt:list` | 写操作 → `prompt:*` |
| 知识库（v5） | `knowledge:list` | 上传/重试/重新索引/检索测试 → `knowledge:*` |
| 工具（v6） | `tool:list` | 写操作 → `tool:*` |
| 系统-角色 | `role:list` | 写操作 → `role:*` |
| 系统-权限 | `permission:list` | 写操作 → `permission:*` |
| 系统-用户 | `user:list` | 增/改/删 → `user:create/update/delete`；分配角色 → `role:assign` |
| 会话（v7）/统计（v8） | 不挂权限码（后端未实现，维持现状） | — |
| 系统占位菜单（API 密钥/审计日志/告警规则/系统配置，`DashboardLayout.tsx:45-53`） | **默认决策：本期不挂权限码、维持现状**（对 operator 等所有登录用户可见，页面本身无真实接口）；后端 V3 落地时随对应模块一并收口。用户可推翻此默认 | — |

- [ ] 步骤 1：逐页用 `useHasPermission` 条件渲染；删除按钮等高危操作同样受控。
- [ ] 步骤 2：冒烟：真实后端以 operator 登录 → 各列表页可看、写按钮不可见；以 admin 登录 → 全可见。
- [ ] 步骤 3：提交。`git commit -m "菜单与写操作按钮按权限码收口"`

## Task 4：数据库设计文档（概念类图 + 物理 ER）

**文件：**
- 新建：`docs/design/database/DB_DESIGN.md`

**内容结构（纯文档任务，用 Mermaid）：**
- [ ] 步骤 1：**概念模型（类图）**：`classDiagram` 覆盖现有 **13 个 ORM 实体类（9 个模块文件）**——`User ↔ Role`（多对多，经 `user_roles`）、`Role ↔ Permission`（多对多，经 `role_permissions`）、`ModelProvider → LLMModel`（一对多）、`Prompt → PromptVersion`（一对多）、`Agent → AgentVersion`（一对多，快照）、`Agent ↔ LLMModel/Prompt/Tool`（配置引用）、`KnowledgeBase → Document → Segment`、`Tool` 独立。每个类标注关键属性（与 `src/modules/*/model.py` 逐字段核对）。
- [ ] 步骤 2：**物理模型（ER 模型）**：`erDiagram` 给出全部 **15 张表**：`users`、`roles`、`permissions`、`user_roles`、`role_permissions`、`model_providers`、`models`、`prompts`、`prompt_versions`、`agents`、`agent_versions`、`knowledge_bases`、`documents`、`segments`、`tools`（表名已逐个 grep `__tablename__`/`Table(` 核对，勿照抄 PRD 简写）。标注主外键、类型（SQLite 与 MySQL 双兼容口径）、索引（仅现有索引，不新增——PRD 明令"不新增数据库索引或表"）。
- [ ] 步骤 3：**现状核对表**：文档中每个表/字段 ↔ `model.py` 实际定义，一一对应；标注 `conversation`/`analytics` 为"预留，本期不建"。
- [ ] 步骤 4：Review Focus 第 5 条——逐字段抽查核对无误后提交。`git commit -m "数据库设计文档：概念类图+物理ER模型"`
