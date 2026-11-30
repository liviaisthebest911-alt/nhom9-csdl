-- =====================================================================
-- GÓI D — Logic: công việc, tiến độ, đình trệ, lịch sử trạng thái
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================

-- ---------------------------------------------------------------------
-- VIEW
CREATE OR REPLACE VIEW v_project_progress AS
SELECT p.id AS project_id,
       p.title,
       COUNT(t.id) AS total_tasks,
       SUM(IF(t.status = 'done', 1, 0)) AS done_tasks,
       ROUND(100 * SUM(IF(t.status = 'done', 1, 0)) / NULLIF(COUNT(t.id), 0), 1) AS progress_percent
FROM project p
LEFT JOIN task t ON t.project_id = p.id
GROUP BY p.id, p.title;
-- ---------------------------------------------------------------------
-- v_project_progress(project_id, title, total_tasks, done_tasks, progress_percent)
--   progress_percent = NULL khi chưa có task (hiển thị "Chưa có dữ liệu") — FR10
-- TODO(D): CREATE OR REPLACE VIEW v_project_progress AS ...

DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction) — gói B và E gọi
-- ---------------------------------------------------------------------
-- hp_log_status_change(p_project_id, p_actor_id, p_old_status, p_new_status, p_note)   -- B gọi
  DELIMITER $$
CREATE PROCEDURE hp_log_status_change(
  IN p_project_id INT UNSIGNED, IN p_actor_id INT UNSIGNED,
  IN p_old_status VARCHAR(20),  IN p_new_status VARCHAR(20), IN p_note TEXT)
