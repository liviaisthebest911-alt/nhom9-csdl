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
-- sp_set_user_skill(p_actor_id, p_skill_id, p_level)                 -- FR02, thêm hoặc đổi mức (INSERT ... ON DUPLICATE KEY UPDATE)
-- sp_remove_user_skill(p_actor_id, p_skill_id)                       -- FR02

-- ---------------------------------------------------------------------
-- GỢI Ý (FR05) — chỉ đọc, không cần transaction
-- ---------------------------------------------------------------------
-- sp_suggest_positions(p_user_id)
--   Trả về: position_id, project_title, position_title, remaining_slots,
--           so_ky_nang_dat, tong_ky_nang_yeu_cau, muc_phu_hop (%),
--           'Chưa có tiêu chí đánh giá' nếu vị trí không có yêu cầu kỹ năng
--   Điều kiện: vị trí open, còn chỗ (dùng view v_position_slots của gói C),
--              dự án planning/active, KHÔNG gợi ý vị trí người dùng đang đảm nhiệm.
-- sp_position_skill_gap(p_user_id, p_position_id)
--   Liệt kê từng kỹ năng yêu cầu: min_level, level hiện có, 'Đạt' / 'Chưa đạt'

-- TODO(A): viết các procedure trên tại đây

DELIMITER ;
