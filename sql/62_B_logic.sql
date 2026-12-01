-- =====================================================================
-- GÓI B — Logic: dự án, lĩnh vực, đổi trạng thái dự án
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================
DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------
-- sp_create_project(p_actor_id, p_title, p_description, p_repository_url, p_domain_ids)
--   p_domain_ids là chuỗi '1,3,4' -> INSERT ... SELECT id FROM domain WHERE FIND_IN_SET(id, p_domain_ids)
--   Trong CÙNG transaction:
--     1. INSERT project (creator_id = p_actor_id)
--     2. INSERT project_domain; nếu 0 dòng -> SIGNAL 'BR4: ...'
--     3. CALL hp_add_or_restore_member(project_id, p_actor_id, 'owner')   -- của gói E
--   Trả về id dự án mới (SELECT LAST_INSERT_ID() AS project_id lấy NGAY sau INSERT project)
-- sp_update_project(p_actor_id, p_project_id, p_title, p_description, p_repository_url)   -- chỉ owner
-- sp_set_project_domains(p_actor_id, p_project_id, p_domain_ids)                          -- chỉ owner, vẫn ≥ 1 lĩnh vực
-- sp_change_project_status(p_actor_id, p_project_id, p_new_status, p_note)
--   Trong CÙNG transaction, khóa project (FOR UPDATE):
--     1. Kiểm tra owner, trạng thái mới khác trạng thái cũ
--     2. UPDATE project.status
--     3. CALL hp_log_status_change(...)                 -- của gói D
--     4. Nếu completed/cancelled: CALL hp_close_open_positions(p_project_id)   -- của gói C

-- ---------------------------------------------------------------------
-- TRIGGER (BR4: không để kỹ năng / dự án mất lĩnh vực cuối cùng)
-- ---------------------------------------------------------------------
-- trg_skill_domain_bd     BEFORE DELETE ON skill_domain
-- trg_project_domain_bd   BEFORE DELETE ON project_domain
--   Nếu đây là dòng cuối cùng của skill/project -> SIGNAL 'BR4: ...'
--   (sp_set_project_domains nên INSERT lĩnh vực mới TRƯỚC rồi mới DELETE lĩnh vực cũ)

-- ---------------------------------------------------------------------
-- TÌM KIẾM (FR05) — chỉ đọc
-- ---------------------------------------------------------------------
-- sp_search_projects(p_keyword, p_domain_id, p_skill_id, p_limit, p_offset)
--   MATCH(title, description) AGAINST (p_keyword IN BOOLEAN MODE) khi p_keyword khác NULL/rỗng;
--   lọc theo lĩnh vực nếu p_domain_id khác NULL; có phân trang.


-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction) — gói C, E gọi (CONVENTIONS mục 6)
-- hp_lock_project_for_owner: khóa dòng project (FOR UPDATE) rồi kiểm tra p_actor_id là owner (BR9).
-- Trả về trạng thái dự án qua p_status.
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS hp_lock_project_for_owner$$
CREATE PROCEDURE hp_lock_project_for_owner(
    IN  p_project_id INT UNSIGNED,
    IN  p_actor_id   INT UNSIGNED,
    OUT p_status     VARCHAR(20))
BEGIN
  DECLARE v_is_owner INT DEFAULT 0;
  SET p_status = NULL;

  SELECT status INTO p_status FROM project WHERE id = p_project_id FOR UPDATE;
  IF p_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Dự án không tồn tại';
  END IF;

  SELECT COUNT(*) INTO v_is_owner
    FROM project_member
   WHERE project_id = p_project_id AND user_id = p_actor_id
     AND role = 'owner' AND left_at IS NULL
   LOCK IN SHARE MODE;
  IF v_is_owner = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được thực hiện thao tác này';
  END IF;
END$$

