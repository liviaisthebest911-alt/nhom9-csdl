-- =====================================================================
-- GÓI E — Thành viên, đảm nhiệm và bàn giao
-- Bảng: project_member, position_assignment, project_handover
-- =====================================================================

CREATE TABLE project_member (
    project_id  INT UNSIGNED  NOT NULL,
    user_id     INT UNSIGNED  NOT NULL,
    role        VARCHAR(10)   NOT NULL DEFAULT 'member',
    joined_at   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    left_at     DATETIME      NULL,                    -- NULL = đang hoạt động
    -- Thay cho partial unique index: = 1 khi là owner đang hoạt động, NULL trong mọi trường hợp khác
    active_owner_flag  TINYINT AS (IF(role = 'owner' AND left_at IS NULL, 1, NULL)) STORED,
    CONSTRAINT pk_project_member          PRIMARY KEY (project_id, user_id),       -- BR1
    CONSTRAINT fk_project_member_project  FOREIGN KEY (project_id) REFERENCES project(id),
    CONSTRAINT fk_project_member_user     FOREIGN KEY (user_id)    REFERENCES users(id),
    CONSTRAINT ck_project_member_role     CHECK (role IN ('owner','member')),
    CONSTRAINT ck_project_member_time     CHECK (left_at IS NULL OR left_at >= joined_at),  -- BR14
    -- TỐI ĐA một owner đang hoạt động / dự án (BR2, BR13).
    -- "ÍT NHẤT một" được bảo đảm trong các procedure tạo dự án / bàn giao / rời dự án.
    CONSTRAINT uq_project_one_active_owner UNIQUE (project_id, active_owner_flag)
) ENGINE=InnoDB;

CREATE INDEX ix_project_member_user ON project_member (user_id, left_at);

CREATE TABLE position_assignment (
    user_id      INT UNSIGNED  NOT NULL,
    position_id  INT UNSIGNED  NOT NULL,
    started_at   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ended_at     DATETIME      NULL,                   -- NULL = đang đảm nhiệm
    CONSTRAINT pk_position_assignment           PRIMARY KEY (user_id, position_id),
    CONSTRAINT fk_position_assignment_user      FOREIGN KEY (user_id)     REFERENCES users(id),
    CONSTRAINT fk_position_assignment_position  FOREIGN KEY (position_id) REFERENCES positions(id),
    CONSTRAINT ck_position_assignment_time      CHECK (ended_at IS NULL OR ended_at >= started_at)  -- BR14
    -- Không lưu project_id (đã có ở position) -> kiểm tra cùng dự án bằng trigger (BR7)
) ENGINE=InnoDB;

-- Đếm người đang đảm nhiệm theo vị trí (remaining_slots)
CREATE INDEX ix_position_assignment_pos ON position_assignment (position_id, ended_at);

CREATE TABLE project_handover (
    id            INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    project_id    INT UNSIGNED  NOT NULL,
    from_user_id  INT UNSIGNED  NOT NULL,
    to_user_id    INT UNSIGNED  NOT NULL,
    requested_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status        VARCHAR(10)   NOT NULL DEFAULT 'pending',
    note          TEXT          NULL,                  -- hướng dẫn bàn giao; KHÔNG ghi mật khẩu/token
    decided_at    DATETIME      NULL,
    pending_flag  TINYINT AS (IF(status = 'pending', 1, NULL)) STORED,
    CONSTRAINT pk_project_handover          PRIMARY KEY (id),
    CONSTRAINT fk_handover_project          FOREIGN KEY (project_id)   REFERENCES project(id),
    CONSTRAINT fk_handover_from             FOREIGN KEY (from_user_id) REFERENCES users(id),
    CONSTRAINT fk_handover_to               FOREIGN KEY (to_user_id)   REFERENCES users(id),
    CONSTRAINT ck_handover_status           CHECK (status IN ('pending','accepted','rejected','cancelled')),
    CONSTRAINT ck_handover_diff_user        CHECK (from_user_id <> to_user_id),             -- BR10
    -- accepted/rejected phải có decided_at; pending/cancelled để trống
    CONSTRAINT ck_handover_decision         CHECK ((status IN ('accepted','rejected')) = (decided_at IS NOT NULL)),
    CONSTRAINT ck_handover_time             CHECK (decided_at IS NULL OR decided_at >= requested_at),
    -- Chỉ một yêu cầu pending / dự án (FR12)
    CONSTRAINT uq_handover_one_pending      UNIQUE (project_id, pending_flag)
) ENGINE=InnoDB;
