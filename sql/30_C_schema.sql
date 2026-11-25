-- =====================================================================
-- GÓI C — Vị trí tuyển và ứng tuyển
-- Bảng: positions (= POSITION trong báo cáo), position_skill_requirement, application
-- =====================================================================

CREATE TABLE positions (
    id           INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    project_id   INT UNSIGNED  NOT NULL,
    title        VARCHAR(150)  NOT NULL,
    description  TEXT          NOT NULL,
    slots        INT UNSIGNED  NOT NULL,               -- tổng số người cần (BR5)
    status       VARCHAR(10)   NOT NULL DEFAULT 'open',
    created_at   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    closed_at    DATETIME      NULL,                   -- đặt về NULL khi mở lại
    CONSTRAINT pk_position          PRIMARY KEY (id),
    CONSTRAINT fk_position_project  FOREIGN KEY (project_id) REFERENCES project(id),
    CONSTRAINT ck_position_slots    CHECK (slots > 0),
    CONSTRAINT ck_position_status   CHECK (status IN ('open','closed')),
    -- closed phải có closed_at; open để trống
    CONSTRAINT ck_position_closed   CHECK ((status = 'closed') = (closed_at IS NOT NULL)),
    CONSTRAINT ck_position_time     CHECK (closed_at IS NULL OR closed_at >= created_at)
) ENGINE=InnoDB;

CREATE FULLTEXT INDEX ft_position_text ON positions (title, description);

CREATE TABLE position_skill_requirement (
    position_id  INT UNSIGNED  NOT NULL,
    skill_id     INT UNSIGNED  NOT NULL,
    min_level    TINYINT       NOT NULL,
    CONSTRAINT pk_psr           PRIMARY KEY (position_id, skill_id),
    CONSTRAINT fk_psr_position  FOREIGN KEY (position_id) REFERENCES positions(id),
    CONSTRAINT fk_psr_skill     FOREIGN KEY (skill_id)    REFERENCES skill(id),
    CONSTRAINT ck_psr_min_level CHECK (min_level BETWEEN 1 AND 5)          -- BR8
) ENGINE=InnoDB;

CREATE TABLE application (
    id            INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    position_id   INT UNSIGNED  NOT NULL,
    applicant_id  INT UNSIGNED  NOT NULL,
    processed_by  INT UNSIGNED  NULL,                  -- trống khi chưa xử lý
    message       TEXT          NULL,
    status        VARCHAR(10)   NOT NULL DEFAULT 'pending',
    applied_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    decided_at    DATETIME      NULL,
    -- Thay cho partial unique index (MySQL/MariaDB không có):
    -- cột = 1 khi đơn đang pending, NULL khi đã kết thúc. UNIQUE bỏ qua NULL.
    pending_flag  TINYINT AS (IF(status = 'pending', 1, NULL)) STORED,
    CONSTRAINT pk_application            PRIMARY KEY (id),
    CONSTRAINT fk_application_position   FOREIGN KEY (position_id)  REFERENCES positions(id),
    CONSTRAINT fk_application_applicant  FOREIGN KEY (applicant_id) REFERENCES users(id),
    CONSTRAINT fk_application_processor  FOREIGN KEY (processed_by) REFERENCES users(id),
    CONSTRAINT ck_application_status     CHECK (status IN ('pending','accepted','rejected','withdrawn')),
    -- accepted/rejected phải có processed_by, decided_at; pending/withdrawn để trống
    CONSTRAINT ck_application_decision   CHECK (
           (status IN ('accepted','rejected') AND processed_by IS NOT NULL AND decided_at IS NOT NULL)
        OR (status IN ('pending','withdrawn') AND processed_by IS NULL     AND decided_at IS NULL)
    ),
    CONSTRAINT ck_application_time       CHECK (decided_at IS NULL OR decided_at >= applied_at),
    -- Chỉ một đơn pending cho mỗi cặp (applicant, position) — FR06
    CONSTRAINT uq_application_one_pending UNIQUE (applicant_id, position_id, pending_flag)
) ENGINE=InnoDB;
