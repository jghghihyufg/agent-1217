# RBAC 授权落地计划书（后端）

> **给执行者：** 本计划按任务逐条执行，步骤用 `- [ ]` 复选框跟踪。不写代码的部分引用对应章节，代码任务给出精确签名与测试断言。

**目标：** 实现"用户 → 角色 → 权限码"的授权执行链路，业务接口按权限码校验，无权限返回业务码 403。

**架构：** 在 `src/core/deps.py` 新增 `require_permission(code)` 工厂依赖（`get_current_user` 之上的第二道闸）；权限码集合由 `user.roles[*].permissions[*].code` 聚合（`lazy="selectin"` 已配置，无额外查询）；匹配规则（超管直通 / 精确 / 模块通配 `module:*` / 全局 `*`）纯内存计算。所有业务接口挂依赖。

**技术栈：** FastAPI、SQLAlchemy 2.0 async、Pydantic v2、pytest + pytest-asyncio。

**Spec：** `docs/prd/PROJECT_SPEC_V2.md` §二（RBAC 设计）、§2.7（测试要求）。

## 全局约束（来自 PRD，逐字引用）

- 鉴权失败一律 `BizException(code=403, message="没有权限执行此操作")`，HTTP 状态仍为 200，body 为 `{"code": 403, "message": "...", "data": null}`。
- 权限码命名：`模块:动作`；`*` = 模块写操作/管理权，`list` = 查看权。
- 匹配规则三条（PRD §2.3）：① `user.is_superuser == True` → 放行不查库；② 持有权限码集合 P 含目标码、同模块 `module:*`、或全局 `*` 即放行；③ 内存匹配，不新增数据库索引或表。
- 权限数据合计 **19 条** = 现有 12 条 + 新增 7 条（`agent:list`、`model:list`、`prompt:list`、`knowledge:list`、`tool:list`、`role:*`、`permission:*`）。
- `operator` 角色 `viewer_perms` 扩充为 8 条：`{"user:list","role:list","permission:list","agent:list","model:list","prompt:list","knowledge:list","tool:list"}`。
- `role:*` / `permission:*` 仅授予 admin 角色；`admin` 角色授予全部 19 条；超管用户由 `is_superuser` 直通。
- 测试放 `test/`，异步用例加 `@pytest.mark.asyncio`。

## Review Focus（规格未覆盖、最易出问题的输入/场景）

1. **禁用账号持有权限码**：`is_active=False` 用户即使聚合出权限码，也应先被 `get_current_user` 挡在 401（401 优先于 403）——在 Task 5 的测试中固化。
2. **权限码带未知模块前缀**：如 `foo:bar` 不匹配 `module:*` 通配（`agent:*` 不应放行 `agentx:list`）——Task 3 单测固化。
3. **多角色聚合重复码**：用户挂两个角色且含同一权限码，`/me` 聚合必须去重——Task 6 测试固化。
4. **超级管理员但角色为空**：`is_superuser=True` 且无角色，仍全放行（直通规则先于聚合）——Task 3 单测固化。
5. **operator 调 `/users/me`**：该接口只要求登录、不校验权限（PRD §2.5），operator 应 200——Task 5 测试固化。

---

## Task 1：`init_data.py` 权限数据扩充至 19 条

**文件：**
- 修改：`init_data.py`（`PERM_DEFS` 追加 7 条；`viewer_perms` 扩充为 8 条）

**接口：**
- 产出：`PERM_DEFS` 长度 19；`ROLE_DEFS` 中 admin 关联全部 19 条、operator 关联 8 条（逻辑不变，靠数据驱动）。

- [ ] 步骤 1：`PERM_DEFS` 列表追加 7 条：`("agent:list","查看Agent","")`、`("model:list","查看模型","")`、`("prompt:list","查看Prompt","")`、`("knowledge:list","查看知识库","")`、`("tool:list","查看工具","")`、`("role:*","角色管理","角色增删改与权限分配")`、`("permission:*","权限管理","权限增删改")`。
- [ ] 步骤 2：`viewer_perms` 集合改为 PRD §2.4 的 8 条。
- [ ] 步骤 3：验证。注意 `init_data.py:458 seed_auth` 是**整段早退**（`if await _count(db, User): return`），不是按 code 增量补插——已有 `chenguang.db`（含 users 行）时重跑不会插入新增 7 条权限。故验证路径为**删库重跑**：`rm chenguang.db && python bootstrap_db.py && python init_data.py`，然后断言 admin 角色关联 19 条、operator 关联 8 条、无重复 Permission 行。既有 dev 库必须删库重建才能获得新权限数据（`bootstrap_db.py` 仅在缺库时调 init_data）。
- [ ] 步骤 4：提交。`git commit -m "权限数据扩充至19条，operator查看权限扩为8条"`

## Task 2：`require_permission` 依赖实现

**文件：**
- 修改：`src/core/deps.py`
- 测试：`test/test_permission_match.py`（新建）

