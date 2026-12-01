-- =====================================================================
-- GÓI A — Logic: hồ sơ, kỹ năng cá nhân, gợi ý vị trí
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================
-- GIẢ ĐỊNH về schema (đối chiếu với file tạo bảng; sai tên thì sửa tại đây):
--   users(id, email, password_hash, full_name, bio, profile_url)
--   skill(id, name)
--   user_skill(user_id, skill_id, level)         -- khóa duy nhất (user_id, skill_id)
--   project(id, title, status)
--   positions(id, project_id, title, status, slots)
--   position_skill(position_id, skill_id, min_level)
--   position_assignment(position_id, user_id, ended_at)
--        -- ended_at IS NULL = người dùng đang đảm nhiệm vị trí
-- =====================================================================
DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------

-- FR01: đăng ký tài khoản, email duy nhất. Trả về user_id vừa tạo.
DROP PROCEDURE IF EXISTS sp_register_user$$
CREATE PROCEDURE sp_register_user(
  IN p_email         VARCHAR(255),
  IN p_password_hash VARCHAR(255),
  IN p_full_name     VARCHAR(255)
)
BEGIN
  DECLARE v_email     VARCHAR(255);
  DECLARE v_full_name VARCHAR(255);
  DECLARE v_new_id    INT UNSIGNED;

  -- Chống trường hợp hai người đăng ký cùng email cùng lúc (lọt qua bước kiểm tra bên dưới)
  DECLARE EXIT HANDLER FOR 1062
  BEGIN
    ROLLBACK;
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Email đã được đăng ký';
  END;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SET v_email     = TRIM(p_email);
    SET v_full_name = TRIM(p_full_name);

    IF v_email IS NULL OR v_email = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Email không được để trống';
    END IF;
    IF v_email NOT REGEXP '^[^@ ]+@[^@ ]+\\.[^@ ]+$' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Email không hợp lệ';
    END IF;
    IF p_password_hash IS NULL OR p_password_hash = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Mật khẩu không được để trống';
    END IF;
    IF v_full_name IS NULL OR v_full_name = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Họ tên không được để trống';
    END IF;

    IF EXISTS (SELECT 1 FROM users WHERE email = v_email) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Email đã được đăng ký';
    END IF;

    INSERT INTO users (email, password_hash, full_name)
    VALUES (v_email, p_password_hash, v_full_name);

    SET v_new_id = LAST_INSERT_ID();
  COMMIT;

  SELECT v_new_id AS user_id;
END$$


-- FR01: cập nhật hồ sơ. Chỉ nhận p_actor_id nên chỉ sửa được hồ sơ của chính mình.
DROP PROCEDURE IF EXISTS sp_update_profile$$
CREATE PROCEDURE sp_update_profile(
  IN p_actor_id    INT UNSIGNED,
  IN p_full_name   VARCHAR(255),
  IN p_bio         TEXT,
  IN p_profile_url VARCHAR(255)
)
BEGIN
  DECLARE v_user_id   INT UNSIGNED DEFAULT NULL;
  DECLARE v_full_name VARCHAR(255);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SET v_full_name = TRIM(p_full_name);

    -- Khóa dòng hồ sơ của chính người gọi
    SELECT id INTO v_user_id
      FROM users
     WHERE id = p_actor_id
     FOR UPDATE;

    IF v_user_id IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Người dùng không tồn tại';
    END IF;
    IF v_full_name IS NULL OR v_full_name = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Họ tên không được để trống';
    END IF;

    UPDATE users
       SET full_name   = v_full_name,
           bio         = NULLIF(TRIM(p_bio), ''),
           profile_url = NULLIF(TRIM(p_profile_url), '')
     WHERE id = p_actor_id;
  COMMIT;
END$$


-- FR02: thêm kỹ năng hoặc đổi mức của kỹ năng đã có.
DROP PROCEDURE IF EXISTS sp_set_user_skill$$
CREATE PROCEDURE sp_set_user_skill(
  IN p_actor_id INT UNSIGNED,
  IN p_skill_id INT UNSIGNED,
  IN p_level    TINYINT
)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_actor_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR02: Người dùng không tồn tại';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM skill WHERE id = p_skill_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR02: Kỹ năng không tồn tại';
    END IF;
    IF p_level IS NULL OR p_level NOT BETWEEN 1 AND 5 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR02: Mức kỹ năng phải từ 1 đến 5';
    END IF;

    INSERT INTO user_skill (user_id, skill_id, level)
    VALUES (p_actor_id, p_skill_id, p_level)
    ON DUPLICATE KEY UPDATE level = p_level;
  COMMIT;
