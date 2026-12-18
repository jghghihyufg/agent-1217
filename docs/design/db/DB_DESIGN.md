# 辰光 Agent 平台 · 数据库设计报告

> 版本：V1.0　|　日期：2026-12-18
> 设计基线：`docs/prd/PROJECT_SPEC_V3.md` §3.7 / §8、`docs/design/plans/frontend-plan.md` Task 4
> 字段权威来源：`src/modules/*/model.py`（9 文件 / 13 实体类）、`src/core/base_model.py`
> 配套产物：`script.sql`（SQLite 建表）、`script_mysql.sql`（MySQL 8.4 建表）、`init_data.sql`（初始数据）、`er_*.png`（ER 高清图）

---

## 一、数据库选型与策略

平台使用两类数据库，取各自的强项：

| 类别 | 生产选型 | 开发阶段 | 用途 |
|------|---------|---------|------|
| 关系型数据库 | **MySQL 8.4** | **SQLite**（`sqlite+aiosqlite:///./chenguang.db`） | 全部业务实体（15 张表）持久化 |
| NoSQL 数据库 | **Redis** | 本地 fakeredis（内存实现，接口一致） | 登录验证码、令牌/会话等易失数据缓存 |

**双阶段策略**：本地开发免 Docker——`src/core/config.py` 硬编码 SQLite，缓存用 fakeredis；上线切换 MySQL + 真实 Redis（`docker/docker-compose.yaml` 提供可选服务）。DDL 按阶段拆为两个可直接执行的文件：
- `script.sql` —— SQLite 版（开发阶段，可直接执行）
- `script_mysql.sql` —— MySQL 8.4 版（上线阶段，含 `CREATE DATABASE` / `USE`，可直接执行）

`init_data.sql` 为两库通用的 INSERT 数据脚本（不含任何库专有指令）。

**跨库兼容的字段约定**（由 `BaseModel.id` 的 `BigInteger().with_variant(Integer, "sqlite")` 决定）：

| 语义 | SQLite（开发） | MySQL 8.4（生产） |
|------|---------------|-------------------|
| 主键 id | `INTEGER PRIMARY KEY AUTOINCREMENT` | `BIGINT AUTO_INCREMENT` |
| JSON 字段 | `TEXT`（存 JSON 字符串） | `JSON` |
| 布尔 | `INTEGER(0/1)` | `TINYINT(1)` |
| 小数 | `NUMERIC(10,6)` / `NUMERIC(5,2)` | `DECIMAL(10,6)` / `DECIMAL(5,2)` |
| 时间戳 | `DATETIME DEFAULT CURRENT_TIMESTAMP` | `DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP` |

**公共字段**（所有 15 表继承 `BaseModel`）：`id`（主键）、`created_at`（创建时间，服务端维护）、`updated_at`（更新时间，`onupdate` 自动刷新）。

---

## 二、概念模型（Conceptual Model）

概念层以**实体 + 基数关系**为核心，共 13 个实体类。按 skill 复杂度预算拆为 4 张 ER 概念图（高清 PNG 见 §五）。

### 2.1 RBAC 权限域

```mermaid
classDiagram
    class User {
        +username
        +email
        +hashed_password
        +is_active
        +is_superuser
        +last_login
        +permissions()
    }
    class Role {
        +code
        +name
        +description
    }
    class Permission {
        +code
        +name
        +description
    }
    User "N" -- "M" Role : user_roles
    Role "N" -- "M" Permission : role_permissions
```

- `User ↔ Role`：多对多，经关联表 `user_roles`。
- `Role ↔ Permission`：多对多，经关联表 `role_permissions`。
- `User.permissions()` 属性在内存中聚合各角色权限码（去重排序，无额外查询）。

### 2.2 模型 / Prompt 域

```mermaid
classDiagram
    class ModelProvider {
        +name
        +type
        +status
        +endpoint
        +api_key
    }
    class LLMModel {
        +name
        +model_id
        +capabilities
        +context_length
        +status
        +input_price
        +output_price
        +is_default
    }
    class Prompt {
        +name
        +category
        +content
        +variables
        +version
        +status
    }
    class PromptVersion {
        +version
        +content
        +changelog
        +is_current
    }
    ModelProvider "1" -- "N" LLMModel : 提供
    Prompt "1" -- "N" PromptVersion : 版本快照
```

