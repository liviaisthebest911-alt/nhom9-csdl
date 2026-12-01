-- =====================================================================
-- GÓI D — Logic: công việc, tiến độ, đình trệ, lịch sử trạng thái
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================

-- ---------------------------------------------------------------------
-- VIEW
-- ---------------------------------------------------------------------
-- v_project_progress(project_id, title, total_tasks, done_tasks, progress_percent, tien_do)
--   progress_percent = NULL khi chưa có task; cột tien_do hiển thị "Chưa có dữ liệu" — FR10
CREATE OR REPLACE VIEW v_project_progress AS
SELECT p.id AS project_id,
       p.title,
       COUNT(t.id) AS total_tasks,
       COALESCE(SUM(t.status = 'done'), 0) AS done_tasks,
       ROUND(100 * SUM(t.status = 'done') / NULLIF(COUNT(t.id), 0), 1) AS progress_percent,
       IF(COUNT(t.id) = 0, 'Chưa có dữ liệu',
          CONCAT(ROUND(100 * SUM(t.status = 'done') / COUNT(t.id), 1), '%')) AS tien_do
  FROM project p
  LEFT JOIN task t ON t.project_id = p.id
 GROUP BY p.id, p.title;

DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction) — gói B và E gọi
-- ---------------------------------------------------------------------
-- hp_log_status_change(p_project_id, p_actor_id, p_old_status, p_new_status, p_note)   -- B gọi
DROP PROCEDURE IF EXISTS hp_log_status_change$$
CREATE PROCEDURE hp_log_status_change(
  IN p_project_id INT UNSIGNED, IN p_actor_id INT UNSIGNED,
  IN p_old_status VARCHAR(20),  IN p_new_status VARCHAR(20), IN p_note TEXT)
