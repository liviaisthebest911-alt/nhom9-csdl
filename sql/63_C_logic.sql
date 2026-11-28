-- =====================================================================
-- GÓI C — Logic: vị trí tuyển, chỗ trống, ứng tuyển, duyệt đơn, tìm vị trí
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================
DELIMITER $$

-- ---------------------------------------------------------------------
-- HÀM DÙNG CHUNG: số người đang đảm nhiệm hợp lệ (mục 2.5 báo cáo)
-- ---------------------------------------------------------------------
-- fn_position_filled(p_position_id)
--   = số dòng position_assignment có ended_at IS NULL
--     VÀ tư cách thành viên tương ứng có left_at IS NULL.
--   ĐÂY LÀ NƠI DUY NHẤT viết công thức này. View v_position_slots, sp_apply,
--   sp_accept_application, sp_update_position_slots, trg_positions_bu và
--   trg_position_assignment_bi/_bu đều gọi hàm này.
--
--   Đọc có khóa (LOCK IN SHARE MODE): ở mức REPEATABLE READ, SELECT thường đọc ảnh chụp
--   (snapshot) có thể đã cũ; nếu phiên khác vừa COMMIT một lượt duyệt, ta vẫn đếm thiếu và
--   duyệt vượt chỗ. Đọc có khóa luôn đọc bản đã COMMIT mới nhất (BR6, BR13).
DROP FUNCTION IF EXISTS fn_position_filled$$
CREATE FUNCTION fn_position_filled(p_position_id INT UNSIGNED)
RETURNS INT
NOT DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_filled INT DEFAULT 0;
  SELECT COUNT(*) INTO v_filled
    FROM position_assignment pa
    JOIN positions po      ON po.id = pa.position_id
    JOIN project_member pm ON pm.project_id = po.project_id AND pm.user_id = pa.user_id
   WHERE pa.position_id = p_position_id
     AND pa.ended_at IS NULL
     AND pm.left_at IS NULL
   LOCK IN SHARE MODE;
  RETURN v_filled;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- VIEW (dùng chung — gói A dùng để lọc gợi ý)
-- ---------------------------------------------------------------------
-- v_position_slots(position_id, project_id, title, status, slots, filled, remaining_slots, tinh_trang)
--   tinh_trang phân biệt "đang mở tuyển" và "chưa đủ người" (FR10)
CREATE OR REPLACE VIEW v_position_slots AS
SELECT s.position_id, s.project_id, s.title, s.status, s.slots, s.filled,
       GREATEST(CAST(s.slots AS SIGNED) - s.filled, 0) AS remaining_slots,
       CASE
         WHEN s.filled >= s.slots   THEN 'Đủ người'
         WHEN s.status = 'open'     THEN 'Đang mở tuyển'
         ELSE                            'Chưa đủ người (đã đóng tuyển)'
       END AS tinh_trang
  FROM (SELECT po.id AS position_id, po.project_id, po.title, po.status, po.slots,
               fn_position_filled(po.id) AS filled
          FROM positions po) s;

DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction)
-- ---------------------------------------------------------------------

-- Gói B gọi khi dự án completed/cancelled
DROP PROCEDURE IF EXISTS hp_close_open_positions$$
CREATE PROCEDURE hp_close_open_positions(IN p_project_id INT UNSIGNED)
BEGIN
  UPDATE positions
     SET status = 'closed', closed_at = NOW()
   WHERE project_id = p_project_id AND status = 'open';
END$$

-- Khóa vị trí theo đúng thứ tự project -> positions và kiểm tra quyền owner.
-- Dùng trong gói C cho mọi thao tác của owner trên một vị trí.
DROP PROCEDURE IF EXISTS hp_lock_position_for_owner$$
CREATE PROCEDURE hp_lock_position_for_owner(
    IN  p_position_id     INT UNSIGNED,
    IN  p_actor_id        INT UNSIGNED,
    OUT p_project_id      INT UNSIGNED,
    OUT p_project_status  VARCHAR(20),
    OUT p_position_status VARCHAR(10))