### 2.3 Agent 域

```mermaid
classDiagram
    class Agent {
        +name
        +type
        +status
        +config
        +success_rate
        +version
    }
    class AgentVersion {
        +version
        +config
        +changelog
        +is_current
    }
    class LLMModel {
        +model_id
    }
    class Tool {
        +name
        +type
    }
    Agent "1" -- "N" AgentVersion : 版本快照
    LLMModel "1" -- "N" Agent : 被引用(model_id)
    Agent ..> Tool : config 内引用
```

- `Agent → LLMModel`：外键 `model_id`，`ON DELETE SET NULL`（模型删除后 Agent 保留）。
- `Agent ↔ Tool`、`Agent ↔ Prompt`：在 `config`（JSON）内以名称/ID 引用，非物理外键。

### 2.4 知识库 RAG 域

```mermaid
classDiagram
    class KnowledgeBase {
        +name
        +status
        +embedding_model
        +chunk_method
        +retrieval_strategy
        +top_k
    }
    class Document {
        +file_name
        +file_type
        +status
        +minio_path
        +word_count
    }
    class Segment {
        +position
        +content
        +token_count
        +hit_count
    }
    KnowledgeBase "1" -- "N" Document : 包含
    Document "1" -- "N" Segment : 切分
    KnowledgeBase "1" -- "N" Segment : 归属(冗余FK)
```

---

## 三、物理模型（Physical Model / ER）

物理层共 15 张表。完整 DDL 见 `script.sql`（SQLite）/ `script_mysql.sql`（MySQL 8.4）。以下为逻辑 ER 关系（`erDiagram`，pk/fk 标注）：

```mermaid
erDiagram
    USERS ||--o{ USER_ROLES : has
    ROLES ||--o{ USER_ROLES : has
    ROLES ||--o{ ROLE_PERMISSIONS : has
    PERMISSIONS ||--o{ ROLE_PERMISSIONS : has
    MODEL_PROVIDERS ||--o{ MODELS : provides
    MODELS ||--o{ AGENTS : referenced_by
    PROMPTS ||--o{ PROMPT_VERSIONS : versions
    AGENTS ||--o{ AGENT_VERSIONS : versions
    KNOWLEDGE_BASES ||--o{ DOCUMENTS : contains
    DOCUMENTS ||--o{ SEGMENTS : splits
    KNOWLEDGE_BASES ||--o{ SEGMENTS : owns

    USERS {
        bigint id PK
        varchar username UK
        varchar email UK
        varchar hashed_password
        boolean is_active
        boolean is_superuser
        datetime last_login
    }
    ROLES {
        bigint id PK
        varchar code UK
        varchar name
    }
    PERMISSIONS {
        bigint id PK
        varchar code UK
        varchar name
    }
    USER_ROLES {
        bigint user_id PK,FK
        bigint role_id PK,FK
    }
    ROLE_PERMISSIONS {
        bigint role_id PK,FK
        bigint permission_id PK,FK
    }
    MODEL_PROVIDERS {
        bigint id PK
        varchar name
        varchar type
        varchar status
        varchar endpoint
        text api_key
    }
    MODELS {
        bigint id PK
        varchar model_id UK
        bigint provider_id FK
        int context_length
        decimal input_price
        decimal output_price
        boolean is_default
    }
    PROMPTS {
        bigint id PK
        varchar name
        varchar category
        text content
        json variables
        varchar status
    }
    PROMPT_VERSIONS {
        bigint id PK
        bigint prompt_id FK
        varchar version
        text content
        boolean is_current
    }
    AGENTS {
        bigint id PK
        varchar name
        varchar type
        varchar status
        bigint model_id FK
        json config
        decimal success_rate
        varchar version
    }
    AGENT_VERSIONS {
        bigint id PK
        bigint agent_id FK
        varchar version
        json config
        boolean is_current
    }
    KNOWLEDGE_BASES {
        bigint id PK
        varchar name
        varchar status
        varchar embedding_model
        varchar chunk_method
        varchar retrieval_strategy
        int top_k
    }
    DOCUMENTS {
        bigint id PK
        bigint knowledge_base_id FK
        varchar file_name
        varchar file_type
        varchar status
        varchar minio_path
    }
    SEGMENTS {
        bigint id PK
        bigint knowledge_base_id FK
        bigint document_id FK
        int position
        text content
        int token_count
    }
    TOOLS {
        bigint id PK
        varchar name UK
        varchar type
        varchar status
        json config
        json function_definition
    }
```

