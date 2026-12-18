# 辰光 Agent 平台 — 全量需求说明书（Full PRD）

> 版本：V3.0　|　日期：2026-12-18
> 本文档由 **V1（`docs/PROJECT_SPEC.md`）与 V2（`docs/prd/PROJECT_SPEC_V2.md`）整合而成**：V1 提供全量架构与模块基线，V2 提供 RBAC 授权落地与智能助手占位的增量需求。V2 的增量需求已全部并入对应章节，V1 中已被 V2 修正的状态描述（"RBAC ❌ 待实现"等）以本文档为准。
> 基线文档：`docs/PROJECT_SPEC.md`（V1）、`docs/prd/PROJECT_SPEC_V2.md`（V2，整合后作为历史版本保留）。

---

## 一、项目概述

辰光Agent平台是一个**企业级 AI Agent 管理平台**，提供 Agent 全生命周期管理、知识库（RAG）管理、Prompt 工程、模型管理、工具编排、对话日志分析等能力。

### 1.1 架构总则（既定决策）

- **前后端分离**，非单体应用：
  - **前端**：React 生态（PC Web），**无**移动端（鸿蒙/Android/iOS）与微信小程序。
  - **后端**：Python 3.13 + FastAPI（异步）+ SQLAlchemy 2.0（异步）+ Pydantic v2。
- **UI 设计**：原型以 HTML + CSS + JavaScript 静态页面表达（`docs/ui/v1~v9_*.html`）；设计系统见 `docs/design/ui/ChenguangAgentDesign.md`。
- **数据库设计**：概念模型（类图）+ 物理模型（ER 模型），设计文档落地于 `docs/design/database/DB_DESIGN.md`（按 `docs/design/plans/frontend-plan.md` Task 4 执行）。
- **本地开发免 Docker**：数据库 `sqlite+aiosqlite:///./chenguang.db`（`src/core/config.py` 硬编码），缓存用 fakeredis（内存实现，接口与 Redis 一致）；`docker/docker-compose.yaml` 仅提供可选的 MySQL/Redis/MinIO 真实服务。

### 1.2 技术栈

| 层 | 技术 |
|----|------|
| 后端框架 | FastAPI + Uvicorn |
| ORM / 校验 | SQLAlchemy 2.0 async / Pydantic v2 + pydantic-settings |
| 数据库 | 本地 SQLite（aiosqlite）；可选 MySQL（asyncmy） |
| 缓存 | 本地 fakeredis；可选 Redis |
| 文件存储 | MinIO（可选，知识库文档） |
| 迁移 | Alembic |
| 前端 | React 19 + TypeScript（strict）+ Vite 7 + React Router v7 + Tailwind v4 + Shadcn/Radix |
| 前端状态 | React useState + Context（不引入全局状态库） |

### 1.3 当前开发状态（V3 基线，修正 V1/V2 历史表述）

| 层 | 状态 |
|---|---|
| 后端 — RBAC 数据模型（用户/角色/权限/认证/验证码） | ✅ 已实现（V1 完成） |
| 后端 — RBAC 授权执行层（`require_permission` + 19 条权限码 + 接口挂依赖） | ✅ 基础设施与 user 模块已落地；其余业务模块挂载进行中（计划书：`docs/design/plans/rbac-plan.md`） |
| 后端 — Agent/模型/Prompt/知识库/工具 五模块（五件套） | ✅ 已实现 |
| 前端 — 全部页面 UI + Mock 数据 | ✅ 已实现 |
| 前端 — 对接真实后端（登录、路由守卫、系统管理、业务页） | ✅ 已实现 |
| 前端 — 按权限收口（权限 Context + 菜单/按钮隐藏 + 403 统一提示） | 🔄 计划书已定稿（`docs/design/plans/frontend-plan.md` Task 1–3），实施中 |
| 会话（conversation）/统计（analytics）后端 | ❌ 未实现（V1 遗留，前端纯 Mock） |
| 智能助手 | ❌ 占位（§九），本期不实现 |

### 1.4 非目标（当前版本不做）

