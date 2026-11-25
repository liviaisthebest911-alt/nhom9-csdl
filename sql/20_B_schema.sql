-- =====================================================================
-- GÓI B — Dự án và lĩnh vực
-- Bảng: domain, skill_domain, project, project_domain
-- =====================================================================

CREATE TABLE domain (
    id    INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    name  VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_domain       PRIMARY KEY (id),
    CONSTRAINT uq_domain_name  UNIQUE (name)
) ENGINE=InnoDB;

CREATE TABLE skill_domain (
    skill_id   INT UNSIGNED  NOT NULL,
    domain_id  INT UNSIGNED  NOT NULL,
    CONSTRAINT pk_skill_domain         PRIMARY KEY (skill_id, domain_id),
    CONSTRAINT fk_skill_domain_skill   FOREIGN KEY (skill_id)  REFERENCES skill(id),
    CONSTRAINT fk_skill_domain_domain  FOREIGN KEY (domain_id) REFERENCES domain(id)
) ENGINE=InnoDB;

CREATE TABLE project (
    id                INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    creator_id        INT UNSIGNED  NOT NULL,          -- người tạo ban đầu, không đổi khi bàn giao (BR3)
    title             VARCHAR(200)  NOT NULL,
    description       TEXT          NOT NULL,
    status            VARCHAR(20)   NOT NULL DEFAULT 'planning',
    repository_url    VARCHAR(500)  NULL,
    created_at        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_activity_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,  -- khởi tạo = created_at
    CONSTRAINT pk_project          PRIMARY KEY (id),
    CONSTRAINT fk_project_creator  FOREIGN KEY (creator_id) REFERENCES users(id),
    CONSTRAINT ck_project_status   CHECK (status IN ('planning','active','paused','completed','cancelled')),
    CONSTRAINT ck_project_activity CHECK (last_activity_at >= created_at)
) ENGINE=InnoDB;

-- Tìm kiếm theo từ khóa (FR05) và lọc dự án đình trệ (FR11)
CREATE FULLTEXT INDEX ft_project_text ON project (title, description);
CREATE INDEX ix_project_status_activity ON project (status, last_activity_at);

CREATE TABLE project_domain (
    project_id  INT UNSIGNED  NOT NULL,
    domain_id   INT UNSIGNED  NOT NULL,
    CONSTRAINT pk_project_domain          PRIMARY KEY (project_id, domain_id),
    CONSTRAINT fk_project_domain_project  FOREIGN KEY (project_id) REFERENCES project(id),
    CONSTRAINT fk_project_domain_domain   FOREIGN KEY (domain_id)  REFERENCES domain(id)
) ENGINE=InnoDB;