> 注：`TOOLS` 为独立实体，无外键关系。

---

## 四、表 / 字段核对与索引设计

### 4.1 物理表清单（15 张，与 ORM 逐一对应）

| # | 表名 | ORM 类 | 关键字段 | 源文件 |
|---|------|--------|---------|--------|
| 1 | `users` | `User` | username(UQ), email(UQ), hashed_password, is_active, is_superuser, last_login | user/model.py |
| 2 | `roles` | `Role` | code(UQ), name, description | role/model.py |
| 3 | `permissions` | `Permission` | code(UQ), name, description | permission/model.py |
| 4 | `user_roles` | 关联表 | user_id(PK/FK), role_id(PK/FK) | role/model.py |
| 5 | `role_permissions` | 关联表 | role_id(PK/FK), permission_id(PK/FK) | role/model.py |
| 6 | `model_providers` | `ModelProvider` | name, type, status, endpoint, api_key | provider/model.py |
| 7 | `models` | `LLMModel` | model_id(UQ), provider_id(FK), context_length, input_price, output_price, is_default | model/model.py |
| 8 | `prompts` | `Prompt` | name, category, content, tags(JSON), variables(JSON), version, status | prompt/model.py |
| 9 | `prompt_versions` | `PromptVersion` | prompt_id(FK), version, content, is_current, published_at | prompt/model.py |
| 10 | `agents` | `Agent` | name, type, status, model_id(FK), config(JSON), success_rate, version | agent/model.py |
| 11 | `agent_versions` | `AgentVersion` | agent_id(FK), version, config(JSON), is_current, published_at | agent/model.py |
| 12 | `knowledge_bases` | `KnowledgeBase` | name, status, embedding_model, chunk_*, retrieval_strategy, top_k | knowledge/model.py |
| 13 | `documents` | `Document` | knowledge_base_id(FK), file_name, file_type, status, minio_path | knowledge/model.py |
| 14 | `segments` | `Segment` | knowledge_base_id(FK), document_id(FK), position, content, token_count | knowledge/model.py |
| 15 | `tools` | `Tool` | name(UQ), type, status, config(JSON), function_definition(JSON) | tool/model.py |

> **预留不建表**：`conversations`、`analytics_*`（PRD 明确本期不实现，权限码 `conversation:list`/`analytics:list` 亦仅预留）。

### 4.2 外键与删除行为

| 子表.外键 | 父表 | ON DELETE | 说明 |
|----------|------|-----------|------|
| `models.provider_id` | `model_providers.id` | CASCADE | 供应商删除→模型级联删除 |
| `agents.model_id` | `models.id` | **SET NULL** | 模型删除→Agent 保留、置空引用 |
| `prompt_versions.prompt_id` | `prompts.id` | CASCADE | Prompt 删除→版本级联删除 |
| `agent_versions.agent_id` | `agents.id` | CASCADE | Agent 删除→版本级联删除 |
| `documents.knowledge_base_id` | `knowledge_bases.id` | CASCADE | 知识库删除→文档级联 |
| `segments.knowledge_base_id` | `knowledge_bases.id` | CASCADE | 知识库删除→分段级联 |
| `segments.document_id` | `documents.id` | CASCADE | 文档删除→分段级联 |
| `user_roles.user_id/role_id` | users/roles | CASCADE | 关联表级联 |
| `role_permissions.role_id/permission_id` | roles/permissions | CASCADE | 关联表级联 |

### 4.3 索引策略

遵循 PRD §3.5「匹配在内存完成，不新增数据库索引或表」——**仅保留 ORM 已声明的索引**：

- `users.username`：UNIQUE INDEX（ORM `unique=True, index=True`）
- `users.email`：UNIQUE INDEX（ORM `unique=True, index=True`）
- 唯一约束（无独立 index）：`roles.code`、`permissions.code`、`models.model_id`、`tools.name`
- 复合主键天然索引：`user_roles(user_id, role_id)`、`role_permissions(role_id, permission_id)`
- 其余字段不建索引；权限匹配在 Python 内存完成，不依赖数据库索引。