| 事项 | 去向 |
|------|------|
| 智能助手 | 占位（§九），后续版本实现 |
| API Key 管理、审计日志、告警规则、系统配置四个后端模块 | 下版规划（§十） |
| 会话（conversation）/统计（analytics）模块后端 | 随 V1 遗留补齐；权限映射 `conversation:list` / `analytics:list` 已预留 |
| 前端登录页、路由守卫改造 | V1 已完成，不动 |

---

## 二、目录结构

```
rongchuang-agent-platform-v4/
├── start.bat                    # 一键启动（GBK 编码 + CRLF 换行，勿改）
├── bootstrap_db.py              # 建库/迁移/损坏备份重建（start.bat 调用）
├── init_data.py                 # 演示数据 + 19 条权限 + 2 角色（幂等）
├── wait_ready.py                # 前后端就绪探测
├── .env / .env.example
├── alembic.ini + alembic/       # 数据库迁移
├── requirements.txt
├── docker/docker-compose.yaml   # 可选：MySQL/Redis/MinIO
├── src/                         # ===== 后端 =====
│   ├── main.py                  # 应用工厂：lifespan、CORS、路由注册、异常处理器
│   ├── core/                    # config / deps / exceptions / logger / 基类三件套
│   ├── infra/                   # database / redis_cache（fakeredis）/ MinIO 客户端
│   ├── middlewares/             # LoggingMiddleware
│   ├── utils/                   # jwt_utils / password_utils
│   └── modules/                 # 11 个模块（其中 9 个为完整五件套；auth/captcha 仅 service/api）
│       ├── user/  role/  permission/  auth/  captcha/
│       ├── provider/  model/  prompt/  knowledge/  tool/  agent/
├── app/                         # ===== 前端（React 19 + Vite）=====
│   └── src/
│       ├── layouts/DashboardLayout.tsx   # 主布局（权限 Context 挂载点）
│       ├── pages/                   # 模块页面
│       ├── services/                # apiClient + 各模块服务（VITE_USE_MOCK 切换）
│       ├── components/ui/           # Shadcn/Radix 组件
│       └── ...
├── docs/                        # PRD / 设计 / UI 原型
└── test/                        # pytest 后端测试
```

---

## 三、后端架构

### 3.1 分层与模块组织

每个业务模块统一五件套：

```
modules/<module>/
├── model.py        # ORM：继承 BaseModel（自带 id/created_at/updated_at）
├── schema.py       # Pydantic：XxxCreate / XxxUpdate / XxxRead
├── repository.py   # 继承 BaseRepository[Model]（CRUD + get_page 分页搜索）
├── service.py      # 业务层：校验 + ORM→Schema 转换
└── api.py          # 路由：Depends 注入 Service / 权限依赖
```

统一响应格式：

```json
{ "code": 200, "message": "success", "data": { ... } }
```

分页：`PageParams`（page/page_size/keyword）→ `PageResult`（items/total/page/page_size）。
业务异常：`BizException(code, message)` → HTTP 200 + body `code` 非 200。

### 3.2 API 路由总表（全量，含权限码）

所有路由挂载 `/api/v1` 前缀。权限码规则：**读 → `模块:list`；写（POST/PUT/DELETE 及发布/回滚/启停/测试/重试等变更）→ `模块:*`**。

> ⚠️ 状态注记：下表为**目标映射**（按 §3.6 定稿方案）。截至 V3 基线，**仅 user 模块的接口已实际挂载 `require_permission`**（9 处挂点）；agent/model/provider/prompt/role/permission/tool 模块接口尚未挂载（knowledge 仅文档上传挂有裸 `get_current_user`）。剩余挂载工作按 `docs/design/plans/rbac-plan.md` Task 4 执行。