-- ---------------------------------------------------------------------
-- sp_create_project: tạo dự án + lĩnh vực + owner trong CÙNG transaction
-- p_domain_ids: chuỗi '1,3,4'
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_create_project$$
CREATE PROCEDURE sp_create_project(
  IN p_actor_id        INT UNSIGNED,
  IN p_title           VARCHAR(200),
  IN p_description     TEXT,
  IN p_repository_url  VARCHAR(500),
  IN p_domain_ids      VARCHAR(255)
)
BEGIN
  DECLARE v_project_id  INT UNSIGNED;
  DECLARE v_now         DATETIME;
  DECLARE v_rows        INT;
  DECLARE v_ids         VARCHAR(255);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  SET v_ids = REPLACE(IFNULL(p_domain_ids, ''), ' ', '');
  SET v_now = NOW();

  START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_actor_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Người dùng không tồn tại';
    END IF;

    IF p_title IS NULL OR TRIM(p_title) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Tiêu đề dự án không được để trống';
    END IF;

    -- 1. Tạo dự án (created_at = last_activity_at, status mặc định 'planning')
    INSERT INTO project (creator_id, title, description, repository_url, created_at, last_activity_at)
    VALUES (p_actor_id, TRIM(p_title), IFNULL(p_description, ''), NULLIF(TRIM(p_repository_url), ''), v_now, v_now);
    SET v_project_id = LAST_INSERT_ID();      -- lấy NGAY sau INSERT project

    -- 2. Gắn lĩnh vực; 0 dòng -> BR4
    INSERT INTO project_domain (project_id, domain_id)
    SELECT v_project_id, d.id FROM domain d WHERE FIND_IN_SET(d.id, v_ids);
    SET v_rows = ROW_COUNT();

    IF v_rows = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR4: Dự án phải thuộc ít nhất một lĩnh vực';
    END IF;

    -- 3. Người tạo là owner đầu tiên (BR2) — procedure của gói E
    CALL hp_add_or_restore_member(v_project_id, p_actor_id, 'owner');
  COMMIT;

  SELECT v_project_id AS project_id;
END$$

-- ---------------------------------------------------------------------
-- sp_update_project: chỉ owner
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_update_project$$
CREATE PROCEDURE sp_update_project(
  IN p_actor_id        INT UNSIGNED,
  IN p_project_id      INT UNSIGNED,
  IN p_title           VARCHAR(200),
  IN p_description     TEXT,
  IN p_repository_url  VARCHAR(500)
)
BEGIN
  DECLARE v_status  VARCHAR(20);
  DECLARE v_owner   INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    -- Khóa project trước (mục 5)
    SELECT status INTO v_status FROM project WHERE id = p_project_id FOR UPDATE;
    IF v_status IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Dự án không tồn tại';
    END IF;

    -- Đọc thường (không FOR UPDATE): project đã bị khóa nên việc bàn giao owner
    -- (cũng khóa project trước) không thể chen vào. Tránh khóa project_member
    -- trước positions khi các procedure khác đi cùng đường.
    SELECT user_id INTO v_owner
      FROM project_member
     WHERE project_id = p_project_id AND role = 'owner' AND left_at IS NULL;

    IF v_owner IS NULL OR v_owner <> p_actor_id THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được thực hiện thao tác này';
    END IF;

    IF p_title IS NULL OR TRIM(p_title) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Tiêu đề dự án không được để trống';
    END IF;

    UPDATE project
       SET title            = TRIM(p_title),
           description      = IFNULL(p_description, ''),
           repository_url   = NULLIF(TRIM(p_repository_url), ''),
           last_activity_at = NOW()
     WHERE id = p_project_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- sp_set_project_domains: thay toàn bộ danh sách lĩnh vực, vẫn >= 1
