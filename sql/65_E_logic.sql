-- =====================================================================
-- GÓI E — Logic: thành viên, đảm nhiệm vị trí, rời dự án, bàn giao owner
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================

-- ---------------------------------------------------------------------
-- VIEW
-- ---------------------------------------------------------------------
-- v_project_members(project_id, user_id, full_name, role, joined_at, left_at, trang_thai, cac_vi_tri)
--   trang_thai: 'Đang hoạt động' / 'Đã rời'; cac_vi_tri = GROUP_CONCAT tên vị trí đang đảm nhiệm
CREATE OR REPLACE VIEW v_project_members AS
SELECT m.project_id, m.user_id, u.full_name, m.role, m.joined_at, m.left_at,
       IF(m.left_at IS NULL, 'Đang hoạt động', 'Đã rời') AS trang_thai,
       (SELECT GROUP_CONCAT(p.title ORDER BY p.title, p.id SEPARATOR ', ')
          FROM positions p
          JOIN position_assignment a ON a.position_id = p.id
         WHERE p.project_id = m.project_id AND a.user_id = m.user_id
           AND a.ended_at IS NULL) AS cac_vi_tri
  FROM project_member m
  JOIN users u ON u.id = m.user_id;

-- v_project_staffing: nhân sự từng dự án (FR10).
--   so_thanh_vien: thành viên đang hoạt động; một người kiêm nhiều vị trí chỉ tính MỘT lần.
--   tong_cho / da_dam_nhiem / con_trong: cộng dồn theo các vị trí (dùng v_position_slots của gói C).
CREATE OR REPLACE VIEW v_project_staffing AS
SELECT p.id AS project_id, p.title,
       (SELECT COUNT(*) FROM project_member pm
         WHERE pm.project_id = p.id AND pm.left_at IS NULL)              AS so_thanh_vien,
       (SELECT COUNT(DISTINCT pa.user_id)
          FROM position_assignment pa
          JOIN positions po      ON po.id = pa.position_id
          JOIN project_member pm ON pm.project_id = po.project_id AND pm.user_id = pa.user_id
         WHERE po.project_id = p.id AND pa.ended_at IS NULL AND pm.left_at IS NULL) AS so_nguoi_dam_nhiem,
       (SELECT IFNULL(SUM(vs.slots), 0)           FROM v_position_slots vs WHERE vs.project_id = p.id) AS tong_cho,
       (SELECT IFNULL(SUM(vs.filled), 0)          FROM v_position_slots vs WHERE vs.project_id = p.id) AS da_dam_nhiem,
       (SELECT IFNULL(SUM(vs.remaining_slots), 0) FROM v_position_slots vs WHERE vs.project_id = p.id) AS con_trong
  FROM project p;

DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction) — gói B và C gọi
-- ---------------------------------------------------------------------
-- hp_add_or_restore_member(p_project_id, p_user_id, p_role)
--   Chưa có dòng -> INSERT; đã rời (left_at NOT NULL) -> joined_at = NOW(), left_at = NULL, role = p_role;
--   đang hoạt động -> giữ nguyên (không hạ owner xuống member)
-- hp_assign_position(p_user_id, p_position_id)
--   INSERT ... ON DUPLICATE KEY UPDATE started_at = NOW(), ended_at = NULL

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------
-- sp_end_position_assignment(p_actor_id, p_user_id, p_position_id)   -- FR08: không buộc rời dự án
-- sp_leave_project(p_actor_id, p_project_id)                         -- FR08
--   1. Owner đang hoạt động -> SIGNAL 'FR08: Owner phải bàn giao trước khi rời dự án'
--   2. Kết thúc mọi position_assignment của user trong dự án (ended_at = NOW())
--   3. CALL hp_end_task_assignments(p_project_id, p_actor_id)          -- của gói D
--   4. UPDATE project_member SET left_at = NOW()
-- sp_request_handover(p_actor_id, p_project_id, p_to_user_id, p_note) -- FR12, chỉ owner
-- sp_cancel_handover(p_actor_id, p_handover_id)                       -- chỉ người giao, đơn pending
-- sp_respond_handover(p_actor_id, p_handover_id, p_accept)            -- FR12, chỉ người nhận
--   Khóa: project -> project_handover -> project_member
--   Nếu chấp nhận:
--     1. Kiểm tra lại from_user_id vẫn là owner hiện tại
--     2. CALL hp_add_or_restore_member(project_id, to_user_id, 'member')
--     3. UPDATE owner cũ -> role = 'member'   (PHẢI làm TRƯỚC bước 4, nếu không uq_project_one_active_owner báo lỗi)
--     4. UPDATE người nhận -> role = 'owner'
--     5. UPDATE project_handover SET status='accepted', decided_at=NOW()