| 前缀 | 模块 | 读接口（所需权限） | 写接口（所需权限） |
|------|------|-------------------|-------------------|
| `/auth` | 认证 | — | `POST /login`（公开） |
| `/captcha` | 验证码 | `GET /`（公开） | `POST /`（公开） |
| `/users` | 用户 | `GET /search`、`GET /`、`GET /{id}`、`GET /{id}/roles`（`user:list`）；`GET /me`（仅登录） | `POST /`（`user:create`）、`PUT /{id}`（`user:update`）、`DELETE /{id}`（`user:delete`）、`PUT /{id}/roles`（`role:assign`） |
| `/roles` | 角色 | `GET /`、`GET /search`、`GET /{id}`（`role:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`、`PUT /{id}/permissions`（`role:*`） |
| `/permissions` | 权限 | `GET /`、`GET /search`、`GET /{id}`（`permission:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`（`permission:*`） |
| `/agents` | Agent | `GET /`、`GET /{id}`、`GET /{id}/versions`（`agent:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`、`POST /{id}/start`、`POST /{id}/stop`、`POST /{id}/publish`、`POST /{id}/rollback`（`agent:*`） |
| `/models` | 模型 | `GET /`、`GET /{id}`（`model:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`（`model:*`） |
| `/providers` | 供应商 | `GET /`、`GET /{id}`（`model:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`、`POST /{id}/test`（`model:*`） |
| `/prompts` | Prompt | `GET /`、`GET /{id}`、`GET /{id}/versions`（`prompt:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`、`POST /{id}/publish`、`POST /{id}/rollback`（`prompt:*`） |
| `/knowledge-bases` | 知识库 | `GET /`、`GET /{id}`、文档/分段/检索配置查询（`knowledge:list`） | 创建/配置更新/删除、文档上传/删除/重试、分段编辑/删除、检索测试（`knowledge:*`） |
| `/tools` | 工具 | `GET /`、`GET /{id}`（`tool:list`） | `POST /`、`PUT /{id}`、`DELETE /{id}`、`POST /{id}/enable`、`POST /{id}/disable`、`POST /{id}/test`（`tool:*`） |

> 注：供应商（`/providers`）按"模型管理的组成部分"归并入 `model:list` / `model:*`，不单独设权限码。

### 3.3 认证（现状确认，无改动）

| 项 | 现状 |
|----|------|
| 登录接口 | `POST /api/v1/auth/login`（账号 + 密码 bcrypt + 4 位图形验证码，缓存 5 分钟过期） |
| 令牌 | JWT（HS256，30 分钟有效），`Authorization: Bearer <token>` |
| 接口校验 | `get_current_user`（`src/core/deps.py`）：解析 token → 查 User → 校验 `is_active`；失败抛 `BizException(code=401)` |
| 前端 | 登录页、`AuthGuard` 路由守卫、401 自动跳登录均已对接 |

### 3.4 授权核心：`require_permission` 依赖

在 `src/core/deps.py` 中实现，作为 `get_current_user` 之上的第二道闸：

```python
def require_permission(code: str):
    """返回 FastAPI 依赖：校验当前用户是否持有权限码 code，否则 403"""
    async def checker(user: User = Depends(get_current_user)):
        if not has_permission(user, code):
            raise BizException(code=403, message="没有权限执行此操作")
        return user
    return checker
```

- 鉴权失败：`BizException(code=403)`，HTTP 状态仍为 200，body `{"code": 403, "message": "没有权限...", "data": null}`。
- 配套聚合：`User.permissions` 属性（各角色权限码去重排序）；`GET /users/me` 的 `UserRead.permissions` 下发该集合，供前端收口。

### 3.5 权限匹配规则

1. **超管直通**：`user.is_superuser == True` → 放行所有权限码，不查库。
2. **通配匹配**：权限码集合 P（`user.roles[*].permissions[*].code`，selectin 加载无额外查询）满足任一即放行：
   - P 含目标码 `code`（精确，如 `user:delete`）；
   - P 含同模块通配 `module:*`（如 `agent:*` 放行 `agent:list`、`agent:*`）；
   - P 含全局通配 `*`。
3. 匹配在 Python 内存中完成（一次请求内），不新增数据库索引或表。

### 3.6 权限码体系（19 条目录）

命名 `模块:动作`；`*` = 模块写操作/管理权，`list` = 查看权。

| 模块 | 查看 | 写操作 |
|------|------|-------|
| user | `user:list` | `user:create` / `user:update` / `user:delete` / `role:assign` |
| role | `role:list` | `role:*` |
| permission | `permission:list` | `permission:*` |
| agent | `agent:list` | `agent:*` |
| model | `model:list` | `model:*` |
| prompt | `prompt:list` | `prompt:*` |
| knowledge | `knowledge:list` | `knowledge:*` |
| tool | `tool:list` | `tool:*` |

