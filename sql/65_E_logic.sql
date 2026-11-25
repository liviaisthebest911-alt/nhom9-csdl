-- =====================================================================
-- GÓI E — Logic: thành viên, đảm nhiệm vị trí, rời dự án, bàn giao owner
-- Đọc CONVENTIONS.md trước khi viết. Mẫu procedure ở mục 4.
-- =====================================================================

-- ---------------------------------------------------------------------
-- VIEW
-- ---------------------------------------------------------------------
-- v_project_members(project_id, user_id, full_name, role, joined_at, left_at, trang_thai, cac_vi_tri)
--   trang_thai: 'Đang hoạt động' / 'Đã rời'; cac_vi_tri = GROUP_CONCAT tên vị trí đang đảm nhiệm
-- TODO(E): CREATE OR REPLACE VIEW v_project_members AS ...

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

-- TODO(E): viết view / procedure / trigger trên tại đây

DELIMITER ;
