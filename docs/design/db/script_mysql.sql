-- ============================================================================
-- 辰光 Agent 平台 · MySQL 8.4 建表脚本 (script_mysql.sql)
-- ----------------------------------------------------------------------------
-- 上线阶段执行（开发阶段请用 script.sql 的 SQLite 版）。
-- 与 script.sql 字段一一对应；id=BIGINT AUTO_INCREMENT / JSON 原生类型 /
-- 布尔=TINYINT(1) / 小数=DECIMAL；引擎 InnoDB，字符集 utf8mb4。
-- 设计基线：docs/prd/PROJECT_SPEC_V3.md §3.7、src/modules/*/model.py
-- 编码：UTF-8
-- ============================================================================

CREATE DATABASE IF NOT EXISTS chenguang
    DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE chenguang;

CREATE TABLE users (
    id              BIGINT       NOT NULL AUTO_INCREMENT,
    username        VARCHAR(50)  NOT NULL,
    email           VARCHAR(100) NOT NULL,
    hashed_password VARCHAR(255) NOT NULL,
    is_active       TINYINT(1)   NOT NULL DEFAULT 1,
    is_superuser    TINYINT(1)   NOT NULL DEFAULT 0,
    last_login      DATETIME     NULL,
    created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_users_username (username),
    UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE roles (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    code        VARCHAR(100) NOT NULL,
    name        VARCHAR(100) NOT NULL,
    description VARCHAR(200) NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_roles_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE permissions (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    code        VARCHAR(100) NOT NULL,
    name        VARCHAR(100) NOT NULL,
    description VARCHAR(200) NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_permissions_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE user_roles (
    user_id BIGINT NOT NULL,
    role_id BIGINT NOT NULL,
    PRIMARY KEY (user_id, role_id),
    CONSTRAINT fk_ur_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_ur_role FOREIGN KEY (role_id) REFERENCES roles (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE role_permissions (
    role_id       BIGINT NOT NULL,
    permission_id BIGINT NOT NULL,
    PRIMARY KEY (role_id, permission_id),
    CONSTRAINT fk_rp_role  FOREIGN KEY (role_id)       REFERENCES roles (id)       ON DELETE CASCADE,
    CONSTRAINT fk_rp_perm  FOREIGN KEY (permission_id) REFERENCES permissions (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE model_providers (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    name        VARCHAR(100) NOT NULL,
    type        VARCHAR(50)  NOT NULL,
    status      VARCHAR(50)  NOT NULL DEFAULT 'disconnected',
    endpoint    VARCHAR(500) NOT NULL,
    api_key     TEXT         NULL,
    description VARCHAR(500) NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE models (
    id             BIGINT        NOT NULL AUTO_INCREMENT,
    name           VARCHAR(100)  NOT NULL,
    model_id       VARCHAR(100)  NOT NULL,
    provider_id    BIGINT        NOT NULL,
    capabilities   VARCHAR(500)  NULL,
    context_length INT           NOT NULL DEFAULT 4096,
    status         VARCHAR(50)   NOT NULL DEFAULT 'available',
    input_price    DECIMAL(10,6) NOT NULL DEFAULT 0,
    output_price   DECIMAL(10,6) NOT NULL DEFAULT 0,
    currency       VARCHAR(10)   NOT NULL DEFAULT 'USD',
    is_default     TINYINT(1)    NOT NULL DEFAULT 0,
    description    TEXT          NULL,
    created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_models_model_id (model_id),
    CONSTRAINT fk_models_provider FOREIGN KEY (provider_id) REFERENCES model_providers (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE prompts (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    name        VARCHAR(200) NOT NULL,
    description VARCHAR(500) NULL,
    category    VARCHAR(50)  NOT NULL DEFAULT 'general',
    tags        JSON         NULL,
    content     TEXT         NOT NULL,
    variables   JSON         NULL,
    version     VARCHAR(50)  NOT NULL DEFAULT 'v0.1',
    status      VARCHAR(50)  NOT NULL DEFAULT 'draft',
    created_by  VARCHAR(100) NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE prompt_versions (
    id           BIGINT       NOT NULL AUTO_INCREMENT,
    prompt_id    BIGINT       NOT NULL,
    version      VARCHAR(50)  NOT NULL,
    content      TEXT         NOT NULL,
    changelog    VARCHAR(500) NULL,
    is_current   TINYINT(1)   NOT NULL DEFAULT 0,
    published_by VARCHAR(100) NULL,
    published_at DATETIME     NULL,
    created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_pv_prompt FOREIGN KEY (prompt_id) REFERENCES prompts (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE agents (
    id            BIGINT       NOT NULL AUTO_INCREMENT,
    name          VARCHAR(200) NOT NULL,
    description   TEXT         NULL,
    type          VARCHAR(50)  NOT NULL,
    status        VARCHAR(50)  NOT NULL DEFAULT 'draft',
    model_id      BIGINT       NULL,
    config        JSON         NULL,
    success_rate  DECIMAL(5,2) NOT NULL DEFAULT 0,
    call_count_7d INT          NOT NULL DEFAULT 0,
    version       VARCHAR(50)  NOT NULL DEFAULT 'v0.1',
    created_by    VARCHAR(100) NULL,
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_agents_model FOREIGN KEY (model_id) REFERENCES models (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE agent_versions (
    id           BIGINT       NOT NULL AUTO_INCREMENT,
    agent_id     BIGINT       NOT NULL,
    version      VARCHAR(50)  NOT NULL,
    config       JSON         NULL,
    changelog    VARCHAR(500) NULL,
    is_current   TINYINT(1)   NOT NULL DEFAULT 0,
    published_by VARCHAR(100) NULL,
    published_at DATETIME     NULL,
    created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_av_agent FOREIGN KEY (agent_id) REFERENCES agents (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE knowledge_bases (
    id                   BIGINT       NOT NULL AUTO_INCREMENT,
    name                 VARCHAR(200) NOT NULL,
    description          VARCHAR(500) NULL,
    status               VARCHAR(50)  NOT NULL DEFAULT 'empty',
    document_count       INT          NOT NULL DEFAULT 0,
    segment_count        INT          NOT NULL DEFAULT 0,
    embedding_model      VARCHAR(100) NOT NULL DEFAULT 'text-embedding-ada-002',
    chunk_method         VARCHAR(20)  NOT NULL DEFAULT 'fixed',
    chunk_size           INT          NOT NULL DEFAULT 500,
    chunk_overlap        INT          NOT NULL DEFAULT 50,
    retrieval_strategy   VARCHAR(20)  NOT NULL DEFAULT 'hybrid',
    top_k                INT          NOT NULL DEFAULT 5,
    similarity_threshold FLOAT        NOT NULL DEFAULT 0.7,
    created_by           VARCHAR(100) NULL,
    created_at           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE documents (
    id                BIGINT        NOT NULL AUTO_INCREMENT,
    knowledge_base_id BIGINT        NOT NULL,
    file_name         VARCHAR(500)  NOT NULL,
    file_type         VARCHAR(50)   NOT NULL,
    file_size         VARCHAR(50)   NULL,
    minio_path        VARCHAR(1000) NULL,
    status            VARCHAR(50)   NOT NULL DEFAULT 'pending',
    segment_count     INT           NOT NULL DEFAULT 0,
    word_count        INT           NOT NULL DEFAULT 0,
    error_message     TEXT          NULL,
    uploaded_by       VARCHAR(100)  NULL,
    processed_at      DATETIME      NULL,
    created_at        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_doc_kb FOREIGN KEY (knowledge_base_id) REFERENCES knowledge_bases (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE segments (
    id                BIGINT   NOT NULL AUTO_INCREMENT,
    knowledge_base_id BIGINT   NOT NULL,
    document_id       BIGINT   NOT NULL,
    position          INT      NOT NULL,
    content           TEXT     NOT NULL,
    word_count        INT      NOT NULL DEFAULT 0,
    token_count       INT      NOT NULL DEFAULT 0,
    hit_count         INT      NOT NULL DEFAULT 0,
    created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_seg_kb  FOREIGN KEY (knowledge_base_id) REFERENCES knowledge_bases (id) ON DELETE CASCADE,
    CONSTRAINT fk_seg_doc FOREIGN KEY (document_id)       REFERENCES documents (id)       ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE tools (
    id                 BIGINT       NOT NULL AUTO_INCREMENT,
    name               VARCHAR(200) NOT NULL,
    description        TEXT         NULL,
    type               VARCHAR(50)  NOT NULL,
    status             VARCHAR(50)  NOT NULL DEFAULT 'disabled',
    config             JSON         NULL,
    function_definition JSON        NULL,
    call_count_7d      INT          NOT NULL DEFAULT 0,
    success_rate       DECIMAL(5,2) NOT NULL DEFAULT 0,
    avg_latency        INT          NOT NULL DEFAULT 0,
    created_by         VARCHAR(100) NULL,
    created_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_tools_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
