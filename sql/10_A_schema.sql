-- =====================================================================
-- GÓI A — Hồ sơ, kỹ năng cá nhân và gợi ý
-- Bảng: users, skill, user_skill
-- =====================================================================

CREATE TABLE users (
    id             INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    email          VARCHAR(255)  NOT NULL,
    password_hash  VARCHAR(255)  NOT NULL,            -- chỉ lưu mật khẩu đã băm
    full_name      VARCHAR(150)  NOT NULL,
    bio            TEXT          NULL,
    profile_url    VARCHAR(500)  NULL,                -- tham khảo, chưa xác minh
    created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_users        PRIMARY KEY (id),
    CONSTRAINT uq_users_email  UNIQUE (email)
) ENGINE=InnoDB;

CREATE TABLE skill (
    id    INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    name  VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_skill PRIMARY KEY (id)
    -- Báo cáo không đặt UNIQUE(name) cho SKILL; không có domain_id vì quan hệ N–N
) ENGINE=InnoDB;

CREATE TABLE user_skill (
    user_id   INT UNSIGNED  NOT NULL,
    skill_id  INT UNSIGNED  NOT NULL,
    level     TINYINT       NOT NULL,
    CONSTRAINT pk_user_skill        PRIMARY KEY (user_id, skill_id),
    CONSTRAINT fk_user_skill_user   FOREIGN KEY (user_id)  REFERENCES users(id),
    CONSTRAINT fk_user_skill_skill  FOREIGN KEY (skill_id) REFERENCES skill(id),
    CONSTRAINT ck_user_skill_level  CHECK (level BETWEEN 1 AND 5)          -- BR8
) ENGINE=InnoDB;
