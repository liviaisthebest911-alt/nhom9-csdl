-- =====================================================================
-- GÓI D — Công việc, tiến độ và lịch sử
-- Bảng: task, task_assignment, project_status_history
-- =====================================================================

CREATE TABLE task (
    id            INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    project_id    INT UNSIGNED  NOT NULL,
    title         VARCHAR(200)  NOT NULL,
    description   TEXT          NOT NULL,
    status        VARCHAR(15)   NOT NULL DEFAULT 'todo',
    due_date      DATE          NULL,
    created_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at  DATETIME      NULL,                  -- xóa khi mở lại
    CONSTRAINT pk_task          PRIMARY KEY (id),
    CONSTRAINT fk_task_project  FOREIGN KEY (project_id) REFERENCES project(id),
    CONSTRAINT ck_task_status   CHECK (status IN ('todo','in_progress','done')),
    -- done phải có completed_at; trạng thái khác để trống
    CONSTRAINT ck_task_done     CHECK ((status = 'done') = (completed_at IS NOT NULL)),
    CONSTRAINT ck_task_time     CHECK (updated_at >= created_at
                                       AND (completed_at IS NULL OR completed_at >= created_at))
) ENGINE=InnoDB;

CREATE TABLE task_assignment (
    task_id        INT UNSIGNED  NOT NULL,
    user_id        INT UNSIGNED  NOT NULL,
    assigned_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    unassigned_at  DATETIME      NULL,                 -- NULL = đang được giao
    CONSTRAINT pk_task_assignment       PRIMARY KEY (task_id, user_id),
    CONSTRAINT fk_task_assignment_task  FOREIGN KEY (task_id) REFERENCES task(id),
    CONSTRAINT fk_task_assignment_user  FOREIGN KEY (user_id) REFERENCES users(id),
    CONSTRAINT ck_task_assignment_time  CHECK (unassigned_at IS NULL OR unassigned_at >= assigned_at)  -- BR14
    -- Không lưu project_id (đã có ở task) -> kiểm tra cùng dự án bằng trigger (BR7)
) ENGINE=InnoDB;

CREATE TABLE project_status_history (
    id          INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    project_id  INT UNSIGNED  NOT NULL,
    changed_by  INT UNSIGNED  NOT NULL,                -- thay đổi tự động dùng tài khoản hệ thống (users.id = 1)
    old_status  VARCHAR(20)   NOT NULL,
    new_status  VARCHAR(20)   NOT NULL,
    changed_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    note        TEXT          NULL,
    CONSTRAINT pk_psh          PRIMARY KEY (id),
    CONSTRAINT fk_psh_project  FOREIGN KEY (project_id) REFERENCES project(id),
    CONSTRAINT fk_psh_user     FOREIGN KEY (changed_by) REFERENCES users(id),
    CONSTRAINT ck_psh_old      CHECK (old_status IN ('planning','active','paused','completed','cancelled')),
    CONSTRAINT ck_psh_new      CHECK (new_status IN ('planning','active','paused','completed','cancelled')),
    CONSTRAINT ck_psh_changed  CHECK (old_status <> new_status)
) ENGINE=InnoDB;

CREATE INDEX ix_psh_project_time ON project_status_history (project_id, changed_at);