### 4.4 初始化数据（init_data.sql）

| 实体 | 条数 | 说明 |
|------|------|------|
| roles | 2 | admin（全部权限）、operator（8 条只读） |
| permissions | 19 | 存量 12 + 新增 7（`agent/model/prompt/knowledge/tool` 各 `module:list` + `role:*` + `permission:*` 共 7 个通配码） |
| role_permissions | 27 | admin 19 条 + operator 8 条 |
| users / user_roles | 1 / 1 | admin 用户（超管），挂 admin 角色 |
| model_providers | 5 | OpenAI / Anthropic / 阿里云 / 智谱 / DeepSeek |
| models | 10 | GPT-4o、Claude、Qwen、GLM、DeepSeek 等 |
| prompts / prompt_versions | 4 / 4 | 客服、代码审查、文案润色、翻译（各含 v1.0 快照） |
| knowledge_bases / documents / segments | 3 / 4 / 8 | 产品帮助、规章制度、技术知识库 |
| tools | 4 | 天气、搜索、计算器、代码执行器 |
| agents / agent_versions | 4 / 4 | 客服、代码审查、文案、数据分析（各含版本快照） |

> admin 密码哈希对应明文 `123456`（bcrypt，cost 12）。两个 SQL 已在空库顺序导入验证：15 表全部填充、外键零违规。

---

## 五、ER 高清图（PNG）

使用 `diagram-design` skill 的 **blueprint 蓝色预设**（冷白纸底 `#f4f7fb` + 海军蓝墨色 `#1a2744` + 蓝图蓝重点色 `#1b4f9c`，契合商用科技淡蓝主题、无红/粉），按子系统拆分渲染，`doc-wide` 画布、2 倍分辨率（2640×1640 高清）、内容居中。全部 7 张均通过 skill 的 `self_check` 与 `verify_geometry` 校验（0 finding）。产物：

| 文件 | 类型 | 覆盖内容 |
|------|------|---------|
| `er_concept_rbac.png` | 概念 ER | 权限域：User / Role / Permission 多对多关系（经关联表） |
| `er_concept_model_prompt.png` | 概念 ER | 模型域：Provider→Model、Prompt→PromptVersion |
| `er_concept_agent_kb.png` | 概念 ER | Agent 域（Agent→AgentVersion、Model 引用）+ RAG 域（KB→Document→Segment） |
| `er_physical_rbac.png` | 物理 schema | 5 张 RBAC 表，列级 PK/FK 锚点、CASCADE |
| `er_physical_business.png` | 物理 schema | 模型/Prompt/工具核心表，SET NULL 与级联 |
| `er_physical_agent.png` | 物理 schema | Agent + AgentVersion 版本快照表，列级锚点、CASCADE |
| `er_physical_knowledge.png` | 物理 schema | 知识库 3 表，级联删除与冗余 FK（虚线） |

概念层覆盖全部 13 实体，物理层覆盖全部 15 张表。对应的 `.html` 源文件存于同目录（可独立打开、可再导出 SVG/PDF）；字体走 Google Fonts，离线降级到系统 CJK 字体。

---

## 六、设计说明与约束

1. **不新增表/索引**：严格遵循 PRD，文档与 DDL 仅反映现有 ORM；预留模块不建表。
2. **JSON 字段**：SQLite 以 TEXT 存储、MySQL 用原生 JSON 类型；业务层（SQLAlchemy `JSON`）自动序列化，跨库透明。
3. **时间戳**：`created_at`/`updated_at` 服务端维护，DDL 提供默认值；`published_at`/`processed_at`/`last_login` 等可空时间由业务写入。
4. **软删除**：本版本均为物理删除，依赖外键级联（Agent→Model 例外，用 SET NULL 保留历史）。
5. **版本快照**：Prompt/Agent 的版本表保存配置/内容快照，`is_current` 标记当前版本，支持发布/回滚。
6. **缓存一致性**：Redis/fakeredis 仅存易失数据（验证码等），DB 为唯一事实源；缓存失效不影响数据完整性。

---

## 七、变更记录

| 日期 | 版本 | 内容 |
|------|------|------|
| 2026-12-18 | V1.0 | 首版：15 表 + 13 实体、双库 DDL、初始化数据、概念/物理 ER 图（blueprint 皮肤） |
