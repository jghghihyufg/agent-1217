# 辰光Agent平台 — V2 需求说明书（PRD）

> 版本：V2.0　|　日期：2026-12-17　|　基线文档：`docs/PROJECT_SPEC.md`（V1）
> 本文档仅描述 V2 增量需求；V1 中已实现且不再变动的部分不重复描述，只做状态修正。

---

## 一、背景与目标

### 1.1 背景

V1 需求（`PROJECT_SPEC.md`）中的功能均已实现并测试完毕。但 V1 文档中"RBAC 模块"部分（§3.5 认证机制）只覆盖了**认证**（登录发 JWT），**授权**（判断用户能否操作某资源）并未真正落地：

- 当前所有业务接口（users / roles / permissions / agents / models / prompts / knowledge / tools 等）在 `api.py` 中**既没有挂认证依赖也没有挂授权依赖**（仅 `GET /users/me` 用了 `get_current_user`，见 `src/modules/user/api.py`）——匿名请求即可直接调用；即"未登录可调用"的问题比预期更重。
- `roles` / `permissions` 表和 `role:list`、`user:*`、`agent:*` 等权限数据虽然已存在（`init_data.py` 初始化 12 条权限、2 个角色），但**权限数据从未在接口层被检查**——是"有数据、无执行"。

### 1.2 V2 目标（本期交付）

1. **授权功能落地**：实现"用户 → 角色 → 权限码"的访问控制执行链路，业务接口按权限码校验，无权限返回 403。
2. **认证功能保持现状**：登录（账号密码 + 验证码 + JWT）已在 V1 完成，本期不做改动，仅在本文档中确认其作为 RBAC 的认证层。
3. **前端按权限收口**：前端依据用户权限码隐藏菜单/按钮，接口被拒（403）时给出明确提示。

### 1.3 非目标（本期不做）

| 事项 | 去向 |
|------|------|
| 智能助手 | 单独章节占位（§五），后续版本实现 |
| API Key 管理、审计日志、告警规则、系统配置四个模块的后端 | V3 规划（§六） |
| 前端登录页、路由守卫改造 | V1 已完成，不动 |
| 会话（conversation）/统计（analytics）模块的后端 | 后端尚未实现，权限映射随其落地时再补 |

---

## 二、RBAC 设计

### 2.1 认证（登录）— 现状确认，无改动

| 项 | 现状 |
|----|------|
| 登录接口 | `POST /api/v1/auth/login`（账号 + 密码 bcrypt + 4 位图形验证码，Redis 5 分钟过期） |
| 令牌 | JWT（HS256，30 分钟有效），`Authorization: Bearer <token>` |
| 接口校验 | `get_current_user`（`src/core/deps.py`）：解析 token → 查 User → 校验 `is_active`；失败抛 `BizException(code=401)` |
| 前端 | 登录页、`AuthGuard` 路由守卫、401 自动跳登录均已对接 |

本期唯一新增：`GET /users/me` 响应中补充用户权限码列表（见 §2.5）。

### 2.2 授权核心：`require_permission` 依赖

在 `src/core/deps.py` 新增权限校验依赖，作为 `get_current_user` 之上的第二道闸：

```python
def require_permission(code: str):
    """返回一个 FastAPI 依赖：校验当前用户是否持有权限码 code，否则 403"""
    async def checker(user: User = Depends(get_current_user)):
        ...  匹配规则见 2.3 ...
        if not has_permission(user, code):
            raise BizException(code=403, message="没有权限执行此操作")
        return user
    return checker
```

接口使用方式（示意）：

```python
@router.post("/agents", ...)
async def create_agent(..., user: User = Depends(require_permission("agent:*"))): ...
```

**约定（与现有错误码风格一致）**：

- 鉴权失败一律 `BizException(code=403)`，HTTP 状态仍为 200，body 为 `{"code": 403, "message": "没有权限...", "data": null}`。
- 前端 `apiClient` 已有"`code !== 200` 抛 Error"逻辑，403 会以 `Error("没有权限执行此操作")` 呈现，前端在统一错误处理中识别 `403` 并 toast"无权限"。

### 2.3 权限匹配规则

