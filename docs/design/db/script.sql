-- ============================================================================
-- 辰光 Agent 平台 · 数据库建表脚本 (script.sql)
-- ----------------------------------------------------------------------------
-- 设计基线 : docs/prd/PROJECT_SPEC_V3.md §3.7 / §8
--            src/modules 各模块下的 model.py（9 个文件、13 实体类 / 15 张表）
--            src/core/base_model.py（BaseModel 公共字段）
-- 选型策略 : 关系型数据库生产选型 MySQL 8.4；开发阶段使用 SQLite（aiosqlite）。
--            本文件含两套 DDL：
--              · 第一段【SQLite 版】—— 当前开发阶段可直接执行
--              · MySQL 8.4 版见同目录 script_mysql.sql（上线时直接执行）
-- 关键差异 : id 主键 SQLite=INTEGER AUTOINCREMENT / MySQL=BIGINT AUTO_INCREMENT
--            JSON 字段 SQLite=TEXT / MySQL=JSON
--            布尔     SQLite=INTEGER(0/1) / MySQL=TINYINT(1)
--            小数     SQLite=NUMERIC / MySQL=DECIMAL
--            created_at/updated_at 由服务端 func.now() 维护，DDL 给默认值。
-- 约定     : 不新增索引或表（PRD §3.5 明确）；仅保留 ORM 已声明的 unique/index。
-- 编码     : UTF-8
-- ============================================================================


-- ###########################################################################
-- 第一段：SQLite 版（当前开发阶段，可直接执行）
-- 启用外键约束（SQLite 默认关闭）
-- ###########################################################################
PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------------
-- 1. users 用户表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    username        VARCHAR(50)  NOT NULL,
    email           VARCHAR(100) NOT NULL,
    hashed_password VARCHAR(255) NOT NULL,
    is_active       INTEGER      NOT NULL DEFAULT 1,
    is_superuser    INTEGER      NOT NULL DEFAULT 0,
    last_login      DATETIME,
    created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS ix_users_username ON users (username);
CREATE UNIQUE INDEX IF NOT EXISTS ix_users_email    ON users (email);

