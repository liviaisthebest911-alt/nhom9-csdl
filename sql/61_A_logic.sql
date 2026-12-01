-- =====================================================================
-- GÓI A — Logic: hồ sơ, kỹ năng cá nhân, gợi ý vị trí
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================
DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------
-- sp_register_user(p_email, p_password_hash, p_full_name)            -- FR01, email duy nhất
-- sp_update_profile(p_actor_id, p_full_name, p_bio, p_profile_url)   -- FR01, chỉ sửa hồ sơ của chính mình

-- FR01: đăng ký tài khoản, email duy nhất. Trả về user_id vừa tạo.
DROP PROCEDURE IF EXISTS sp_register_user$$
CREATE PROCEDURE sp_register_user(
  IN p_email         VARCHAR(255),
  IN p_password_hash VARCHAR(255),
  IN p_full_name     VARCHAR(255)   -- rộng hơn cột (150) để còn tự kiểm tra độ dài
)
BEGIN
  DECLARE v_email     VARCHAR(255);
  DECLARE v_full_name VARCHAR(255);
  DECLARE v_new_id    INT UNSIGNED;

  -- Hai người đăng ký cùng email cùng lúc: lọt qua bước kiểm tra bên dưới
  -- thì uq_users_email chặn lại ở đây.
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
    SET v_email     = LOWER(TRIM(p_email));   -- email không phân biệt hoa thường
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
    -- FR01: mật khẩu phải được băm trước khi lưu. Nhận chuỗi bcrypt ($2y$/$2a$/$2b$, 60 ký tự,
    -- là kết quả của password_hash() trong PHP) và chặn trường hợp gửi nhầm mật khẩu thô.
    IF p_password_hash NOT REGEXP '^\\$2[aby]\\$[0-9]{2}\\$[./A-Za-z0-9]{53}$' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Mật khẩu phải được băm (bcrypt) trước khi lưu';
    END IF;
    IF v_full_name IS NULL OR v_full_name = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Họ tên không được để trống';
    END IF;
    IF CHAR_LENGTH(v_full_name) > 150 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Họ tên tối đa 150 ký tự';
    END IF;
    IF CHAR_LENGTH(v_email) > 255 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Email tối đa 255 ký tự';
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
-- p_bio hoặc p_profile_url rỗng/NULL thì cột tương ứng được đặt về NULL.
DROP PROCEDURE IF EXISTS sp_update_profile$$
CREATE PROCEDURE sp_update_profile(
  IN p_actor_id    INT UNSIGNED,
  IN p_full_name   VARCHAR(255),   -- rộng hơn cột (150) để còn tự kiểm tra độ dài
  IN p_bio         TEXT,
  IN p_profile_url VARCHAR(1000)   -- rộng hơn cột (500) để còn tự kiểm tra độ dài
)
BEGIN
  DECLARE v_user_id     INT UNSIGNED DEFAULT NULL;
  DECLARE v_full_name   VARCHAR(255);
  DECLARE v_profile_url VARCHAR(1000);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SET v_full_name   = TRIM(p_full_name);
    SET v_profile_url = NULLIF(TRIM(p_profile_url), '');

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
    IF CHAR_LENGTH(v_full_name) > 150 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Họ tên tối đa 150 ký tự';
    END IF;
    IF CHAR_LENGTH(v_profile_url) > 500 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FR01: Liên kết hồ sơ tối đa 500 ký tự';
    END IF;

    UPDATE users
       SET full_name   = v_full_name,
           bio         = NULLIF(TRIM(p_bio), ''),
           profile_url = v_profile_url
     WHERE id = p_actor_id;
  COMMIT;
END$$

-- sp_set_user_skill(p_actor_id, p_skill_id, p_level)                 -- FR02, thêm hoặc đổi mức (INSERT ... ON DUPLICATE KEY UPDATE)
-- sp_remove_user_skill(p_actor_id, p_skill_id)                       -- FR02
-- FR02: thêm kỹ năng hoặc đổi mức của kỹ năng đã có (BR8: mức 1..5).
DROP PROCEDURE IF EXISTS sp_set_user_skill$$
CREATE PROCEDURE sp_set_user_skill(
  IN p_actor_id INT UNSIGNED,
  IN p_skill_id INT UNSIGNED,
  IN p_level    INT              -- INT (không phải TINYINT) để giá trị như 300 vẫn ra lỗi FR02 thay vì lỗi tràn số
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
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR8: Mức kỹ năng phải từ 1 đến 5';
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
-- Một kỹ năng tính là "đạt" khi người dùng có kỹ năng đó với level >= min_level.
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
    LEFT JOIN position_skill_requirement ps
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
    FROM position_skill_requirement ps
    JOIN skill s
      ON s.id = ps.skill_id
    LEFT JOIN user_skill us
      ON us.user_id  = p_user_id
     AND us.skill_id = ps.skill_id
   WHERE ps.position_id = p_position_id
   ORDER BY ps.min_level DESC, s.name, ps.skill_id;
END$$

-- FR01: xem hồ sơ một người dùng — thông tin chung, kỹ năng (kèm lĩnh vực), các dự án tham gia. Chỉ đọc.
DROP PROCEDURE IF EXISTS sp_view_profile$$
CREATE PROCEDURE sp_view_profile(IN p_user_id INT UNSIGNED)
BEGIN
  SELECT id AS user_id, full_name, email, bio, profile_url, created_at
    FROM users WHERE id = p_user_id;

  SELECT s.id AS skill_id, s.name AS ky_nang, us.level AS muc,
         (SELECT GROUP_CONCAT(d.name ORDER BY d.name SEPARATOR ', ')
            FROM skill_domain sd JOIN domain d ON d.id = sd.domain_id
           WHERE sd.skill_id = s.id) AS linh_vuc
    FROM user_skill us JOIN skill s ON s.id = us.skill_id
   WHERE us.user_id = p_user_id
   ORDER BY us.level DESC, s.name;

  SELECT m.project_id, p.title AS du_an, m.role, m.trang_thai, m.cac_vi_tri
    FROM v_project_members m JOIN project p ON p.id = m.project_id
   WHERE m.user_id = p_user_id
   ORDER BY m.left_at IS NOT NULL, m.joined_at DESC;
END$$

DELIMITER ; 