-- ---------------------------------------------------------------------
-- TRIGGER
-- ---------------------------------------------------------------------
-- trg_position_assignment_bi / _bu  BEFORE INSERT/UPDATE ON position_assignment
--   BR7: user phải là thành viên đang hoạt động của project chứa vị trí
--   BR6: khi thêm / khôi phục đảm nhiệm, filled hiện tại phải < slots

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction)
-- ---------------------------------------------------------------------

-- Hai procedure phụ dưới đây nằm trong hợp đồng (CONVENTIONS mục 6): B và C gọi tới.
-- Viết sẵn để ghép chạy được; gói E có thể sửa thân procedure nhưng giữ nguyên tên và tham số.
DROP PROCEDURE IF EXISTS hp_add_or_restore_member$$
CREATE PROCEDURE hp_add_or_restore_member(
    IN p_project_id INT UNSIGNED,
    IN p_user_id    INT UNSIGNED,
    IN p_role       VARCHAR(10))
BEGIN
  DECLARE v_found INT DEFAULT 0;
  DECLARE v_left DATETIME;

  SELECT COUNT(*), MAX(left_at) INTO v_found, v_left
    FROM project_member
   WHERE project_id = p_project_id AND user_id = p_user_id
   FOR UPDATE;

  IF v_found = 0 THEN
    INSERT INTO project_member (project_id, user_id, role) VALUES (p_project_id, p_user_id, p_role);
  ELSEIF v_left IS NOT NULL THEN
    -- Mỗi cặp chỉ một dòng (mục 6.1 báo cáo): tái tham gia thì cập nhật mốc trên dòng cũ
    UPDATE project_member
       SET joined_at = NOW(), left_at = NULL, role = p_role
     WHERE project_id = p_project_id AND user_id = p_user_id;
  END IF;
END$$

DROP PROCEDURE IF EXISTS hp_assign_position$$
CREATE PROCEDURE hp_assign_position(IN p_user_id INT UNSIGNED, IN p_position_id INT UNSIGNED)
BEGIN
  INSERT INTO position_assignment (user_id, position_id) VALUES (p_user_id, p_position_id)
  ON DUPLICATE KEY UPDATE
     started_at = IF(ended_at IS NULL, started_at, NOW()),   -- tính TRƯỚC khi ended_at bị xóa
     ended_at   = NULL;
END$$

-- ---------------------------------------------------------------------
-- hp_lock_pending_handover — khóa dự án trước, rồi đọc lại đơn đang chờ
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS hp_lock_pending_handover$$
CREATE PROCEDURE hp_lock_pending_handover(
  IN  p_handover_id INT UNSIGNED,
  OUT p_project_id  INT UNSIGNED,
  OUT p_from_id     INT UNSIGNED,
  OUT p_to_id       INT UNSIGNED
)
BEGIN
  DECLARE v_status VARCHAR(10);
  SELECT id INTO p_project_id FROM project
   WHERE id = (SELECT project_id FROM project_handover WHERE id = p_handover_id)
   FOR UPDATE;
  SELECT from_user_id, to_user_id, status INTO p_from_id, p_to_id, v_status
    FROM project_handover
   WHERE id = p_handover_id AND project_id = p_project_id FOR UPDATE;
  IF v_status IS NULL OR v_status <> 'pending' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Yêu cầu bàn giao không tồn tại hoặc đã xử lý';
  END IF;