**接口：**
- 产出：
  - `def has_permission(user: User, code: str) -> bool`——纯函数，实现 PRD §2.3 三条规则（可单测，不需 db）。
  - `def require_permission(code: str) -> Callable`——工厂，返回 FastAPI 依赖 `checker(user: User = Depends(get_current_user))`，`has_permission` 为假时 `raise BizException(code=403, message="没有权限执行此操作")`，为真时 `return user`。

- [ ] 步骤 1：写失败测试（`test_permission_match.py`）：
  - `test_exact_match`：P=`{"user:delete"}`，目标 `user:delete` → True；目标 `user:create` → False。
  - `test_module_wildcard`：P=`{"agent:*"}`，目标 `agent:list` 与 `agent:*` → True；`agentx:list` → False。
  - `test_global_wildcard`：P=`{"*"}`，任意目标 → True。
  - `test_superuser_bypass`：构造 `is_superuser=True` 且无角色的用户，任意目标 → True（不查库：测试中不给 db 上下文即可验证）。
  - `test_no_perm`：P=∅，目标 `agent:create` → False。
  断言用 `has_permission(user, code)` 直接调用，user 用轻量构造（`roles` 属性预置）。
- [ ] 步骤 2：运行 `pytest test/test_permission_match.py -v`，确认因函数不存在而失败。
- [ ] 步骤 3：在 `src/core/deps.py` 实现 `has_permission` 与 `require_permission`（匹配在内存完成：`{"*"} ⊆ P` 或 `f"{code.split(':')[0]}:*" in P` 或 `code in P`；超管第一行直接 return True）。
- [ ] 步骤 4：运行 `pytest test/test_permission_match.py -v`，确认全部通过。
- [ ] 步骤 5：提交。`git commit -m "新增require_permission依赖与内存匹配规则"`

## Task 3：`GET /users/me` 权限聚合

**文件：**
- 修改：`src/modules/user/schema.py`（`UserRead` 增加 `permissions: list[str] = []`）
- 修改：`src/modules/user/service.py` 与 `src/modules/user/api.py`（`GET /users/me` 响应的组装点：聚合 `user.roles[*].permissions[*].code`，`set()` 去重后排序输出）
- 测试：`test/test_users_me_permissions.py`（新建）

**接口：**
- 消费：Task 1 的角色-权限数据；`User.roles` 的 selectin 加载。
- 产出：`GET /api/v1/users/me` 的 `UserRead.permissions` = 该用户所有角色权限码的去重并集（Review Focus 第 3 条）。

- [ ] 步骤 1：写失败测试：用户挂 operator + admin 两角色 → `permissions` 长度 = 8 ∪ 19 去重后 = 19 且无重复元素（断言 `len(set(x)) == len(x)`）。
- [ ] 步骤 2：运行确认失败。
- [ ] 步骤 3：在 `GET /users/me` 组装 `UserRead` 处填充 `permissions`（其余 `UserRead` 使用点保持 `permissions` 默认为空即可，不改其他端点）。
- [ ] 步骤 4：运行测试通过。
- [ ] 步骤 5：提交。`git commit -m "users/me响应新增permissions权限码聚合"`

## Task 4：业务接口挂权限依赖（按 PRD §2.5 映射表）

**文件（全部为在现有路由上增加 `Depends` 参数，不改业务逻辑）：**

**路由挂点表（已逐条核对各 `api.py` 实际注册的 `@router`，2026-12-17）：**