BEGIN
  SET p_project_id = NULL, p_position_status = NULL;
  -- project_id của một vị trí không bao giờ đổi (trg_positions_bu chặn), nên đọc thường là đủ
  SELECT project_id INTO p_project_id FROM positions WHERE id = p_position_id;
  IF p_project_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Vị trí không tồn tại';
  END IF;

  CALL hp_lock_project_for_owner(p_project_id, p_actor_id, p_project_status);   -- gói B
  SELECT status INTO p_position_status FROM positions WHERE id = p_position_id FOR UPDATE;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH — quản lý vị trí (FR04, chỉ owner)
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_create_position$$
CREATE PROCEDURE sp_create_position(
    IN p_actor_id    INT UNSIGNED,
    IN p_project_id  INT UNSIGNED,
    IN p_title       VARCHAR(150),
    IN p_description TEXT,
    IN p_slots       INT)
BEGIN
  DECLARE v_status VARCHAR(20);
  DECLARE v_id INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_project_for_owner(p_project_id, p_actor_id, v_status);
    IF v_status IN ('completed','cancelled') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Dự án đã kết thúc, không mở vị trí mới';
    END IF;
    IF TRIM(IFNULL(p_title, '')) = '' OR TRIM(IFNULL(p_description, '')) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Vị trí phải có tên và mô tả';
    END IF;
    IF p_slots IS NULL OR p_slots <= 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR5: Số người cần phải là số nguyên dương';
    END IF;

    INSERT INTO positions (project_id, title, description, slots)
    VALUES (p_project_id, TRIM(p_title), p_description, p_slots);
    SET v_id = LAST_INSERT_ID();
  COMMIT;

  SELECT v_id AS position_id;
END$$