-- ---------------------------------------------------------------------------
-- 2. roles 角色表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS roles (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    code        VARCHAR(100) NOT NULL UNIQUE,
    name        VARCHAR(100) NOT NULL,
    description VARCHAR(200),
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------------
-- 3. permissions 权限表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS permissions (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    code        VARCHAR(100) NOT NULL UNIQUE,
    name        VARCHAR(100) NOT NULL,
    description VARCHAR(200),
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------------
-- 4. user_roles 用户-角色关联表（复合主键天然防重复）
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS user_roles (
    user_id  INTEGER NOT NULL,
    role_id  INTEGER NOT NULL,
    PRIMARY KEY (user_id, role_id),
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    FOREIGN KEY (role_id) REFERENCES roles (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 5. role_permissions 角色-权限关联表（复合主键天然防重复）
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS role_permissions (
    role_id       INTEGER NOT NULL,
    permission_id INTEGER NOT NULL,
    PRIMARY KEY (role_id, permission_id),
    FOREIGN KEY (role_id)       REFERENCES roles (id)       ON DELETE CASCADE,
    FOREIGN KEY (permission_id) REFERENCES permissions (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 6. model_providers 模型供应商表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS model_providers (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    name        VARCHAR(100)  NOT NULL,
    type        VARCHAR(50)   NOT NULL,
    status      VARCHAR(50)   NOT NULL DEFAULT 'disconnected',
    endpoint    VARCHAR(500)  NOT NULL,
    api_key     TEXT,
    description VARCHAR(500),
    created_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------------
-- 7. models 大模型表 (LLMModel)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS models (
    id             INTEGER PRIMARY KEY AUTOINCREMENT,
    name           VARCHAR(100)  NOT NULL,
    model_id       VARCHAR(100)  NOT NULL UNIQUE,
    provider_id    INTEGER       NOT NULL,
    capabilities   VARCHAR(500),
    context_length INTEGER       NOT NULL DEFAULT 4096,
    status         VARCHAR(50)   NOT NULL DEFAULT 'available',
    input_price    NUMERIC(10,6) NOT NULL DEFAULT 0,
    output_price   NUMERIC(10,6) NOT NULL DEFAULT 0,
    currency       VARCHAR(10)   NOT NULL DEFAULT 'USD',
    is_default     INTEGER       NOT NULL DEFAULT 0,
    description    TEXT,
    created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (provider_id) REFERENCES model_providers (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 8. prompts Prompt 模板表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS prompts (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    name        VARCHAR(200) NOT NULL,
    description VARCHAR(500),
    category    VARCHAR(50)  NOT NULL DEFAULT 'general',
    tags        TEXT,                       -- JSON 数组；MySQL 版为 JSON
    content     TEXT         NOT NULL,
    variables   TEXT,                       -- JSON 数组；MySQL 版为 JSON
    version     VARCHAR(50)  NOT NULL DEFAULT 'v0.1',
    status      VARCHAR(50)  NOT NULL DEFAULT 'draft',
    created_by  VARCHAR(100),
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------------
-- 9. prompt_versions Prompt 版本表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS prompt_versions (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    prompt_id    INTEGER      NOT NULL,
    version      VARCHAR(50)  NOT NULL,
    content      TEXT         NOT NULL,
    changelog    VARCHAR(500),
    is_current   INTEGER      NOT NULL DEFAULT 0,
    published_by VARCHAR(100),
    published_at DATETIME,
    created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (prompt_id) REFERENCES prompts (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 10. agents Agent 表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS agents (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    name          VARCHAR(200) NOT NULL,
    description   TEXT,
    type          VARCHAR(50)  NOT NULL,
    status        VARCHAR(50)  NOT NULL DEFAULT 'draft',
    model_id      INTEGER,                   -- 可空；删除模型时 SET NULL
    config        TEXT,                      -- JSON；MySQL 版为 JSON
    success_rate  NUMERIC(5,2) NOT NULL DEFAULT 0,
    call_count_7d INTEGER      NOT NULL DEFAULT 0,
    version       VARCHAR(50)  NOT NULL DEFAULT 'v0.1',
    created_by    VARCHAR(100),
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (model_id) REFERENCES models (id) ON DELETE SET NULL
);

-- ---------------------------------------------------------------------------
-- 11. agent_versions Agent 版本快照表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS agent_versions (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id     INTEGER      NOT NULL,
    version      VARCHAR(50)  NOT NULL,
    config       TEXT,                      -- JSON 快照；MySQL 版为 JSON
    changelog    VARCHAR(500),
    is_current   INTEGER      NOT NULL DEFAULT 0,
    published_by VARCHAR(100),
    published_at DATETIME,
    created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (agent_id) REFERENCES agents (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 12. knowledge_bases 知识库表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS knowledge_bases (
    id                   INTEGER PRIMARY KEY AUTOINCREMENT,
    name                 VARCHAR(200) NOT NULL,
    description          VARCHAR(500),
    status               VARCHAR(50)  NOT NULL DEFAULT 'empty',
    document_count       INTEGER      NOT NULL DEFAULT 0,
    segment_count        INTEGER      NOT NULL DEFAULT 0,
    embedding_model      VARCHAR(100) NOT NULL DEFAULT 'text-embedding-ada-002',
    chunk_method         VARCHAR(20)  NOT NULL DEFAULT 'fixed',
    chunk_size           INTEGER      NOT NULL DEFAULT 500,
    chunk_overlap        INTEGER      NOT NULL DEFAULT 50,
    retrieval_strategy   VARCHAR(20)  NOT NULL DEFAULT 'hybrid',
    top_k                INTEGER      NOT NULL DEFAULT 5,
    similarity_threshold REAL         NOT NULL DEFAULT 0.7,
    created_by           VARCHAR(100),
    created_at           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------------
-- 13. documents 文档表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS documents (
    id                INTEGER PRIMARY KEY AUTOINCREMENT,
    knowledge_base_id INTEGER      NOT NULL,
    file_name         VARCHAR(500) NOT NULL,
    file_type         VARCHAR(50)  NOT NULL,
    file_size         VARCHAR(50),
    minio_path        VARCHAR(1000),
    status            VARCHAR(50)  NOT NULL DEFAULT 'pending',
    segment_count     INTEGER      NOT NULL DEFAULT 0,
    word_count        INTEGER      NOT NULL DEFAULT 0,
    error_message     TEXT,
    uploaded_by       VARCHAR(100),
    processed_at      DATETIME,
    created_at        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (knowledge_base_id) REFERENCES knowledge_bases (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 14. segments 文档分段表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS segments (
    id                INTEGER PRIMARY KEY AUTOINCREMENT,
    knowledge_base_id INTEGER NOT NULL,
    document_id       INTEGER NOT NULL,
    position          INTEGER NOT NULL,
    content           TEXT    NOT NULL,
    word_count        INTEGER NOT NULL DEFAULT 0,
    token_count       INTEGER NOT NULL DEFAULT 0,
    hit_count         INTEGER NOT NULL DEFAULT 0,
    created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (knowledge_base_id) REFERENCES knowledge_bases (id) ON DELETE CASCADE,
    FOREIGN KEY (document_id)       REFERENCES documents (id)       ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 15. tools 工具表
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tools (
    id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    name               VARCHAR(200) NOT NULL UNIQUE,
    description        TEXT,
    type               VARCHAR(50)  NOT NULL,
    status             VARCHAR(50)  NOT NULL DEFAULT 'disabled',
    config             TEXT,                      -- JSON；MySQL 版为 JSON
    function_definition TEXT,                     -- JSON (OpenAI function calling)；MySQL 版为 JSON
    call_count_7d      INTEGER      NOT NULL DEFAULT 0,
    success_rate       NUMERIC(5,2) NOT NULL DEFAULT 0,
    avg_latency        INTEGER      NOT NULL DEFAULT 0,
    created_by         VARCHAR(100),
    created_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);