1. **超管直通**：`user.is_superuser == True` → 放行所有权限码，不查库。
2. **通配匹配**：用户持有的权限码集合 `P`（由 `user.roles[*].permissions[*].code` 聚合，`user` 的 `roles` 已用 `lazy="selectin"` 加载，无额外查询）满足以下任一条件即放行：
   - `P` 中包含目标码 `code`（精确匹配，如 `user:delete`）；
   - `P` 中包含同一模块的通配码 `module:*`（如持有 `agent:*` 即放行 `agent:list`、`agent:*`）；
   - `P` 中包含全局通配 `*`。
3. 匹配在 Python 内存中完成（一次请求内），不新增数据库索引或表。

### 2.4 权限码体系（V2 最终目录）

沿用 `init_data.py` 中 `模块:动作` 命名；`*` 表示该模块的写操作/管理权，`list` 表示查看权。

| 模块 | 查看 | 写操作 | 说明 |
|------|------|-------|------|
| user | `user:list` | `user:create` / `user:update` / `user:delete` / `role:assign` | 现有 5 条，全部保留 |
| role | `role:list` | `role:*`（**新增**） | 角色增删改 + 分配权限统一用 `role:*`，补上角色管理码缺失 |
| permission | `permission:list` | `permission:*`（**新增**） | 权限增删改用 `permission:*` |
| agent | `agent:list`（**新增**） | `agent:*` | 查看权与管理权分离，只读角色可看列表 |
| model | `model:list`（**新增**） | `model:*` | 同上 |
| prompt | `prompt:list`（**新增**） | `prompt:*` | 同上 |
| knowledge | `knowledge:list`（**新增**） | `knowledge:*` | 同上 |
| tool | `tool:list`（**新增**） | `tool:*` | 同上 |
| conversation | `conversation:list`（预留，本期不创建） | — | 随后端实现落地 |
| analytics | `analytics:list`（预留，本期不创建） | — | 随后端实现落地 |

**本期权限数据合计 19 条** = 现有 12 条 + 新增 7 条（5 个 `module:list` + `role:*` + `permission:*`）。

**数据变更**：`init_data.py` 的 `PERM_DEFS` 追加上述 7 条（幂等初始化按 code 去重，重跑不受影响）；`operator` 角色的查看权限集合（`viewer_perms`）扩充为 8 条——原有 3 条 + 新增 5 个业务模块的 `list`：

```python
viewer_perms = {"user:list", "role:list", "permission:list",
                "agent:list", "model:list", "prompt:list",
                "knowledge:list", "tool:list"}
```

效果：operator = 全平台只读（列表可看，任何写操作 403）；`role:*` / `permission:*` 仅授予 admin 角色，即角色/权限的管理权不开放给 operator。`admin` 角色继续授予全部 19 条；admin 用户另由 `is_superuser` 直通，不依赖权限数据。

### 2.5 接口 → 权限码映射表

**规则**：读取类（GET 列表/详情/搜索）要求对应 `模块:list`；写入类（POST/PUT/DELETE 及发布、回滚、启停、测试、重试等变更操作）要求对应 `模块:*`。

| 接口组 | 路由 | 查看所需 | 写入所需 |
|--------|------|---------|---------|
| 用户 | `GET /users/search`、`GET /users/{id}`、`GET /users` | `user:list` | `POST/PUT/DELETE /users`、`PUT /users/{id}/roles` → 按动作分别要求 `user:create` / `user:update` / `user:delete` / `role:assign` |
| 当前用户 | `GET /users/me` | 登录即可，**不校验权限** | — |
| 角色 | `GET /roles/`、`GET /roles/search` | `role:list` | `POST/PUT/DELETE /roles`、`PUT /roles/{id}/permissions` → `role:*` |
| 权限 | `GET /permissions/`、`GET /permissions/search` | `permission:list` | `POST/PUT/DELETE /permissions` → `permission:*` |
| Agent | `GET /agents`（含搜索/详情） | `agent:list` | 其余 Agent 接口（创建/编辑/删除/版本/回滚/发布/启停/测试/监控数据）→ `agent:*` |
| 模型 | `GET /models`、`GET /models/providers` | `model:list` | 其余 → `model:*` |
| Prompt | `GET /prompts` | `prompt:list` | 其余 → `prompt:*` |
| 知识库 | `GET /knowledge`（含文档/分段/检索配置查询） | `knowledge:list` | 其余（创建/文档上传/重试/检索测试/重新索引）→ `knowledge:*` |
| 工具 | `GET /tools` | `tool:list` | 其余 → `tool:*` |
| 认证/验证码 | `POST /auth/login`、`GET/POST /captcha` | 公开接口，不加权限 | — |

