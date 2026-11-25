-- =====================================================================
-- GÓI D — Logic: công việc, tiến độ, đình trệ, lịch sử trạng thái
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================

-- ---------------------------------------------------------------------
-- VIEW
-- ---------------------------------------------------------------------
-- v_project_progress(project_id, title, total_tasks, done_tasks, progress_percent)
--   progress_percent = NULL khi chưa có task (hiển thị "Chưa có dữ liệu") — FR10
-- TODO(D): CREATE OR REPLACE VIEW v_project_progress AS ...

DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction) — gói B và E gọi
-- ---------------------------------------------------------------------
-- hp_log_status_change(p_project_id, p_actor_id, p_old_status, p_new_status, p_note)   -- B gọi
-- hp_end_task_assignments(p_project_id, p_user_id)                                    -- E gọi khi rời dự án
--   UPDATE task_assignment ta JOIN task t ... SET unassigned_at = NOW()
--   WHERE t.project_id = p_project_id AND ta.user_id = p_user_id AND ta.unassigned_at IS NULL

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------
-- sp_create_task(p_actor_id, p_project_id, p_title, p_description, p_due_date)     -- FR09, chỉ owner
-- sp_update_task(p_actor_id, p_task_id, p_title, p_description, p_due_date)
-- sp_assign_task(p_actor_id, p_task_id, p_user_id)            -- giao / giao lại (ON DUPLICATE KEY UPDATE)
-- sp_unassign_task(p_actor_id, p_task_id, p_user_id)
-- sp_update_task_status(p_actor_id, p_task_id, p_status)
--   Owner HOẶC người đang được giao. done -> completed_at = NOW(); mở lại -> completed_at = NULL

-- ---------------------------------------------------------------------
-- TRIGGER
-- ---------------------------------------------------------------------
-- trg_task_assignment_bi / _bu  BEFORE INSERT/UPDATE ON task_assignment
--   BR7: user phải là thành viên đang hoạt động (left_at IS NULL) của project chứa task
-- trg_task_ai  AFTER INSERT ON task                       -> project.last_activity_at = NOW()   (FR11)
-- trg_task_au  AFTER UPDATE ON task (khi status thay đổi) -> project.last_activity_at = NOW()
--   (Sửa tiêu đề/mô tả KHÔNG tính là hoạt động — quy ước FR11)
-- trg_task_bu  BEFORE UPDATE ON task -> SET NEW.updated_at = NOW()

-- ---------------------------------------------------------------------
-- TRUY VẤN (chỉ đọc)
-- ---------------------------------------------------------------------
-- sp_stale_projects(p_days)                -- dự án active, last_activity_at < NOW() - INTERVAL p_days DAY
-- sp_project_status_history(p_project_id)  -- lịch sử kèm tên người thay đổi

-- TODO(D): viết view / procedure / trigger trên tại đây

DELIMITER ;
