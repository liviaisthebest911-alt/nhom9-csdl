-- =====================================================================
-- GÓI C — Logic: vị trí tuyển, chỗ trống, ứng tuyển, duyệt đơn
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================

-- ---------------------------------------------------------------------
-- VIEW (dùng chung — gói A dùng để lọc gợi ý)
-- ---------------------------------------------------------------------
-- v_position_slots(position_id, project_id, title, status, slots, filled, remaining_slots)
--   filled = số dòng position_assignment có ended_at IS NULL
--            VÀ project_member tương ứng có left_at IS NULL (đúng công thức mục 2.5 báo cáo)
-- TODO(C): CREATE OR REPLACE VIEW v_position_slots AS ...

DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE PHỤ (KHÔNG mở transaction) — gói B gọi
-- ---------------------------------------------------------------------
-- hp_close_open_positions(p_project_id)
--   UPDATE positions SET status='closed', closed_at=NOW() WHERE project_id=... AND status='open'

-- ---------------------------------------------------------------------
-- PROCEDURE CHÍNH (tự mở transaction)
-- ---------------------------------------------------------------------
-- sp_create_position(p_actor_id, p_project_id, p_title, p_description, p_slots)        -- FR04, chỉ owner
-- sp_set_position_requirement(p_actor_id, p_position_id, p_skill_id, p_min_level)    -- FR04
-- sp_remove_position_requirement(p_actor_id, p_position_id, p_skill_id)
-- sp_open_position / sp_close_position(p_actor_id, p_position_id)                    -- mở lại: closed_at = NULL
-- sp_update_position_slots(p_actor_id, p_position_id, p_slots)                       -- không nhỏ hơn filled (FR04)
-- sp_apply(p_actor_id, p_position_id, p_message)                                     -- FR06
--   Vị trí open, còn chỗ, dự án planning/active, chưa đang đảm nhiệm vị trí này.
--   Đơn pending trùng đã bị chặn sẵn bởi uq_application_one_pending.
-- sp_withdraw_application(p_actor_id, p_application_id)                              -- chỉ người nộp, đơn pending
-- sp_reject_application(p_actor_id, p_application_id)                                -- chỉ owner
-- sp_accept_application(p_actor_id, p_application_id)                                -- FR07, QUAN TRỌNG NHẤT
--   Thứ tự khóa: project -> positions -> application (xem CONVENTIONS mục 5)
--     1. SELECT ... FROM project ... FOR UPDATE; SELECT ... FROM positions ... FOR UPDATE
--     2. Kiểm tra: actor là owner (BR9), đơn pending (BR11), dự án planning/active, vị trí open
--     3. Đếm filled; nếu filled >= slots -> SIGNAL 'BR6: Vị trí đã hết chỗ'
--     4. CALL hp_add_or_restore_member(project_id, applicant_id, 'member')   -- của gói E
--     5. CALL hp_assign_position(applicant_id, position_id)                  -- của gói E
--     6. UPDATE application SET status='accepted', processed_by=actor, decided_at=NOW()

-- ---------------------------------------------------------------------
-- TRIGGER (lưới an toàn cho BR6, kể cả khi ai đó INSERT trực tiếp)
-- ---------------------------------------------------------------------
-- trg_positions_bu  BEFORE UPDATE ON positions: chặn giảm slots xuống dưới filled

-- TODO(C): viết view / procedure / trigger trên tại đây

DELIMITER ;