合计 **19 条** = 存量 12 条 + 7 条（5 个 `module:list` + `role:*` + `permission:*`）。
预留（本期不创建数据）：`conversation:list`、`analytics:list`。

**角色授权基线**（`init_data.py`）：

- `admin` 角色：全部 19 条；
- `operator` 角色：8 条只读——`{user:list, role:list, permission:list, agent:list, model:list, prompt:list, knowledge:list, tool:list}`（全平台只读，任何写操作 403）；
- `role:*` / `permission:*` 仅 admin 角色持有；
- admin 用户另由 `is_superuser` 直通，不依赖权限数据。
- 演示账号：`admin` / `123456`。

### 3.7 数据库模型（15 张表 / 13 个实体类）

概念关系（类图级）：

```
User ──M:N── Role ──M:N── Permission        （user_roles / role_permissions 关联表）
ModelProvider ──1:N── LLMModel
Prompt ──1:N── PromptVersion
Agent ──1:N── AgentVersion（快照）
Agent ──引用── LLMModel / Prompt / Tool（config 内）
KnowledgeBase ──1:N── Document ──1:N── Segment
Tool（独立）
```

物理表清单（与 `src/modules/*/model.py` 逐一对应）：

`users`、`roles`、`permissions`、`user_roles`、`role_permissions`、`model_providers`、`models`、`prompts`、`prompt_versions`、`agents`、`agent_versions`、`knowledge_bases`、`documents`、`segments`、`tools`（共 15 张；预留表 `conversations`、`analytics_*` 不建）。

设计文档：`docs/design/database/DB_DESIGN.md`（类图 + erDiagram，执行 frontend-plan Task 4 时产出）。

### 3.8 配置与环境

- `.env` + `BaseSettings`；本地开发 `DATABASE_URL` 硬编码 SQLite，缓存 fakeredis。
- 可选真实基础设施：`docker compose -f docker/docker-compose.yaml up -d`（MySQL/Redis/MinIO）。
- 数据库引导：`bootstrap_db.py`（建库/迁移/损坏备份重建）；演示数据：`init_data.py`（幂等；注意 `seed_auth` 在已有 users 数据时整段早退——新增权限数据需删库重建后重跑）。
- 一键启动：`start.bat`（GBK + CRLF，勿改编码）。

### 3.9 测试要求（pytest，放 `test/`）

| 用例 | 断言 |
|------|------|
| 通配匹配单测 | 持有 `agent:*` 匹配 `agent:list`；持有 `user:delete` 不匹配 `user:create`；`*` 匹配一切 |
| 超管直通 | `is_superuser=True` 用户不查权限、直接放行 |
| 无权限 403 | operator 调 `POST /api/v1/agents` → body `code=403` |
| 只读放行 | operator 调 `GET /api/v1/agents`（持 `agent:list`）→ 200 |
| admin 全量 | 管理员调每个模块写接口 → 200 |
| /me 权限聚合 | `/users/me` 返回的 `permissions` = 各角色权限码并集（去重） |

> 交付状态：通配匹配单测、/me 聚合、user 模块 403/404 用例**已交付**（三个测试文件）；「无权限 403（`POST /agents`）」「只读放行（`GET /agents`）」「admin 全量写接口 200」三条随 agent 等模块挂载（rbac-plan Task 4）完成后交付（rbac-plan Task 5），此前运行必然失败。

已交付测试：`test/test_permission_match.py`（匹配规则 5 用例）、`test/test_users_me_permissions.py`（/me 聚合）、`test/test_user_update.py`（`PUT /users/{id}` + 403/404）。

### 3.10 验收标准

1. 未持有权限的用户调用写接口，稳定得到 body `code=403`；持有对应权限的用户操作正常。
2. admin（超管）可完成所有模块的全部操作；operator 只能查看，不能写入。
3. 前端：登录后可见菜单/按钮与用户权限一致；被拒操作有明确提示。
4. §3.9 全部测试通过（含待交付用例，即 rbac-plan Task 4/5 完成后）；`init_data.py` 重跑不报错。

---

## 四、前端架构

### 4.1 技术栈与约定

