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
-- sp_search_projects(p_keyword, p_domain_id, p_limit, p_offset)
--   MATCH(title, description) AGAINST (p_keyword IN BOOLEAN MODE) khi p_keyword khác NULL/rỗng;
--   lọc theo lĩnh vực nếu p_domain_id khác NULL; có phân trang.

-- TODO(B): viết các procedure / trigger trên tại đây

DELIMITER ;