-- Thứ tự: kiểm tra -> INSERT mới -> DELETE cũ (để trigger BR4 không chặn nhầm)
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_set_project_domains$$
CREATE PROCEDURE sp_set_project_domains(
  IN p_actor_id    INT UNSIGNED,
  IN p_project_id  INT UNSIGNED,
  IN p_domain_ids  VARCHAR(255)
)
BEGIN
  DECLARE v_status  VARCHAR(20);
  DECLARE v_owner   INT UNSIGNED;
  DECLARE v_valid   INT;
  DECLARE v_ids     VARCHAR(255);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  SET v_ids = REPLACE(IFNULL(p_domain_ids, ''), ' ', '');

  START TRANSACTION;
    SELECT status INTO v_status FROM project WHERE id = p_project_id FOR UPDATE;
    IF v_status IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Dự án không tồn tại';
    END IF;

    SELECT user_id INTO v_owner
      FROM project_member
     WHERE project_id = p_project_id AND role = 'owner' AND left_at IS NULL;

    IF v_owner IS NULL OR v_owner <> p_actor_id THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được thực hiện thao tác này';
    END IF;

    SELECT COUNT(*) INTO v_valid FROM domain WHERE FIND_IN_SET(id, v_ids);
    IF v_valid = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR4: Dự án phải thuộc ít nhất một lĩnh vực';
    END IF;

    -- Thêm lĩnh vực mới chưa có
    INSERT INTO project_domain (project_id, domain_id)
    SELECT p_project_id, d.id
      FROM domain d
     WHERE FIND_IN_SET(d.id, v_ids)
       AND NOT EXISTS (SELECT 1 FROM project_domain pd
                        WHERE pd.project_id = p_project_id AND pd.domain_id = d.id);

    -- Xóa lĩnh vực không còn trong danh sách (vẫn còn >= 1 dòng nên trigger cho qua)
    DELETE FROM project_domain
     WHERE project_id = p_project_id
       AND NOT FIND_IN_SET(domain_id, v_ids);

    UPDATE project SET last_activity_at = NOW() WHERE id = p_project_id;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- sp_change_project_status
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_change_project_status$$
CREATE PROCEDURE sp_change_project_status(
  IN p_actor_id    INT UNSIGNED,
  IN p_project_id  INT UNSIGNED,
  IN p_new_status  VARCHAR(20),
  IN p_note        VARCHAR(500)
)
BEGIN
  DECLARE v_old_status  VARCHAR(20);
  DECLARE v_owner       INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    -- 1. Khóa project (đầu thứ tự khóa)
    SELECT status INTO v_old_status FROM project WHERE id = p_project_id FOR UPDATE;
    IF v_old_status IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Dự án không tồn tại';
    END IF;

    -- 2. Quyền owner (BR9) — đọc thường, lý do như sp_update_project
    SELECT user_id INTO v_owner
      FROM project_member
     WHERE project_id = p_project_id AND role = 'owner' AND left_at IS NULL;

    IF v_owner IS NULL OR v_owner <> p_actor_id THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được thực hiện thao tác này';
    END IF;

    -- 3. Kiểm tra trạng thái mới
    IF p_new_status IS NULL
       OR p_new_status NOT IN ('planning','active','paused','completed','cancelled') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Trạng thái mới không hợp lệ';
    END IF;
    IF p_new_status = v_old_status THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR03: Trạng thái mới phải khác trạng thái hiện tại';
    END IF;

    -- 4. Cập nhật + ghi lịch sử (gói D)
    UPDATE project
       SET status = p_new_status, last_activity_at = NOW()
     WHERE id = p_project_id;

    CALL hp_log_status_change(p_project_id, p_actor_id, v_old_status, p_new_status, p_note);

    -- 5. Dự án kết thúc thì đóng các vị trí đang mở (gói C)
    IF p_new_status IN ('completed','cancelled') THEN
      CALL hp_close_open_positions(p_project_id);
    END IF;
  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER BR4: không để skill / project mất lĩnh vực cuối cùng
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_skill_domain_bd$$
CREATE TRIGGER trg_skill_domain_bd
BEFORE DELETE ON skill_domain
FOR EACH ROW
BEGIN
  IF (SELECT COUNT(*) FROM skill_domain WHERE skill_id = OLD.skill_id) <= 1 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'BR4: Kỹ năng phải thuộc ít nhất một lĩnh vực';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_project_domain_bd$$
CREATE TRIGGER trg_project_domain_bd
BEFORE DELETE ON project_domain
FOR EACH ROW
BEGIN
  IF (SELECT COUNT(*) FROM project_domain WHERE project_id = OLD.project_id) <= 1 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'BR4: Dự án phải thuộc ít nhất một lĩnh vực';
  END IF;
END$$