END$$


-- FR02: xóa kỹ năng khỏi hồ sơ của chính mình.
DROP PROCEDURE IF EXISTS sp_remove_user_skill$$
CREATE PROCEDURE sp_remove_user_skill(
  IN p_actor_id INT UNSIGNED,
  IN p_skill_id INT UNSIGNED
)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_actor_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR02: Người dùng không tồn tại';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user_skill
                    WHERE user_id = p_actor_id AND skill_id = p_skill_id) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR02: Người dùng chưa có kỹ năng này';
    END IF;

    DELETE FROM user_skill
     WHERE user_id = p_actor_id AND skill_id = p_skill_id;
  COMMIT;
END$$


-- ---------------------------------------------------------------------
-- GỢI Ý (FR05) — chỉ đọc, không cần transaction
-- ---------------------------------------------------------------------

-- Gợi ý vị trí cho người dùng, xếp theo mức phù hợp giảm dần.
-- Vị trí không có yêu cầu kỹ năng được xếp cuối, muc_phu_hop = 'Chưa có tiêu chí đánh giá'.
DROP PROCEDURE IF EXISTS sp_suggest_positions$$
CREATE PROCEDURE sp_suggest_positions(IN p_user_id INT UNSIGNED)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR05: Người dùng không tồn tại';
  END IF;

  SELECT v.position_id,
         pr.title                                  AS project_title,
         v.title                                   AS position_title,
         v.remaining_slots,
         COUNT(us.skill_id)                        AS so_ky_nang_dat,
         COUNT(ps.skill_id)                        AS tong_ky_nang_yeu_cau,
         IF(COUNT(ps.skill_id) = 0,
            'Chưa có tiêu chí đánh giá',
            ROUND(100 * COUNT(us.skill_id) / COUNT(ps.skill_id), 1)) AS muc_phu_hop
    FROM v_position_slots v
    JOIN project pr
      ON pr.id = v.project_id
    LEFT JOIN position_skill ps
      ON ps.position_id = v.position_id
    LEFT JOIN user_skill us
      ON us.user_id  = p_user_id
     AND us.skill_id = ps.skill_id
     AND us.level   >= ps.min_level
   WHERE v.status = 'open'
     AND v.remaining_slots > 0
     AND pr.status IN ('planning', 'active')
     AND NOT EXISTS (SELECT 1
                       FROM position_assignment pa
                      WHERE pa.position_id = v.position_id
                        AND pa.user_id     = p_user_id
                        AND pa.ended_at IS NULL)
   GROUP BY v.position_id, v.project_id, pr.title, v.title, v.remaining_slots
   ORDER BY (COUNT(ps.skill_id) = 0),
            COUNT(us.skill_id) / NULLIF(COUNT(ps.skill_id), 0) DESC,
            v.remaining_slots DESC,
            v.position_id;
END$$


-- Liệt kê từng kỹ năng vị trí yêu cầu và người dùng đã đạt hay chưa.
-- level_hien_co = 0 nghĩa là người dùng chưa có kỹ năng đó.
DROP PROCEDURE IF EXISTS sp_position_skill_gap$$
CREATE PROCEDURE sp_position_skill_gap(
  IN p_user_id     INT UNSIGNED,
  IN p_position_id INT UNSIGNED
)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR05: Người dùng không tồn tại';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM positions WHERE id = p_position_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR05: Vị trí không tồn tại';
  END IF;

  SELECT ps.skill_id,
         s.name                       AS skill_name,
         ps.min_level,
         COALESCE(us.level, 0)        AS level_hien_co,
         IF(COALESCE(us.level, 0) >= ps.min_level, 'Đạt', 'Chưa đạt') AS ket_qua
    FROM position_skill ps
    JOIN skill s
      ON s.id = ps.skill_id
    LEFT JOIN user_skill us
      ON us.user_id  = p_user_id
     AND us.skill_id = ps.skill_id
   WHERE ps.position_id = p_position_id
   ORDER BY ps.min_level DESC, s.name;
END$$

DELIMITER ;