-- FR04: sửa tên, mô tả vị trí
DROP PROCEDURE IF EXISTS sp_update_position$$
CREATE PROCEDURE sp_update_position(
    IN p_actor_id    INT UNSIGNED,
    IN p_position_id INT UNSIGNED,
    IN p_title       VARCHAR(150),
    IN p_description TEXT)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_position_for_owner(p_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    IF TRIM(IFNULL(p_title, '')) = '' OR TRIM(IFNULL(p_description, '')) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Vị trí phải có tên và mô tả';
    END IF;
    UPDATE positions SET title = TRIM(p_title), description = p_description WHERE id = p_position_id;
  COMMIT;
END$$

-- FR04: thêm hoặc đổi mức tối thiểu của một kỹ năng yêu cầu
DROP PROCEDURE IF EXISTS sp_set_position_requirement$$
CREATE PROCEDURE sp_set_position_requirement(
    IN p_actor_id    INT UNSIGNED,
    IN p_position_id INT UNSIGNED,
    IN p_skill_id    INT UNSIGNED,
    IN p_min_level   TINYINT)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_position_for_owner(p_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    IF p_min_level IS NULL OR p_min_level NOT BETWEEN 1 AND 5 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR8: Mức tối thiểu phải từ 1 đến 5';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM skill WHERE id = p_skill_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Kỹ năng không tồn tại';
    END IF;
    -- Kỹ năng KHÔNG bắt buộc cùng lĩnh vực với dự án (FR04)
    INSERT INTO position_skill_requirement (position_id, skill_id, min_level)
    VALUES (p_position_id, p_skill_id, p_min_level)
    ON DUPLICATE KEY UPDATE min_level = VALUES(min_level);
  COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_remove_position_requirement$$
CREATE PROCEDURE sp_remove_position_requirement(
    IN p_actor_id    INT UNSIGNED,
    IN p_position_id INT UNSIGNED,
    IN p_skill_id    INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_position_for_owner(p_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    DELETE FROM position_skill_requirement WHERE position_id = p_position_id AND skill_id = p_skill_id;
    IF ROW_COUNT() = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Vị trí không yêu cầu kỹ năng này';
    END IF;
  COMMIT;
END$$

-- FR04: mở lại vị trí (closed_at = NULL)
DROP PROCEDURE IF EXISTS sp_open_position$$
CREATE PROCEDURE sp_open_position(IN p_actor_id INT UNSIGNED, IN p_position_id INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_position_for_owner(p_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    IF v_status = 'open' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Vị trí đang mở sẵn';
    END IF;
    IF v_pstatus IN ('completed','cancelled') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Dự án đã kết thúc, không mở lại vị trí';
    END IF;
    UPDATE positions SET status = 'open', closed_at = NULL WHERE id = p_position_id;
  COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_close_position$$
CREATE PROCEDURE sp_close_position(IN p_actor_id INT UNSIGNED, IN p_position_id INT UNSIGNED)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_position_for_owner(p_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    IF v_status = 'closed' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Vị trí đã đóng sẵn';
    END IF;
    UPDATE positions SET status = 'closed', closed_at = NOW() WHERE id = p_position_id;
  COMMIT;
END$$

-- FR04: đổi số người cần, không nhỏ hơn số người đang đảm nhiệm
DROP PROCEDURE IF EXISTS sp_update_position_slots$$
CREATE PROCEDURE sp_update_position_slots(
    IN p_actor_id    INT UNSIGNED,
    IN p_position_id INT UNSIGNED,
    IN p_slots       INT)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    CALL hp_lock_position_for_owner(p_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    IF p_slots IS NULL OR p_slots <= 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR5: Số người cần phải là số nguyên dương';
    END IF;
    IF p_slots < fn_position_filled(p_position_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR04: Không giảm số người cần xuống dưới số người đang đảm nhiệm';
    END IF;
    UPDATE positions SET slots = p_slots WHERE id = p_position_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH — ứng tuyển (FR06)
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_apply$$
CREATE PROCEDURE sp_apply(
    IN p_actor_id    INT UNSIGNED,
    IN p_position_id INT UNSIGNED,
    IN p_message     TEXT)
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE v_slots INT;
  DECLARE v_id INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_actor_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Người dùng không tồn tại';
    END IF;
    SELECT project_id INTO v_project_id FROM positions WHERE id = p_position_id;
    IF v_project_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Vị trí không tồn tại';
    END IF;

    -- Khóa chia sẻ theo thứ tự project -> positions: nhiều người nộp đơn cùng lúc vẫn chạy song song,
    -- nhưng owner không đóng vị trí / đổi trạng thái dự án được giữa chừng.
    SELECT status INTO v_pstatus FROM project WHERE id = v_project_id LOCK IN SHARE MODE;
    SELECT status, slots INTO v_status, v_slots FROM positions WHERE id = p_position_id LOCK IN SHARE MODE;

    IF v_pstatus NOT IN ('planning','active') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Dự án không nhận đơn (chỉ planning hoặc active)';
    END IF;
    IF v_status <> 'open' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Vị trí đã đóng';
    END IF;
    IF fn_position_filled(p_position_id) >= v_slots THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR6: Vị trí đã hết chỗ';
    END IF;
    IF EXISTS (SELECT 1 FROM position_assignment pa
                 JOIN project_member pm ON pm.project_id = v_project_id AND pm.user_id = pa.user_id
                WHERE pa.position_id = p_position_id AND pa.user_id = p_actor_id
                  AND pa.ended_at IS NULL AND pm.left_at IS NULL) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Bạn đang đảm nhiệm vị trí này';
    END IF;
    IF EXISTS (SELECT 1 FROM application
                WHERE position_id = p_position_id AND applicant_id = p_actor_id AND status = 'pending') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Bạn đã có đơn đang chờ cho vị trí này';
    END IF;

    -- uq_application_one_pending vẫn là lưới an toàn cuối cùng nếu 2 lượt nộp chen nhau
    INSERT INTO application (position_id, applicant_id, message)
    VALUES (p_position_id, p_actor_id, p_message);
    SET v_id = LAST_INSERT_ID();
  COMMIT;

  SELECT v_id AS application_id;
END$$

-- Chỉ người nộp, chỉ đơn pending
DROP PROCEDURE IF EXISTS sp_withdraw_application$$
CREATE PROCEDURE sp_withdraw_application(IN p_actor_id INT UNSIGNED, IN p_application_id INT UNSIGNED)
BEGIN
  DECLARE v_applicant INT UNSIGNED;
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT applicant_id, status INTO v_applicant, v_status
      FROM application WHERE id = p_application_id FOR UPDATE;
    IF v_applicant IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Đơn không tồn tại';
    END IF;
    IF v_applicant <> p_actor_id THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR06: Chỉ người nộp được rút đơn';
    END IF;
    IF v_status <> 'pending' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR11: Chỉ rút được đơn đang chờ';
    END IF;
    UPDATE application SET status = 'withdrawn' WHERE id = p_application_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH — xét duyệt (FR07, chỉ owner)
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_reject_application$$
CREATE PROCEDURE sp_reject_application(IN p_actor_id INT UNSIGNED, IN p_application_id INT UNSIGNED)
BEGIN
  DECLARE v_position_id INT UNSIGNED;
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE v_app_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT position_id INTO v_position_id FROM application WHERE id = p_application_id;
    IF v_position_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR07: Đơn không tồn tại';
    END IF;
    -- project -> positions -> application
    CALL hp_lock_position_for_owner(v_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    SELECT status INTO v_app_status FROM application WHERE id = p_application_id FOR UPDATE;
    IF v_app_status <> 'pending' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR11: Đơn đã kết thúc, không xử lý lại';
    END IF;
    UPDATE application
       SET status = 'rejected', processed_by = p_actor_id, decided_at = NOW()
     WHERE id = p_application_id;
  COMMIT;
END$$

-- QUAN TRỌNG NHẤT: chấp nhận đơn, thêm/khôi phục thành viên, ghi đảm nhiệm — MỘT giao dịch.
-- Hai owner (hoặc hai cửa sổ) duyệt cùng lúc cho chỗ cuối: lượt sau phải chờ khóa dòng positions,
-- khi được chạy thì fn_position_filled đọc bản mới nhất -> 'BR6: Vị trí đã hết chỗ' (BR13).
DROP PROCEDURE IF EXISTS sp_accept_application$$
CREATE PROCEDURE sp_accept_application(IN p_actor_id INT UNSIGNED, IN p_application_id INT UNSIGNED)
BEGIN
  DECLARE v_position_id INT UNSIGNED;
  DECLARE v_project_id INT UNSIGNED;
  DECLARE v_applicant INT UNSIGNED;
  DECLARE v_pstatus VARCHAR(20);
  DECLARE v_status VARCHAR(10);
  DECLARE v_app_status VARCHAR(10);
  DECLARE v_slots INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT position_id INTO v_position_id FROM application WHERE id = p_application_id;
    IF v_position_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR07: Đơn không tồn tại';
    END IF;

    -- 1. Khóa theo thứ tự project -> positions -> application (CONVENTIONS mục 5) + BR9
    CALL hp_lock_position_for_owner(v_position_id, p_actor_id, v_project_id, v_pstatus, v_status);
    SELECT slots INTO v_slots FROM positions WHERE id = v_position_id;  -- đã khóa ở trên
    SELECT applicant_id, status INTO v_applicant, v_app_status
      FROM application WHERE id = p_application_id FOR UPDATE;

    -- 2. Kiểm tra lại mọi điều kiện SAU khi đã giữ khóa
    IF v_app_status <> 'pending' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR11: Đơn đã kết thúc, không chấp nhận lần nữa';
    END IF;
    IF v_pstatus NOT IN ('planning','active') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR07: Chỉ dự án planning hoặc active được duyệt đơn';
    END IF;
    IF v_status <> 'open' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR07: Vị trí đã đóng tuyển';
    END IF;

    -- 3. Số chỗ (BR6)
    IF fn_position_filled(v_position_id) >= v_slots THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR6: Vị trí đã hết chỗ';
    END IF;

    -- 4–5. Thành viên + đảm nhiệm (gói E). Trigger của E kiểm tra lại BR6, BR7.
    CALL hp_add_or_restore_member(v_project_id, v_applicant, 'member');
    CALL hp_assign_position(v_applicant, v_position_id);

    -- 6. Kết thúc đơn
    UPDATE application
       SET status = 'accepted', processed_by = p_actor_id, decided_at = NOW()
     WHERE id = p_application_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- XEM ĐƠN (FR07: owner xem hồ sơ người nộp) — chỉ đọc
-- ---------------------------------------------------------------------
-- sp_list_position_applications(p_actor_id, p_position_id, p_status)
--   p_status NULL = mọi trạng thái. Kèm hồ sơ và mức phù hợp kỹ năng của từng người nộp.
--   Chi tiết từng kỹ năng: CALL sp_position_skill_gap(applicant_id, position_id) của gói A.
DROP PROCEDURE IF EXISTS sp_list_position_applications$$
CREATE PROCEDURE sp_list_position_applications(
    IN p_actor_id    INT UNSIGNED,
    IN p_position_id INT UNSIGNED,
    IN p_status      VARCHAR(10))
BEGIN
  DECLARE v_project_id INT UNSIGNED;
  SELECT project_id INTO v_project_id FROM positions WHERE id = p_position_id;
  IF v_project_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR07: Vị trí không tồn tại';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM project_member
                  WHERE project_id = v_project_id AND user_id = p_actor_id
                    AND role = 'owner' AND left_at IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được xem đơn ứng tuyển';
  END IF;

  SELECT a.id AS application_id, a.status, a.applied_at, a.decided_at,
         u.id AS applicant_id, u.full_name, u.email, u.bio, u.profile_url, a.message,
         (SELECT COUNT(*) FROM position_skill_requirement r
            JOIN user_skill us ON us.skill_id = r.skill_id AND us.user_id = u.id
           WHERE r.position_id = a.position_id AND us.level >= r.min_level) AS so_ky_nang_dat,
         (SELECT COUNT(*) FROM position_skill_requirement r
           WHERE r.position_id = a.position_id)                           AS tong_ky_nang_yeu_cau,
         (SELECT GROUP_CONCAT(CONCAT(s.name, ' (', us.level, ')') ORDER BY us.level DESC SEPARATOR ', ')
            FROM user_skill us JOIN skill s ON s.id = us.skill_id
           WHERE us.user_id = u.id)                                       AS ky_nang_tu_khai
    FROM application a
    JOIN users u ON u.id = a.applicant_id
   WHERE a.position_id = p_position_id
     AND (p_status IS NULL OR a.status = p_status)
   ORDER BY (a.status = 'pending') DESC, a.applied_at;
END$$

-- Người dùng xem các đơn của chính mình
DROP PROCEDURE IF EXISTS sp_my_applications$$
CREATE PROCEDURE sp_my_applications(IN p_user_id INT UNSIGNED)
BEGIN
  SELECT a.id AS application_id, p.title AS project_title, po.title AS position_title,
         a.status, a.applied_at, a.decided_at, pu.full_name AS nguoi_xu_ly
    FROM application a
    JOIN positions po ON po.id = a.position_id
    JOIN project p    ON p.id = po.project_id
    LEFT JOIN users pu ON pu.id = a.processed_by
   WHERE a.applicant_id = p_user_id
   ORDER BY a.applied_at DESC;
END$$

-- ---------------------------------------------------------------------
-- TÌM VỊ TRÍ (FR05) — chỉ đọc
-- ---------------------------------------------------------------------
-- sp_search_positions(p_keyword, p_domain_id, p_skill_id, p_only_available, p_limit, p_offset)
--   p_domain_id: lĩnh vực của dự án chứa vị trí
--   p_skill_id : vị trí có yêu cầu kỹ năng đó
--   p_only_available = 1: chỉ vị trí đang mở, còn chỗ, dự án planning/active (FR05 "lọc vị trí đang mở và còn chỗ")
--   Từ khóa: FULLTEXT ft_position_text + LIKE dự phòng (xem ghi chú ở sp_search_projects).
DROP PROCEDURE IF EXISTS sp_search_positions$$
CREATE PROCEDURE sp_search_positions(
    IN p_keyword        VARCHAR(200),
    IN p_domain_id      INT UNSIGNED,
    IN p_skill_id       INT UNSIGNED,
    IN p_only_available TINYINT,
    IN p_limit          INT UNSIGNED,
    IN p_offset         INT UNSIGNED)
BEGIN
  DECLARE v_kw    VARCHAR(200) DEFAULT NULLIF(TRIM(p_keyword), '');
  DECLARE v_limit INT UNSIGNED DEFAULT IFNULL(p_limit, 20);
  DECLARE v_off   INT UNSIGNED DEFAULT IFNULL(p_offset, 0);

  SELECT po.id AS position_id, po.title AS position_title,
         p.id AS project_id, p.title AS project_title, p.status AS project_status,
         vs.status, vs.slots, vs.filled, vs.remaining_slots, vs.tinh_trang,
         (SELECT GROUP_CONCAT(CONCAT(s.name, ' ≥ ', r.min_level) ORDER BY s.name SEPARATOR ', ')
            FROM position_skill_requirement r JOIN skill s ON s.id = r.skill_id
           WHERE r.position_id = po.id) AS ky_nang_yeu_cau,
         IF(v_kw IS NULL, NULL,
            ROUND(MATCH(po.title, po.description) AGAINST (v_kw IN BOOLEAN MODE), 4)) AS muc_lien_quan
    FROM positions po
    JOIN project p          ON p.id = po.project_id
    JOIN v_position_slots vs ON vs.position_id = po.id
   WHERE (v_kw IS NULL
          OR MATCH(po.title, po.description) AGAINST (v_kw IN BOOLEAN MODE) > 0
          OR po.title LIKE CONCAT('%', v_kw, '%')
          OR po.description LIKE CONCAT('%', v_kw, '%'))
     AND (p_domain_id IS NULL
          OR EXISTS (SELECT 1 FROM project_domain pd
                      WHERE pd.project_id = p.id AND pd.domain_id = p_domain_id))
     AND (p_skill_id IS NULL
          OR EXISTS (SELECT 1 FROM position_skill_requirement r
                      WHERE r.position_id = po.id AND r.skill_id = p_skill_id))
     AND (IFNULL(p_only_available, 0) = 0
          OR (vs.status = 'open' AND vs.remaining_slots > 0 AND p.status IN ('planning','active')))
   ORDER BY muc_lien_quan DESC, vs.remaining_slots DESC, po.id
   LIMIT v_limit OFFSET v_off;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER (lưới an toàn cho BR6, kể cả khi ai đó UPDATE trực tiếp)
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_positions_bu$$
CREATE TRIGGER trg_positions_bu BEFORE UPDATE ON positions
FOR EACH ROW
BEGIN
  IF NEW.project_id <> OLD.project_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR7: Không chuyển vị trí sang dự án khác';
  END IF;
  IF NEW.slots < OLD.slots AND NEW.slots < fn_position_filled(OLD.id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR6: Không giảm slots xuống dưới số người đang đảm nhiệm';
  END IF;
END$$

DELIMITER ;