React 19 + TS strict（`noUnusedLocals`/`noUnusedParameters`）+ Vite；组件 PascalCase 单文件一组件；服务文件导出单例；API 类型镜像后端 Pydantic Schema；不引入新状态库。

### 4.2 Mock / 真实切换

`VITE_USE_MOCK` 显式为 `'false'` 时走真实 API（`app/.env.local` 当前：`VITE_API_BASE=http://localhost:8080/api/v1`、`VITE_USE_MOCK=false`）；`apiClient`（`services/api/client.ts`）自动注入 Bearer token、HTTP 401 跳登录、业务错误码非 200 抛 Error。

### 4.3 权限收口（本期增量）

1. **权限下发**：登录后顶层请求 `GET /users/me`，`UserRead.permissions` 经 Context 下发（不引入新状态库）；加载完成前菜单区渲染骨架占位。
2. **菜单与按钮隐藏**：侧边栏菜单项、各列表页写操作按钮按 §3.2 权限码条件渲染（判定须支持通配：精确 / `module:*` / `*`）。**隐藏只是体验层，后端 403 才是安全边界。**
3. **403 统一处理**：`apiClient` 对 body `code === 403` 统一 toast"没有权限执行此操作"，不跳登录；body `code === 401`（token 过期，HTTP 仍 200）补清 token 跳登录（与现有 HTTP 401 分支同路径）。
4. **Mock 模式**：`/me` mock 返回全量 19 条权限码，UI 全可见，行为不变。
5. **映射表**（页面 → 菜单可见条件 / 写按钮隐藏条件）见 `docs/design/plans/frontend-plan.md` Task 3；会话（v7）/统计（v8）后端未实现，不挂权限码；系统管理 4 个占位菜单（API 密钥/审计/告警/配置）本期不挂码，随后端 V3 规划落地时收口。

### 4.4 页面与路由

沿用 V1 路由结构（`/login` 独立；`/` DashboardLayout 包裹：Dashboard、Agent 管理族、模型族、Prompt 族、知识库族、工具族、会话族、统计族、系统管理族）。UI 原型静态页：`docs/ui/v1_dashboard.html` ~ `v9_system.html`。

---

## 五、开发约定与规范

- **后端**：PEP 8/257 + 类型提示；`Depends` 依赖注入；新模块九步法（建五件套 → main.py 注册 → alembic 迁移 → 挂权限依赖）。
- **前端**：ESLint 扁平配置（js/ts/react-hooks/react-refresh）；新页面四步法（组件 → index 导出 → 路由 → 菜单/权限条件）。
- **测试**：pytest + pytest-asyncio（异步用例加 `@pytest.mark.asyncio`）；单测试文件内用 `dependency_overrides` 覆盖 `get_db` 并**测试后清理**（避免跨文件污染）。
- **提交**：单行中文摘要；分支 `Feat_xxx`；产物走 `rongchuang-review-commit-push` 三步流水线（双智能体审核 → 用户指定 commit 消息提交 → push 到 `github` 远程）。

---

## 六、环境搭建

| 任务 | 命令 |
|------|------|
| 一键启动（前后端+数据库） | `start.bat` |
| 后端开发服务器 | `uvicorn src.main:app --port 8080 --reload` |
| 前端开发服务器 | `cd app && npm run dev`（本机执行策略禁 npm.ps1 时用 `npm.cmd run dev`） |
| 前端构建 / 检查 | `cd app && npm run build` / `npm run lint` |
| 后端测试 | `pytest` |
| 数据库迁移 | `alembic revision --autogenerate -m "msg"` / `alembic upgrade head` |
| 可选基础设施 | `docker compose -f docker/docker-compose.yaml up -d` |
| 后端健康检查 | `GET http://localhost:8080/health` |

---

## 七、关键依赖清单

**后端**：fastapi、uvicorn、sqlalchemy（async）、aiosqlite、asyncmy（可选 MySQL）、alembic、pydantic / pydantic-settings、redis / fakeredis、PyJWT、bcrypt、captcha + pillow、minio、loguru。

**前端**：react 19 / react-dom、react-router-dom v7、Radix/shadcn、tailwindcss v4、lucide-react、class-variance-authority + clsx + tailwind-merge、vite 7、typescript（strict）。

---

## 八、数据模型速查（后端 ORM，全量 13 实体）