-- ---------------------------------------------------------------------
-- sp_search_projects (FR05) — chỉ đọc, không transaction
--   Tìm theo từ khóa (FULLTEXT, kèm LIKE để vẫn tìm được từ ngắn 1–2 chữ cái như "số",
--   vì InnoDB bỏ qua token ngắn hơn innodb_ft_min_token_size = 3), lọc theo lĩnh vực và
--   theo kỹ năng mà các vị trí của dự án yêu cầu (FR05: "từ khóa, lĩnh vực và kỹ năng").
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_search_projects$$
CREATE PROCEDURE sp_search_projects(
  IN p_keyword    VARCHAR(200),
  IN p_domain_id  INT UNSIGNED,
  IN p_skill_id   INT UNSIGNED,
  IN p_limit      INT,
  IN p_offset     INT
)
BEGIN
  DECLARE v_kw      VARCHAR(200);
  DECLARE v_limit   INT;
  DECLARE v_offset  INT;

  SET v_kw     = NULLIF(TRIM(IFNULL(p_keyword, '')), '');
  SET v_limit  = IF(p_limit  IS NULL OR p_limit  < 1, 20, LEAST(p_limit, 100));
  SET v_offset = IF(p_offset IS NULL OR p_offset < 0, 0, p_offset);

  SELECT p.id, p.title, p.description, p.status, p.repository_url,
         p.created_at, p.last_activity_at,
         (SELECT GROUP_CONCAT(d.name ORDER BY d.name SEPARATOR ', ')
            FROM project_domain pd JOIN domain d ON d.id = pd.domain_id
           WHERE pd.project_id = p.id) AS domains,
         (SELECT u.full_name FROM project_member pm JOIN users u ON u.id = pm.user_id
           WHERE pm.project_id = p.id AND pm.role = 'owner' AND pm.left_at IS NULL) AS owner_name,
         (SELECT COUNT(*) FROM positions po
           WHERE po.project_id = p.id AND po.status = 'open') AS open_positions,
         IF(v_kw IS NULL, NULL,
            ROUND(MATCH(p.title, p.description) AGAINST (v_kw IN BOOLEAN MODE), 4)) AS relevance
    FROM project p
   WHERE (v_kw IS NULL
          OR MATCH(p.title, p.description) AGAINST (v_kw IN BOOLEAN MODE) > 0
          OR p.title       LIKE CONCAT('%', v_kw, '%')
          OR p.description LIKE CONCAT('%', v_kw, '%'))
     AND (p_domain_id IS NULL OR EXISTS (SELECT 1 FROM project_domain pd2
                                          WHERE pd2.project_id = p.id
                                            AND pd2.domain_id = p_domain_id))
     AND (p_skill_id IS NULL OR EXISTS (SELECT 1 FROM positions po2
                                          JOIN position_skill_requirement r ON r.position_id = po2.id
                                         WHERE po2.project_id = p.id
                                           AND r.skill_id = p_skill_id))
   ORDER BY relevance DESC, p.last_activity_at DESC, p.id DESC
   LIMIT v_limit OFFSET v_offset;
END$$

-- FR03/FR10: xem chi tiết một dự án — thông tin chung + tiến độ (D) + chỗ trống từng vị trí (C). Chỉ đọc.
DROP PROCEDURE IF EXISTS sp_project_detail$$
CREATE PROCEDURE sp_project_detail(IN p_project_id INT UNSIGNED)
BEGIN
  SELECT p.id AS project_id, p.title, p.description, p.status, p.repository_url,
         c.full_name AS nguoi_tao,
         (SELECT u.full_name FROM project_member pm JOIN users u ON u.id = pm.user_id
           WHERE pm.project_id = p.id AND pm.role = 'owner' AND pm.left_at IS NULL) AS owner_hien_tai,
         (SELECT GROUP_CONCAT(d.name ORDER BY d.name SEPARATOR ', ')
            FROM project_domain pd JOIN domain d ON d.id = pd.domain_id
           WHERE pd.project_id = p.id) AS linh_vuc,
         v.total_tasks, v.done_tasks, v.tien_do,
         p.created_at, p.last_activity_at
    FROM project p
    JOIN users c ON c.id = p.creator_id
    LEFT JOIN v_project_progress v ON v.project_id = p.id
   WHERE p.id = p_project_id;

  SELECT position_id, title, status, slots, filled, remaining_slots, tinh_trang
    FROM v_position_slots
   WHERE project_id = p_project_id
   ORDER BY position_id;
END$$

DELIMITER ;