| 文件 | 挂点 | 权限码 |
|------|------|--------|
| `src/modules/user/api.py` | `GET /users`、`GET /users/search`、`GET /users/{id}`、`GET /users/{id}/roles` | `user:list` |
| 同上 | `POST /users` / `PUT /users/{id}/roles` / `DELETE /users/{id}` | `user:create` / `role:assign` / `user:delete` |
| 同上 | `PUT /users/{id}`（**本期补建**，当前不存在，见下方说明） | `user:update` |
| 同上 | `GET /users/me`（保持现状：仅登录，不挂权限） | — |
| `src/modules/role/api.py` | `GET /roles`、`GET /roles/search`、`GET /roles/{id}` | `role:list` |
| 同上 | `POST /roles`、`PUT /roles/{id}`、`DELETE /roles/{id}`、`PUT /roles/{id}/permissions` | `role:*` |
| `src/modules/permission/api.py` | `GET /permissions`、`GET /permissions/search`、`GET /permissions/{id}` | `permission:list` |
| 同上 | `POST /permissions`、`PUT /permissions/{id}`、`DELETE /permissions/{id}` | `permission:*` |
| `src/modules/agent/api.py` | `GET /agents`、`GET /agents/{id}`、`GET /agents/{id}/versions` | `agent:list` |
| 同上 | `POST /agents`、`PUT /agents/{id}`、`DELETE /agents/{id}`、`POST /agents/{id}/start`、`POST /agents/{id}/stop`、`POST /agents/{id}/publish`、`POST /agents/{id}/rollback` | `agent:*` |
| `src/modules/model/api.py` | `GET /models`、`GET /models/{id}` | `model:list` |
| 同上 | `POST /models`、`PUT /models/{id}`、`DELETE /models/{id}` | `model:*` |
| `src/modules/provider/api.py` | `GET /providers`、`GET /providers/{id}` | `model:list` |
| 同上 | `POST /providers`、`PUT /providers/{id}`、`DELETE /providers/{id}`、`POST /providers/{id}/test` | `model:*` |
| `src/modules/prompt/api.py` | `GET /prompts`、`GET /prompts/{id}`、`GET /prompts/{id}/versions` | `prompt:list` |
| 同上 | `POST /prompts`、`PUT /prompts/{id}`、`DELETE /prompts/{id}`、`POST /prompts/{id}/publish`、`POST /prompts/{id}/rollback` | `prompt:*` |
| `src/modules/knowledge/api.py`（路由前缀实际为 `/knowledge-bases`） | `GET /knowledge-bases`、`GET /knowledge-bases/{id}`、`GET .../documents`、`GET .../documents/{doc_id}/segments`、`GET /knowledge-bases/{id}/segments` | `knowledge:list` |
| 同上 | `POST /knowledge-bases`、`PUT /knowledge-bases/{id}`、`PUT .../config`、`DELETE /knowledge-bases/{id}`、`POST .../documents`（上传）、`DELETE .../documents/{doc_id}`、`POST .../documents/{doc_id}/retry`、`PUT .../segments/{seg_id}`、`DELETE .../segments/{seg_id}`、`POST /knowledge-bases/{id}/retrieval-test` | `knowledge:*` |
| `src/modules/tool/api.py` | `GET /tools`、`GET /tools/{id}` | `tool:list` |
| 同上 | `POST /tools`、`PUT /tools/{id}`、`DELETE /tools/{id}`、`POST /tools/{id}/enable`、`POST /tools/{id}/disable`、`POST /tools/{id}/test` | `tool:*` |
| 公开接口 | `POST /auth/login`、`GET /captcha`、`POST /captcha` | 不加权限（保持现状） |

**接口：**
- 消费：Task 2 的 `require_permission`。
- 产出：所有业务写接口对无权限用户返回 body `code=403`。

- [ ] 步骤 1：逐文件按上表给路由函数追加 `Depends(require_permission("<code>"))` 参数；每个文件的改动独立成一次 `git add` + 运行 `uvicorn src.main:app` 冒烟（能启动、`/docs` 可见新依赖）后再下一个文件。
- [ ] 步骤 2：提交。`git commit -m "业务接口按权限码挂载require_permission依赖"`

## Task 4b：补建用户更新接口 `PUT /users/{id}`（user:update 落地）

**决策记录：** 用户已拍板（2026-12-17）——PRD §2.5 映射了 `PUT /users` → `user:update`，但 `src/modules/user/api.py` 现状没有该路由；本期补建，`user:update` 权限码才有执行挂点。

**文件：**
- 修改：`src/modules/user/schema.py`（新增 `UserUpdate`：`name`/`email`/`is_active` 可选字段，参照现有 `UserCreate` 风格）
- 修改：`src/modules/user/service.py`（`update_user(user_id, data)` → ORM 字段更新 → `UserRead`）
- 修改：`src/modules/user/api.py`（`PUT /users/{user_id}`，挂 `require_permission("user:update")`，参照本模块现有端点的 `BaseRepository`/`PageParams` 用法）
- 测试：`test/test_rbac_e2e.py` 或 `test/test_user_update.py`（新建）

- [ ] 步骤 1：写测试：admin 调 `PUT /api/v1/users/{id}` 改名 → 200 且字段更新；operator 调用 → body `code=403`；不存在的 id → 404 语义（沿用现有异常风格）。
- [ ] 步骤 2：实现 schema/service/api 三层，`uvicorn` 冒烟。
- [ ] 步骤 3：提交。`git commit -m "补建用户更新接口PUT /users/{id}并挂user:update权限"`

## Task 5：端到端测试（PRD §2.7 用例）

**文件：**
- 测试：`test/test_rbac_e2e.py`（新建，pytest-asyncio）

- [ ] 步骤 1：用 `httpx.AsyncClient` + 应用测试实例（或 TestClient）覆盖 §2.7 六条：operator 调 `POST /api/v1/agents` → body `code=403`；operator 调 `GET /api/v1/agents` → 200；admin 调各模块写接口 → 200；`/me` 聚合正确；另加 Review Focus 场景：禁用账号 401 优先、operator 调 `/users/me` → 200。
- [ ] 步骤 2：运行 `pytest test/test_rbac_e2e.py -v` 全绿。
- [ ] 步骤 3：跑全量 `pytest` 回归（确认既有测试未被挂依赖破坏——既有用例若直接打未挂认证的接口，需同步在测试中带上 admin token）。
- [ ] 步骤 4：提交。`git commit -m "rbac端到端测试覆盖PRD 2.7全部用例"`