BEGIN
  -- KHÔNG có START TRANSACTION / COMMIT / ROLLBACK / EXIT HANDLER
  IF NOT EXISTS (SELECT 1 FROM project WHERE id = p_project_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Dự án không tồn tại';
  END IF;
  INSERT INTO project_status_history (project_id, changed_by, old_status, new_status, note)
  VALUES (p_project_id, p_actor_id, p_old_status, p_new_status, NULLIF(TRIM(p_note), ''));
END$$

-- hp_end_task_assignments(p_project_id, p_user_id)                                    -- E gọi khi rời dự án
DROP PROCEDURE IF EXISTS hp_end_task_assignments$$
CREATE PROCEDURE hp_end_task_assignments(IN p_project_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  UPDATE task_assignment ta
    JOIN task t ON t.id = ta.task_id
     SET ta.unassigned_at = NOW()
   WHERE t.project_id = p_project_id
     AND ta.user_id = p_user_id
     AND ta.unassigned_at IS NULL;
END$$

-- Dùng nội bộ gói D: khóa dòng project (đầu thứ tự khóa, CONVENTIONS mục 5) rồi kiểm tra
-- người gọi là owner (BR9). Đọc project_member không khóa: project đã bị khóa nên bàn giao
-- owner (cũng khóa project trước) không chen vào được. Trả về trạng thái dự án.
DROP PROCEDURE IF EXISTS hp_task_lock_project$$
CREATE PROCEDURE hp_task_lock_project(
  IN  p_project_id INT UNSIGNED,
  IN  p_actor_id   INT UNSIGNED,
  IN  p_message    VARCHAR(200),
  OUT p_status     VARCHAR(20))
BEGIN
  SET p_status = NULL;
  SELECT status INTO p_status FROM project WHERE id = p_project_id FOR UPDATE;
  IF p_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Dự án không tồn tại';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM project_member
                  WHERE project_id = p_project_id AND user_id = p_actor_id
                    AND role = 'owner' AND left_at IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = p_message;
  END IF;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------
-- sp_create_task(p_actor_id, p_project_id, p_title, p_description, p_due_date)     -- FR09, chỉ owner
-- sp_update_task(p_actor_id, p_task_id, p_title, p_description, p_due_date)
-- sp_assign_task(p_actor_id, p_task_id, p_user_id)            -- giao / giao lại
-- sp_unassign_task(p_actor_id, p_task_id, p_user_id)
-- sp_update_task_status(p_actor_id, p_task_id, p_status)
--   Owner HOẶC người đang được giao. done -> completed_at = NOW(); mở lại -> completed_at = NULL

DROP PROCEDURE IF EXISTS sp_create_task$$
CREATE PROCEDURE sp_create_task(
  IN p_actor_id INT UNSIGNED, IN p_project_id INT UNSIGNED,
  IN p_title VARCHAR(200), IN p_description TEXT, IN p_due_date DATE)
BEGIN
  DECLARE v_status VARCHAR(20);
  DECLARE v_id INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_task_lock_project(p_project_id, p_actor_id,
                              'BR9: Chỉ owner được tạo công việc', v_status);
    IF v_status IN ('completed', 'cancelled') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Dự án đã kết thúc, không tạo công việc mới';
    END IF;
    IF TRIM(IFNULL(p_title, '')) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Tên công việc không được để trống';
    END IF;
    INSERT INTO task (project_id, title, description, due_date)
    VALUES (p_project_id, TRIM(p_title), COALESCE(p_description, ''), p_due_date);
    SET v_id = LAST_INSERT_ID();
  COMMIT;

  SELECT v_id AS task_id;
END$$

DROP PROCEDURE IF EXISTS sp_update_task$$
CREATE PROCEDURE sp_update_task(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED,
  IN p_title VARCHAR(200), IN p_description TEXT, IN p_due_date DATE)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_status VARCHAR(20);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Công việc không tồn tại';
    END IF;
    CALL hp_task_lock_project(v_project_id, p_actor_id,
                              'BR9: Chỉ owner được sửa công việc', v_status);
    IF TRIM(IFNULL(p_title, '')) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Tên công việc không được để trống';
    END IF;
    UPDATE task
       SET title = TRIM(p_title), description = COALESCE(p_description, ''), due_date = p_due_date
     WHERE id = p_task_id;
  COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_assign_task$$
CREATE PROCEDURE sp_assign_task(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_status VARCHAR(20);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Công việc không tồn tại';
    END IF;
    CALL hp_task_lock_project(v_project_id, p_actor_id,
                              'BR9: Chỉ owner được giao công việc', v_status);
    IF EXISTS (SELECT 1 FROM task_assignment
                WHERE task_id = p_task_id AND user_id = p_user_id AND unassigned_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Người này đang được giao công việc này';
    END IF;
    -- BR7 do trigger trg_task_assignment_bi/_bu kiểm tra.
    -- Giao lại người đã từng bị bỏ giao: dùng lại dòng cũ (khóa chính task_id, user_id).
    INSERT INTO task_assignment (task_id, user_id, assigned_at, unassigned_at)
    VALUES (p_task_id, p_user_id, NOW(), NULL)
    ON DUPLICATE KEY UPDATE assigned_at = NOW(), unassigned_at = NULL;
  COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_unassign_task$$
CREATE PROCEDURE sp_unassign_task(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_status VARCHAR(20);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Công việc không tồn tại';
    END IF;
    CALL hp_task_lock_project(v_project_id, p_actor_id,
                              'BR9: Chỉ owner được bỏ giao công việc', v_status);
    UPDATE task_assignment SET unassigned_at = NOW()
     WHERE task_id = p_task_id AND user_id = p_user_id AND unassigned_at IS NULL;
    IF ROW_COUNT() = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Người này hiện không được giao công việc';
    END IF;
  COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_update_task_status$$
CREATE PROCEDURE sp_update_task_status(
  IN p_actor_id INT UNSIGNED, IN p_task_id INT UNSIGNED, IN p_status VARCHAR(15))
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_locked INT UNSIGNED;
  DECLARE v_old VARCHAR(15);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_status IS NULL OR p_status NOT IN ('todo', 'in_progress', 'done') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Trạng thái công việc không hợp lệ';
  END IF;

  START TRANSACTION;
    SELECT project_id INTO v_project_id FROM task WHERE id = p_task_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR09: Công việc không tồn tại';
    END IF;
    SELECT id INTO v_locked FROM project WHERE id = v_project_id FOR UPDATE;
    SELECT status INTO v_old FROM task WHERE id = p_task_id FOR UPDATE;

    IF NOT EXISTS (SELECT 1 FROM project_member
                    WHERE project_id = v_project_id AND user_id = p_actor_id
                      AND role = 'owner' AND left_at IS NULL)
       AND NOT EXISTS (SELECT 1 FROM task_assignment
                        WHERE task_id = p_task_id AND user_id = p_actor_id
                          AND unassigned_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner hoặc người được giao mới đổi được trạng thái';
    END IF;
    -- Cùng trạng thái thì không đổi gì (giữ nguyên completed_at, không tính là hoạt động mới).
    -- status và completed_at đổi trong CÙNG một UPDATE (ck_task_done)
    IF v_old <> p_status THEN
      UPDATE task
         SET status = p_status,
             completed_at = IF(p_status = 'done', NOW(), NULL)
       WHERE id = p_task_id;
    END IF;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER
-- ---------------------------------------------------------------------
-- trg_task_assignment_bi / _bu  BEFORE INSERT/UPDATE ON task_assignment
--   BR7: user phải là thành viên đang hoạt động (left_at IS NULL) của project chứa task
-- trg_task_ai  AFTER INSERT ON task                       -> project.last_activity_at (FR11)
-- trg_task_au  AFTER UPDATE ON task (khi status thay đổi) -> project.last_activity_at = NOW()
--   (Sửa tiêu đề/mô tả KHÔNG tính là hoạt động — quy ước FR11)
-- trg_task_bu  BEFORE UPDATE ON task -> SET NEW.updated_at = NOW(); chặn chuyển task sang dự án khác

DROP TRIGGER IF EXISTS trg_task_bu$$
CREATE TRIGGER trg_task_bu BEFORE UPDATE ON task
FOR EACH ROW
BEGIN
  IF NEW.project_id <> OLD.project_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR7: Không chuyển công việc sang dự án khác';
  END IF;
  SET NEW.updated_at = GREATEST(NOW(), NEW.created_at);
END$$

-- Lấy created_at của task (mặc định = NOW()) thay vì NOW(), và không lùi mốc đã có:
-- dữ liệu mẫu nạp task cũ vẫn giữ được dự án "đình trệ" để demo FR11.
DROP TRIGGER IF EXISTS trg_task_ai$$
CREATE TRIGGER trg_task_ai AFTER INSERT ON task
FOR EACH ROW
BEGIN
  UPDATE project
     SET last_activity_at = GREATEST(last_activity_at, NEW.created_at)
   WHERE id = NEW.project_id;
END$$

DROP TRIGGER IF EXISTS trg_task_au$$
CREATE TRIGGER trg_task_au AFTER UPDATE ON task
FOR EACH ROW
BEGIN
  IF OLD.status <> NEW.status THEN
    UPDATE project
       SET last_activity_at = GREATEST(last_activity_at, NEW.updated_at)
     WHERE id = NEW.project_id;
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_task_assignment_bi$$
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

DROP TRIGGER IF EXISTS trg_task_assignment_bu$$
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

-- ---------------------------------------------------------------------
-- TRUY VẤN (chỉ đọc)
-- ---------------------------------------------------------------------
-- sp_stale_projects(p_days)                -- dự án active, last_activity_at < NOW() - INTERVAL p_days DAY
-- sp_project_status_history(p_project_id)  -- lịch sử kèm tên người thay đổi
DROP PROCEDURE IF EXISTS sp_stale_projects$$
CREATE PROCEDURE sp_stale_projects(IN p_days INT)
BEGIN
  IF p_days IS NULL OR p_days < 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR11: Số ngày phải là số nguyên dương';
  END IF;
  SELECT p.id AS project_id, p.title, p.last_activity_at,
         DATEDIFF(NOW(), p.last_activity_at) AS days_inactive
    FROM project p
   WHERE p.status = 'active'
     AND p.last_activity_at < NOW() - INTERVAL p_days DAY
   ORDER BY p.last_activity_at;
END$$

DROP PROCEDURE IF EXISTS sp_project_status_history$$
CREATE PROCEDURE sp_project_status_history(IN p_project_id INT UNSIGNED)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM project WHERE id = p_project_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Dự án không tồn tại';
  END IF;
  SELECT h.id, h.old_status, h.new_status, h.changed_at,
         u.full_name AS changed_by_name, h.note
    FROM project_status_history h
    JOIN users u ON u.id = h.changed_by
   WHERE h.project_id = p_project_id
   ORDER BY h.changed_at, h.id;
END$$

-- FR09: danh sách công việc của dự án kèm người đang được giao, đánh dấu quá hạn. Chỉ đọc.
DROP PROCEDURE IF EXISTS sp_project_tasks$$
CREATE PROCEDURE sp_project_tasks(IN p_project_id INT UNSIGNED)
BEGIN
  SELECT t.id AS task_id, t.title, t.status, t.due_date, t.completed_at,
         (SELECT GROUP_CONCAT(u.full_name ORDER BY u.full_name SEPARATOR ', ')
            FROM task_assignment ta JOIN users u ON u.id = ta.user_id
           WHERE ta.task_id = t.id AND ta.unassigned_at IS NULL) AS nguoi_dang_lam,
         IF(t.status <> 'done' AND t.due_date < CURDATE(), 'Quá hạn', NULL) AS ghi_chu
    FROM task t
   WHERE t.project_id = p_project_id
   ORDER BY FIELD(t.status, 'in_progress', 'todo', 'done'), t.due_date, t.id;
END$$

DELIMITER ;