END$$

-- ---------------------------------------------------------------------
-- BR6, BR7 — khóa vị trí để hai lượt phân công không cùng lấy chỗ cuối
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS hp_check_position_assignment$$
CREATE PROCEDURE hp_check_position_assignment(
  IN p_user_id       INT UNSIGNED,
  IN p_position_id   INT UNSIGNED,
  IN p_excluded_user INT UNSIGNED
)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_slots      INT;
  DECLARE v_filled     INT;

  SELECT project_id, slots INTO v_project_id, v_slots
    FROM positions WHERE id = p_position_id FOR UPDATE;
  IF NOT EXISTS (SELECT 1 FROM project_member
                  WHERE project_id = v_project_id AND user_id = p_user_id
                    AND left_at IS NULL LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR7: Người đảm nhiệm phải là thành viên đang hoạt động';
  END IF;

  -- Gói C tính số người đang đảm nhiệm và còn là thành viên của dự án.
  SET v_filled = fn_position_filled(p_position_id);
  -- Khi upsert hoặc thay người tại cùng vị trí, trừ lượt cũ nếu hàm đã tính lượt đó.
  IF p_excluded_user IS NOT NULL AND EXISTS (
    SELECT 1 FROM position_assignment a
    JOIN project_member m ON m.project_id = v_project_id AND m.user_id = a.user_id
     WHERE a.position_id = p_position_id AND a.user_id = p_excluded_user
       AND a.ended_at IS NULL AND m.left_at IS NULL LOCK IN SHARE MODE
  ) THEN
    SET v_filled = v_filled - 1;
  END IF;
  IF v_filled >= v_slots THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR6: Vị trí đã đủ người đảm nhiệm';
  END IF;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH — kết thúc đảm nhiệm và rời dự án (FR08)
-- ---------------------------------------------------------------------
-- Thành viên tự kết thúc vị trí hoặc owner kết thúc cho thành viên.
DROP PROCEDURE IF EXISTS sp_end_position_assignment$$
CREATE PROCEDURE sp_end_position_assignment(
  IN p_actor_id    INT UNSIGNED,
  IN p_user_id     INT UNSIGNED,
  IN p_position_id INT UNSIGNED
)
BEGIN
  DECLARE v_project_id INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT pr.id INTO v_project_id
      FROM project pr
     WHERE pr.id = (SELECT project_id FROM positions WHERE id = p_position_id)
     FOR UPDATE;

    IF v_project_id IS NULL OR p_actor_id IS NULL OR p_user_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Vị trí hoặc người dùng không hợp lệ';
    END IF;
    IF p_actor_id <> p_user_id AND NOT EXISTS (
      SELECT 1 FROM project_member
       WHERE project_id = v_project_id AND user_id = p_actor_id
         AND role = 'owner' AND left_at IS NULL LOCK IN SHARE MODE
    ) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Chỉ người đảm nhiệm hoặc owner được kết thúc vị trí';
    END IF;

    UPDATE position_assignment a JOIN positions p ON p.id = a.position_id
       SET a.ended_at = NOW()
     WHERE a.user_id = p_user_id AND a.position_id = p_position_id
       AND p.project_id = v_project_id AND a.ended_at IS NULL;
    IF ROW_COUNT() = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Không có lượt đảm nhiệm đang hoạt động';
    END IF;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- sp_leave_project — kết thúc các nhiệm vụ và vị trí trước khi đánh dấu đã rời
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_leave_project$$
CREATE PROCEDURE sp_leave_project(
  IN p_actor_id    INT UNSIGNED,
  IN p_project_id  INT UNSIGNED
)
BEGIN
  DECLARE v_id   INT UNSIGNED;
  DECLARE v_role VARCHAR(10);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT id INTO v_id FROM project WHERE id = p_project_id FOR UPDATE;
    SELECT role INTO v_role FROM project_member
     WHERE project_id = v_id AND user_id = p_actor_id AND left_at IS NULL FOR UPDATE;
    IF v_role IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Bạn không phải thành viên đang hoạt động';
    END IF;
    IF v_role = 'owner' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Owner phải bàn giao trước khi rời dự án';
    END IF;

    UPDATE position_assignment a JOIN positions p ON p.id = a.position_id
       SET a.ended_at = NOW()
     WHERE p.project_id = p_project_id AND a.user_id = p_actor_id AND a.ended_at IS NULL;
    CALL hp_end_task_assignments(p_project_id, p_actor_id);
    UPDATE project_member SET left_at = NOW()
     WHERE project_id = p_project_id AND user_id = p_actor_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH — yêu cầu, hủy và phản hồi bàn giao owner (FR12)
-- ---------------------------------------------------------------------
-- Owner gửi yêu cầu bàn giao.
DROP PROCEDURE IF EXISTS sp_request_handover$$
CREATE PROCEDURE sp_request_handover(
  IN p_actor_id    INT UNSIGNED,
  IN p_project_id  INT UNSIGNED,
  IN p_to_user_id  INT UNSIGNED,
  IN p_note        TEXT
)
BEGIN
  DECLARE v_status VARCHAR(20);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_project_for_owner(p_project_id, p_actor_id, v_status);
    IF p_actor_id = p_to_user_id THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR10: Không thể bàn giao cho chính mình';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_to_user_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Người nhận không tồn tại';
    END IF;
    IF EXISTS (SELECT 1 FROM project_handover
                WHERE project_id = p_project_id AND status = 'pending' FOR UPDATE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Dự án đã có yêu cầu bàn giao đang chờ';
    END IF;

    INSERT INTO project_handover (project_id, from_user_id, to_user_id, note)
    VALUES (p_project_id, p_actor_id, p_to_user_id, p_note);
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- sp_cancel_handover — người giao hủy đơn đang chờ
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_cancel_handover$$
CREATE PROCEDURE sp_cancel_handover(
  IN p_actor_id    INT UNSIGNED,
  IN p_handover_id INT UNSIGNED
)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_from_id    INT UNSIGNED;
  DECLARE v_to_id      INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_pending_handover(p_handover_id, v_project_id, v_from_id, v_to_id);
    IF NOT (p_actor_id <=> v_from_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Chỉ người giao được hủy đơn';
    END IF;
    UPDATE project_handover SET status = 'cancelled'
     WHERE id = p_handover_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- sp_respond_handover — người nhận chấp nhận hoặc từ chối bàn giao
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_respond_handover$$
CREATE PROCEDURE sp_respond_handover(
  IN p_actor_id    INT UNSIGNED,
  IN p_handover_id INT UNSIGNED,
  IN p_accept      BOOLEAN
)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_from_id    INT UNSIGNED;
  DECLARE v_to_id      INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_pending_handover(p_handover_id, v_project_id, v_from_id, v_to_id);
    IF NOT (p_actor_id <=> v_to_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Chỉ người nhận được phản hồi';
    END IF;
    IF p_accept IS NULL OR p_accept NOT IN (0, 1) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Phản hồi phải là 0 hoặc 1';
    END IF;

    IF p_accept = 1 THEN
      IF NOT EXISTS (SELECT 1 FROM project_member
                      WHERE project_id = v_project_id AND user_id = v_from_id
                        AND role = 'owner' AND left_at IS NULL FOR UPDATE) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR12: Người giao không còn là owner';
      END IF;
      CALL hp_add_or_restore_member(v_project_id, v_to_id, 'member');
      -- Hạ vai trò owner cũ trước để thỏa uq_project_one_active_owner.
      UPDATE project_member SET role = 'member'
       WHERE project_id = v_project_id AND user_id = v_from_id;
      UPDATE project_member SET role = 'owner'
       WHERE project_id = v_project_id AND user_id = v_to_id;
    END IF;

    UPDATE project_handover
       SET status = IF(p_accept = 1, 'accepted', 'rejected'), decided_at = NOW()
     WHERE id = p_handover_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER — kiểm tra khi thêm, khôi phục hoặc chuyển lượt đảm nhiệm
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_position_assignment_bi$$
CREATE TRIGGER trg_position_assignment_bi
BEFORE INSERT ON position_assignment
FOR EACH ROW
BEGIN
  IF NEW.ended_at IS NULL THEN
    -- Upsert một người đã đảm nhiệm không tiêu tốn thêm chỗ.
    CALL hp_check_position_assignment(NEW.user_id, NEW.position_id, NEW.user_id);
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_position_assignment_bu$$
CREATE TRIGGER trg_position_assignment_bu
BEFORE UPDATE ON position_assignment
FOR EACH ROW
BEGIN
  IF NEW.ended_at IS NULL AND
     (OLD.ended_at IS NOT NULL OR OLD.position_id <> NEW.position_id OR OLD.user_id <> NEW.user_id) THEN
    CALL hp_check_position_assignment(NEW.user_id, NEW.position_id,
                                     IF(OLD.position_id = NEW.position_id, OLD.user_id, NULL));
  END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER — lưới an toàn trên project_member (kể cả khi ai đó UPDATE / DELETE trực tiếp)
--   FR08/BR2: owner không được tự đặt left_at (phải bàn giao trước) -> luôn còn ít nhất 1 owner
--   FR08: rời dự án phải kết thúc đảm nhiệm và phân công trước (sp_leave_project đã làm đúng thứ tự)
--   BR6: khôi phục thành viên mà vẫn còn lượt đảm nhiệm cũ chưa kết thúc thì chặn
--   BR12: không xóa cứng lịch sử tham gia
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_project_member_bu$$
CREATE TRIGGER trg_project_member_bu BEFORE UPDATE ON project_member
FOR EACH ROW
BEGIN
  IF NEW.project_id <> OLD.project_id OR NEW.user_id <> OLD.user_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR1: Không đổi dự án / người của một tư cách thành viên';
  END IF;

  IF OLD.left_at IS NULL AND NEW.left_at IS NOT NULL THEN
    IF NEW.role = 'owner' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Owner phải bàn giao trước khi rời dự án';
    END IF;
    IF EXISTS (SELECT 1 FROM position_assignment pa JOIN positions po ON po.id = pa.position_id
                WHERE po.project_id = NEW.project_id AND pa.user_id = NEW.user_id AND pa.ended_at IS NULL)
       OR EXISTS (SELECT 1 FROM task_assignment ta JOIN task t ON t.id = ta.task_id
                   WHERE t.project_id = NEW.project_id AND ta.user_id = NEW.user_id AND ta.unassigned_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR08: Phải kết thúc đảm nhiệm và phân công trước khi rời dự án';
    END IF;
  END IF;

  IF OLD.left_at IS NOT NULL AND NEW.left_at IS NULL
     AND EXISTS (SELECT 1 FROM position_assignment pa JOIN positions po ON po.id = pa.position_id
                  WHERE po.project_id = NEW.project_id AND pa.user_id = NEW.user_id AND pa.ended_at IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR6: Còn đảm nhiệm cũ chưa kết thúc, không khôi phục được';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_project_member_bd$$
CREATE TRIGGER trg_project_member_bd BEFORE DELETE ON project_member
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR12: Không xóa thành viên, hãy dùng sp_leave_project';
END$$

-- FR12: lịch sử yêu cầu bàn giao owner của dự án. Chỉ đọc.
DROP PROCEDURE IF EXISTS sp_project_handovers$$
CREATE PROCEDURE sp_project_handovers(IN p_project_id INT UNSIGNED)
BEGIN
  SELECT h.id AS handover_id, h.requested_at, h.status, h.decided_at,
         uf.full_name AS nguoi_giao, ut.full_name AS nguoi_nhan, h.note
    FROM project_handover h
    JOIN users uf ON uf.id = h.from_user_id
    JOIN users ut ON ut.id = h.to_user_id
   WHERE h.project_id = p_project_id
   ORDER BY h.requested_at, h.id;
END$$

DELIMITER ;