| 表名 | 模型类 | 关键字段 |
|------|--------|---------|
| `users` | `User` | username, email, hashed_password, is_active, is_superuser, last_login, roles(M:N) |
| `roles` | `Role` | code, name, description, permissions(M:N) |
| `permissions` | `Permission` | code, name, description |
| `user_roles` | 关联表 | user_id, role_id（复合主键） |
| `role_permissions` | 关联表 | role_id, permission_id（复合主键） |
| `model_providers` | `ModelProvider` | name, type, status, endpoint, api_key |
| `models` | `LLMModel` | name, model_id, provider_id, capabilities, context_length, input/output_price, status, is_default |
| `prompts` | `Prompt` | name, category, content, variables, version, status, usage_count |
| `prompt_versions` | `PromptVersion` | prompt_id, version, content, changelog, is_current |
| `agents` | `Agent` | name, type, status, model_id, config(JSON), success_rate, call_count_7d, version |
| `agent_versions` | `AgentVersion` | agent_id, version, config(JSON 快照), changelog, is_current, published_at |
| `knowledge_bases` | `KnowledgeBase` | name, status, document/segment/vector 统计, embedding_model, 分段/检索策略 |
| `documents` | `Document` | kb_id, file_name, file_type, status, minio_path, segment/word 统计 |
| `segments` | `Segment` | doc_id, content, word/token 统计, keywords, hit_count |
| `tools` | `Tool` | name, type(builtin/http_api/custom_function), status, config, function_definition, 调用统计 |

---

## 九、智能助手（占位，本期不实现）

- **定位**：平台内置对话助手，帮助管理员以自然语言完成"创建/配置 Agent、查模型、问知识库"等操作（自然语言 → 平台 API 调用）。
- **与 RBAC 的关系**：助手以**调用者身份**执行平台 API，自动受 §3.4–3.6 权限约束——用户没有的权限，助手不能代为执行；实现时助手接口直接挂 `require_permission` 即可。
- **后续需补充**：助手会话管理、工具编排（调用哪些模块 API）、流式输出方案。

---

## 十、下版规划（V2 文档原"V3 规划"，仅登记）

1. API Key 管理、审计日志、告警规则、系统配置四个后端模块（前端类型与页面占位已有）。
2. 对话日志与数据统计后端（`conversations` 等表随模块落地，权限码 `conversation:list` / `analytics:list` 一并入目录）。
3. 智能助手功能实现（§九）。

---

## 十一、文档与计划书索引

| 文件 | 内容 |
|------|------|
| `docs/PROJECT_SPEC.md` | V1 全量说明书（历史版本，状态描述以本文为准） |
| `docs/prd/PROJECT_SPEC_V2.md` | V2 增量 PRD（历史版本，已整合入本文） |
| `docs/design/plans/rbac-plan.md` | RBAC 授权落地实施计划书（后端） |
| `docs/design/plans/frontend-plan.md` | 前端权限收口 + 数据库设计文档计划书 |
| `docs/design/plans/README.md` | 计划书索引与执行顺序 |
| `docs/design/database/DB_DESIGN.md` | 数据库设计（类图 + ER），待执行 frontend-plan Task 4 产出 |
| `docs/ui/v1~v9_*.html` | UI 静态原型 |
| `app/docs/00~10-*.md` | 前端设计文档（架构总览/各模块设计/API 接口规范，11 篇） |

---

## 十二、变更记录

| 日期 | 版本 | 内容 |
|------|------|------|
| 2026-03-19 ~ 2026-03-20 | V1 | 前端对接真实后端（认证 + 系统管理 + 业务页 + 知识库 MinIO 全流程）——详见 `docs/PROJECT_SPEC.md` 变更记录 |
| 2026-12-17 | V2 | 增量 PRD：RBAC 授权执行层定稿（19 条权限码、operator 8 条只读、`require_permission`、`/me` 聚合、前端收口）+ 智能助手占位 |
| 2026-12-18 | V3 | **全量整合版**：V1 + V2 合并；状态修正为 V3 基线（授权执行层基础设施与 user 模块已落地、前端收口实施中、DB 15 张表/13 实体定稿）；V2 原"V3 规划"顺延为"下版规划" |