BEGIN
  -- KHÔNG có START TRANSACTION / COMMIT / ROLLBACK / EXIT HANDLER
  IF NOT EXISTS (SELECT 1 FROM project WHERE id = p_project_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Dự án không tồn tại';
  END IF;
  INSERT INTO project_status_history (project_id, changed_by, old_status, new_status, note)
  VALUES (p_project_id, p_actor_id, p_old_status, p_new_status, p_note);
END$$
DELIMITER ;
-- hp_end_task_assignments(p_project_id, p_user_id)                                    -- E gọi khi rời dự án
DELIMITER $$
CREATE PROCEDURE hp_end_task_assignments(IN p_project_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  UPDATE task_assignment ta
    JOIN task t ON t.id = ta.task_id
     SET ta.unassigned_at = NOW()
   WHERE t.project_id = p_project_id
     AND ta.user_id = p_user_id
     AND ta.unassigned_at IS NULL;
END$$
DELIMITER ;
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
DELIMITER $$

CREATE PROCEDURE sp_create_task(
  IN p_actor_id INT UNSIGNED, IN p_project_id INT UNSIGNED,
  IN p_title VARCHAR(200), IN p_description TEXT, IN p_due_date DATE)
BEGIN
  DECLARE v_locked INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT id INTO v_locked FROM project WHERE id = p_project_id FOR UPDATE;
    IF v_locked IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Dự án không tồn tại';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = p_project_id AND user_id = p_actor_id
                      AND role = 'owner' AND left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được tạo công việc';
    END IF;
    INSERT INTO task (project_id, title, description, due_date)
    VALUES (p_project_id, p_title, COALESCE(p_description, ''), p_due_date);
  COMMIT;
END$$

CREATE PROCEDURE sp_update_task(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED,
  IN p_title VARCHAR(200), IN p_description TEXT, IN p_due_date DATE)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_locked INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Công việc không tồn tại';
    END IF;
    SELECT id INTO v_locked FROM project WHERE id = v_project_id FOR UPDATE;
    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = p_actor_id
                      AND role = 'owner' AND left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được sửa công việc';
    END IF;
    UPDATE task
       SET title = p_title, description = COALESCE(p_description, ''), due_date = p_due_date
     WHERE id = p_task_id;
  COMMIT;
END$$

CREATE PROCEDURE sp_assign_task(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_locked INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Công việc không tồn tại';
    END IF;
    SELECT id INTO v_locked FROM project WHERE id = v_project_id FOR UPDATE;
    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = p_actor_id
                      AND role = 'owner' AND left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được giao công việc';
    END IF;
    -- BR7 do trigger trg_task_assignment_bi/_bu kiểm tra
    INSERT INTO task_assignment (task_id, user_id, assigned_at, unassigned_at)
    VALUES (p_task_id, p_user_id, NOW(), NULL)
    ON DUPLICATE KEY UPDATE assigned_at = NOW(), unassigned_at = NULL;
  COMMIT;
END$$

CREATE PROCEDURE sp_unassign_task(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_locked INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Công việc không tồn tại';
    END IF;
    SELECT id INTO v_locked FROM project WHERE id = v_project_id FOR UPDATE;
    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = p_actor_id
                      AND role = 'owner' AND left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được bỏ giao công việc';
    END IF;
    UPDATE task_assignment SET unassigned_at = NOW()
     WHERE task_id = p_task_id AND user_id = p_user_id AND unassigned_at IS NULL;
    IF ROW_COUNT() = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Người này hiện không được giao công việc';
    END IF;
  COMMIT;
END$$

CREATE PROCEDURE sp_update_task_status(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED, IN p_status VARCHAR(15))
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_locked INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_status NOT IN ('todo', 'in_progress', 'done') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Trạng thái công việc không hợp lệ';
  END IF;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Công việc không tồn tại';
    END IF;
    SELECT id INTO v_locked FROM project WHERE id = v_project_id FOR UPDATE;
    SELECT id INTO v_locked FROM task WHERE id = p_task_id FOR UPDATE;

    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = p_actor_id
                      AND role = 'owner' AND left_at IS NULL)
       AND NOT EXISTS (SELECT 1 FROM task_assignment
                        WHERE task_id = p_task_id AND user_id = p_actor_id
                          AND unassigned_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner hoặc người được giao mới đổi được trạng thái';
    END IF;

    -- status và completed_at đổi trong CÙNG một UPDATE (ck_task_done)
    UPDATE task
       SET status = p_status,
           completed_at = IF(p_status = 'done', COALESCE(completed_at, NOW()), NULL)
     WHERE id = p_task_id;
  COMMIT;
END$$

DELIMITER ;
-- ---------------------------------------------------------------------
-- TRIGGER
-- ---------------------------------------------------------------------
-- trg_task_assignment_bi / _bu  BEFORE INSERT/UPDATE ON task_assignment
--   BR7: user phải là thành viên đang hoạt động (left_at IS NULL) của project chứa task
-- trg_task_ai  AFTER INSERT ON task                       -> project.last_activity_at = NOW()   (FR11)
-- trg_task_au  AFTER UPDATE ON task (khi status thay đổi) -> project.last_activity_at = NOW()
--   (Sửa tiêu đề/mô tả KHÔNG tính là hoạt động — quy ước FR11)
-- trg_task_bu  BEFORE UPDATE ON task -> SET NEW.updated_at = NOW()
DELIMITER $$

CREATE TRIGGER trg_task_bu BEFORE UPDATE ON task
FOR EACH ROW
BEGIN
  SET NEW.updated_at = NOW();
END$$

CREATE TRIGGER trg_task_ai AFTER INSERT ON task
FOR EACH ROW
BEGIN
  UPDATE project SET last_activity_at = NOW() WHERE id = NEW.project_id;
END$$

CREATE TRIGGER trg_task_au AFTER UPDATE ON task
FOR EACH ROW
BEGIN
  IF OLD.status <> NEW.status THEN
    UPDATE project SET last_activity_at = NOW() WHERE id = NEW.project_id;
  END IF;
END$$

CREATE TRIGGER trg_task_assignment_bi BEFORE INSERT ON task_assignment
FOR EACH ROW
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  IF NEW.unassigned_at IS NULL THEN
    SELECT project_id INTO v_project_id FROM task WHERE id = NEW.task_id;
    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = NEW.user_id AND left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR7: Người được giao phải là thành viên đang hoạt động của dự án';
    END IF;
  END IF;
END$$

CREATE TRIGGER trg_task_assignment_bu BEFORE UPDATE ON task_assignment
FOR EACH ROW
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  IF NEW.unassigned_at IS NULL THEN
    SELECT project_id INTO v_project_id FROM task WHERE id = NEW.task_id;
    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = NEW.user_id AND left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR7: Người được giao phải là thành viên đang hoạt động của dự án';
    END IF;
  END IF;
END$$

DELIMITER ;
-- ---------------------------------------------------------------------
-- TRUY VẤN (chỉ đọc)
-- ---------------------------------------------------------------------
-- sp_stale_projects(p_days)                -- dự án active, last_activity_at < NOW() - INTERVAL p_days DAY
-- sp_project_status_history(p_project_id)  -- lịch sử kèm tên người thay đổi

-- TODO(D): viết view / procedure / trigger trên tại đây
DELIMITER $$

CREATE PROCEDURE sp_stale_projects(IN p_days INT)
BEGIN
  SELECT p.id AS project_id, p.title, p.last_activity_at,
         DATEDIFF(NOW(), p.last_activity_at) AS days_inactive
    FROM project p
   WHERE p.status = 'active'
     AND p.last_activity_at < NOW() - INTERVAL p_days DAY
   ORDER BY p.last_activity_at;
END$$

CREATE PROCEDURE sp_project_status_history(IN p_project_id INT UNSIGNED)
BEGIN
  SELECT h.id, h.old_status, h.new_status, h.changed_at,
         u.full_name AS changed_by_name, h.note
    FROM project_status_history h
    JOIN users u ON u.id = h.changed_by
   WHERE h.project_id = p_project_id
   ORDER BY h.changed_at, h.id;
END$$

DELIMITER ;
DELIMITER ;