> 说明：现有 `init_data.py` 中 `agent:*` 等权限的 `description`（如"Agent 的增删改查与版本管理"）表明 `*` 语义即模块全权，与 §2.3 通配规则自洽。查看权与管理权分离（`module:list` + `module:*`）是本期定稿方案：operator 持有全部 `list` 即全平台只读，`role:*` / `permission:*` 仅 admin 角色持有。

### 2.6 前端配套

1. **权限下发**：`GET /api/v1/users/me` 的 `UserRead` 响应新增 `permissions: list[str]`（该用户所有角色的权限码去重聚合）。前端登录后调用一次 `/me`，存入全局（沿用现有 useState 方案：在 `DashboardLayout` 顶层请求，通过 Context 下发；不引入新的状态库）。
2. **菜单与按钮隐藏**：`DashboardLayout` 侧边栏菜单项、各列表页操作列按钮（新建/编辑/删除/发布等）按 §2.5 的权限码条件渲染（有码或持有通配才显示）。**隐藏只是体验层，后端 403 才是安全边界。**
3. **403 处理**：`apiClient` 对 `code === 403` 的业务响应统一 toast"没有权限执行此操作"，不再按普通错误弹错。
4. Mock 模式（`VITE_USE_MOCK=true`）：`/me` mock 返回全量权限码，UI 全部可见，行为不变。

### 2.7 测试要求（pytest，放 `test/`）

| 用例 | 断言 |
|------|------|
| 通配匹配单测 | 持有 `agent:*` 匹配 `agent:list`；持有 `user:delete` 不匹配 `user:create`；`*` 匹配一切 |
| 超管直通 | `is_superuser=True` 用户不查权限、直接放行 |
| 无权限 403 | 普通 operator 调 `POST /api/v1/agents` → body `code=403` |
| 只读放行 | operator 调 `GET /api/v1/agents`（持 `agent:list`）→ 200 |
| admin 全量 | 管理员调每个模块写接口 → 200 |
| /me 权限聚合 | `/users/me` 返回的 `permissions` = 各角色权限码并集 |

---

## 三、范围之外的说明

- 会话 / 统计两个前端模块目前为纯 Mock，后端未实现；其权限码（`conversation:list`、`analytics:list`）仅在 §2.4 目录中**预留名称，本期不创建权限数据**，随后端模块实现时一并加入 `PERM_DEFS`。
- 业务模块的接口清单以各模块 `api.py` 实际注册的路由为准，映射规则即 §2.5 两条（读→`list`，写→`*`），无需逐端点列举。

## 四、验收标准

1. 未持有权限的用户调用写接口，稳定得到 `code=403`；持有对应权限的用户操作正常。
2. admin（超管）可完成所有模块的全部操作；operator 只能查看，不能写入。
3. 前端：登录后可见菜单/按钮与用户权限一致；被拒操作有明确提示。
4. §2.7 全部测试通过；`init_data.py` 幂等重跑不报错。

## 五、智能助手（占位，后续实现）

本期**不设计、不实现**，仅固定以下边界供后续版本展开：

- 定位：平台内置对话助手，帮助管理员完成"创建/配置 Agent、查模型、问知识库"等操作（自然语言 → 平台 API 调用）。
- 与 RBAC 的关系（V2 已铺路）：助手以**调用者身份**执行平台 API，因此自动受 §2 权限约束——用户没有的权限，助手也不能代为执行。后续实现时助手接口直接挂 `require_permission` 即可。
- 后续版本需补充：助手会话管理、工具编排（调用哪些模块 API）、流式输出方案。

## 六、V3 规划（仅登记，不在本期）

API Key 管理、审计日志、告警规则、系统配置四个后端模块（前端类型与页面已有占位）；对话日志与数据统计后端；助手功能实现。

---

## 附：与 V1 文档（PROJECT_SPEC.md）的状态修正

V1 §"当前开发状态"中"后端 RBAC 模块 ❌ 待实现"已过时，实际完成度如下：

| 层 | 实际状态（V2 基线） |
|----|--------------------|
| RBAC 后端：用户/角色/权限/认证/验证码/授权数据模型 | ✅ 已实现（授权**执行层**即本期 V2 目标） |
| 业务模块后端（Agent/模型/Prompt/知识库/工具 五件套） | ✅ 已实现 |
| 前端全部页面 UI + Mock | ✅ 已实现 |
| 前端对接真实后端（登录、路由守卫、系统管理、业务页） | ✅ 已实现 |
