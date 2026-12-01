-- =====================================================================
-- Kiểm thử logic từng gói A–E (trigger, procedure, view) — tự chấm PASS/FAIL
-- Chạy SAU 00_run_all.sql (có thể chạy trước hoặc sau test_scenarios.sql), từ thư mục gốc repo:
--   mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_logic.sql"
-- Kết quả đúng: dòng cuối "FAIL = 0".
-- Dữ liệu thử dùng ID 910–919 và email *@test.vn; sp_ tự COMMIT nên muốn chạy lại thì dựng lại DB.
-- =====================================================================

DROP TEMPORARY TABLE IF EXISTS t_result;
CREATE TEMPORARY TABLE t_result (id INT AUTO_INCREMENT PRIMARY KEY, label VARCHAR(255), ok TINYINT, detail TEXT);

DELIMITER $$
DROP PROCEDURE IF EXISTS t_expect_error$$
CREATE PROCEDURE t_expect_error(IN p_label VARCHAR(255), IN p_sql TEXT, IN p_prefix VARCHAR(20))
BEGIN
  DECLARE v_msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
  SET @t_sql = p_sql;
  PREPARE t_stmt FROM @t_sql;
  EXECUTE t_stmt;
  DEALLOCATE PREPARE t_stmt;
  INSERT INTO t_result (label, ok, detail)
  VALUES (CONCAT('[PHẢI LỖI] ', p_label), v_msg IS NOT NULL AND v_msg LIKE CONCAT(p_prefix, '%'),
          IFNULL(v_msg, '(không có lỗi)'));
END$$

DROP PROCEDURE IF EXISTS t_expect_ok$$
CREATE PROCEDURE t_expect_ok(IN p_label VARCHAR(255), IN p_sql TEXT)
BEGIN
  DECLARE v_msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
  SET @t_sql = p_sql;
  PREPARE t_stmt FROM @t_sql;
  EXECUTE t_stmt;
  DEALLOCATE PREPARE t_stmt;
  INSERT INTO t_result (label, ok, detail) VALUES (CONCAT('[PHẢI ĐƯỢC] ', p_label), v_msg IS NULL, IFNULL(v_msg, 'OK'));
END$$

DROP PROCEDURE IF EXISTS t_check$$
CREATE PROCEDURE t_check(IN p_label VARCHAR(255), IN p_cond TINYINT, IN p_detail TEXT)
BEGIN
  INSERT INTO t_result (label, ok, detail) VALUES (CONCAT('[KIỂM TRA] ', p_label), IFNULL(p_cond, 0), p_detail);
END$$
DELIMITER ;

SET @hash := '$2y$10$zomEGfeW/u8r6SPSy3O7F.FbqOSPYz7Sz4FNaRB4aoqKReQmxzpsm';

-- =====================================================================
-- GÓI A — hồ sơ, kỹ năng, gợi ý
-- =====================================================================
SET @sql = CONCAT('CALL sp_register_user(''Moi.Test@Test.vn'', ''', @hash, ''', ''Người Thử'')');
CALL t_expect_ok('A: đăng ký tài khoản mới', @sql);
SELECT id INTO @u FROM users WHERE email = 'moi.test@test.vn';
CALL t_check('A: email được chuẩn hóa chữ thường', @u IS NOT NULL, CONCAT('user_id = ', IFNULL(@u, 'NULL')));
SET @sql = CONCAT('CALL sp_register_user(''moi.test@test.vn'', ''', @hash, ''', ''Trùng'')');
CALL t_expect_error('A: FR01 email trùng', @sql, 'FR01');
CALL t_expect_error('A: FR01 mật khẩu chưa băm', 'CALL sp_register_user(''x@test.vn'', ''123456'', ''X'')', 'FR01');
CALL t_expect_error('A: FR01 email sai định dạng', CONCAT('CALL sp_register_user(''khong-co-a-cong'', ''', @hash, ''', ''X'')'), 'FR01');
CALL t_expect_ok('A: sửa hồ sơ của mình', CONCAT('CALL sp_update_profile(', @u, ', ''Người Thử Hai'', ''Giới thiệu'', NULL)'));
SELECT full_name = 'Người Thử Hai' INTO @b FROM users WHERE id = @u;
CALL t_check('A: họ tên đã đổi', @b, NULL);
CALL t_expect_error('A: BR8 mức kỹ năng 6', CONCAT('CALL sp_set_user_skill(', @u, ', 3, 6)'), 'BR8');
CALL t_expect_ok('A: thêm kỹ năng SQL mức 2', CONCAT('CALL sp_set_user_skill(', @u, ', 3, 2)'));
CALL t_expect_ok('A: đổi mức SQL lên 4 (không tạo dòng thứ hai)', CONCAT('CALL sp_set_user_skill(', @u, ', 3, 4)'));
SELECT COUNT(*), MAX(level) INTO @n, @lv FROM user_skill WHERE user_id = @u AND skill_id = 3;
CALL t_check('A: một dòng, mức hiện tại = 4', @n = 1 AND @lv = 4, CONCAT(@n, ' dòng, mức ', @lv));
CALL t_expect_error('A: FR02 xóa kỹ năng chưa khai báo', CONCAT('CALL sp_remove_user_skill(', @u, ', 14)'), 'FR02');
CALL t_expect_ok('A: xóa kỹ năng', CONCAT('CALL sp_remove_user_skill(', @u, ', 3)'));

-- Gợi ý: user 8 đang đảm nhiệm vị trí 1 -> không được gợi ý vị trí 1;
--        vị trí 2 (hết chỗ) và vị trí 3 (đóng) không được gợi ý cho ai
DROP TEMPORARY TABLE IF EXISTS t_sugg;
CREATE TEMPORARY TABLE t_sugg (position_id INT);
-- (đọc lại đúng điều kiện lọc của sp_suggest_positions qua view để kiểm tra)
INSERT INTO t_sugg
SELECT vs.position_id FROM v_position_slots vs JOIN project p ON p.id = vs.project_id
 WHERE vs.status = 'open' AND vs.remaining_slots > 0 AND p.status IN ('planning','active');
SELECT COUNT(*) INTO @n FROM t_sugg WHERE position_id IN (2, 3);
CALL t_check('A: vị trí hết chỗ / đã đóng bị loại khỏi danh sách có thể gợi ý', @n = 0, NULL);
CALL t_expect_ok('A: sp_suggest_positions chạy được', 'CALL sp_suggest_positions(8)');
CALL t_expect_ok('A: sp_position_skill_gap vị trí không có tiêu chí', 'CALL sp_position_skill_gap(7, 9)');

-- =====================================================================
-- GÓI B — dự án, lĩnh vực, trạng thái, tìm kiếm
-- =====================================================================
SELECT COUNT(*) INTO @before FROM project;
CALL t_expect_error('B: BR4 tạo dự án không có lĩnh vực hợp lệ', 'CALL sp_create_project(5, ''Dự án lỗi'', ''mô tả'', NULL, ''99,100'')', 'BR4');
SELECT COUNT(*) INTO @after FROM project;
CALL t_check('B: dự án lỗi KHÔNG bị lọt vào DB (ROLLBACK)', @before = @after, CONCAT(@before, ' -> ', @after));
CALL t_expect_ok('B: tạo dự án với lĩnh vực "3, 4" (có dấu cách)', 'CALL sp_create_project(5, ''Dự án kiểm thử B'', ''Mô tả kiểm thử'', '' '', ''3, 4'')');
SELECT MAX(id) INTO @p FROM project WHERE title = 'Dự án kiểm thử B';
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = @p AND user_id = 5 AND role = 'owner' AND left_at IS NULL;
CALL t_check('B: người tạo là owner', @n = 1, NULL);
SELECT COUNT(*) INTO @n FROM project_domain WHERE project_id = @p;
CALL t_check('B: có 2 lĩnh vực', @n = 2, CONCAT(@n, ' lĩnh vực'));
SELECT repository_url IS NULL AND last_activity_at = created_at INTO @b FROM project WHERE id = @p;
CALL t_check('B: repository_url rỗng -> NULL; last_activity_at = created_at', @b, NULL);
CALL t_expect_error('B: BR9 người khác sửa dự án', CONCAT('CALL sp_update_project(6, ', @p, ', ''x'', ''y'', NULL)'), 'BR9');
CALL t_expect_error('B: BR4 đặt danh sách lĩnh vực rỗng', CONCAT('CALL sp_set_project_domains(5, ', @p, ', '''')'), 'BR4');
CALL t_expect_ok('B: đổi lĩnh vực sang 1,2', CONCAT('CALL sp_set_project_domains(5, ', @p, ', ''1,2'')'));
SELECT GROUP_CONCAT(domain_id ORDER BY domain_id) INTO @s FROM project_domain WHERE project_id = @p;
CALL t_check('B: lĩnh vực hiện tại = 1,2', @s = '1,2', @s);
CALL t_expect_error('B: BR4 trigger chặn xóa trực tiếp lĩnh vực cuối',
  'DELETE FROM project_domain WHERE project_id = 2', 'BR4');
CALL t_expect_error('B: BR4 trigger chặn xóa lĩnh vực cuối của kỹ năng',
  'DELETE FROM skill_domain WHERE skill_id = 1', 'BR4');
CALL t_expect_ok('B: xóa một trong hai lĩnh vực của kỹ năng thì được',
  'DELETE FROM skill_domain WHERE skill_id = 2 AND domain_id = 4');
CALL t_expect_error('B: FR03 đổi sang đúng trạng thái hiện tại', CONCAT('CALL sp_change_project_status(5, ', @p, ', ''planning'', NULL)'), 'FR03');
CALL t_expect_error('B: FR03 trạng thái không hợp lệ', CONCAT('CALL sp_change_project_status(5, ', @p, ', ''deleted'', NULL)'), 'FR03');
CALL t_expect_ok('B: chuyển planning -> active', CONCAT('CALL sp_change_project_status(5, ', @p, ', ''active'', ''Bắt đầu'')'));

-- Tìm kiếm
DROP TEMPORARY TABLE IF EXISTS t_cnt;
SELECT COUNT(*) INTO @n FROM project p
 WHERE MATCH(p.title, p.description) AGAINST ('thư viện' IN BOOLEAN MODE) > 0 OR p.title LIKE '%thư viện%';
CALL t_check('B: từ khóa "thư viện" khớp dự án 1', @n >= 1, CONCAT(@n, ' dự án'));
CALL t_expect_ok('B: sp_search_projects theo từ khóa 2 chữ cái "số"', 'CALL sp_search_projects(''số'', NULL, NULL, 10, 0)');
CALL t_expect_ok('B: sp_search_projects theo kỹ năng Java', 'CALL sp_search_projects(NULL, NULL, 1, 10, 0)');
CALL t_expect_ok('C: sp_search_positions chỉ vị trí còn chỗ', 'CALL sp_search_positions(''thiết kế'', NULL, NULL, 1, 10, 0)');

-- =====================================================================
-- GÓI C — vị trí, ứng tuyển, xét duyệt
-- =====================================================================
CALL t_expect_error('C: BR9 người khác tạo vị trí', CONCAT('CALL sp_create_position(6, ', @p, ', ''X'', ''x'', 1)'), 'BR9');
CALL t_expect_error('C: BR5 slots = 0', CONCAT('CALL sp_create_position(5, ', @p, ', ''X'', ''x'', 0)'), 'BR5');
CALL t_expect_ok('C: tạo vị trí 2 chỗ', CONCAT('CALL sp_create_position(5, ', @p, ', ''Vị trí kiểm thử'', ''mô tả'', 2)'));
SELECT MAX(id) INTO @pos FROM positions WHERE project_id = @p;
CALL t_expect_ok('C: thêm yêu cầu kỹ năng', CONCAT('CALL sp_set_position_requirement(5, ', @pos, ', 3, 3)'));
CALL t_expect_error('C: BR8 min_level 0', CONCAT('CALL sp_set_position_requirement(5, ', @pos, ', 3, 0)'), 'BR8');
CALL t_expect_ok('C: FR04 sửa tên, mô tả vị trí', CONCAT('CALL sp_update_position(5, ', @pos, ', ''Vị trí kiểm thử (sửa)'', ''mô tả mới'')'));

CALL t_expect_ok('C: user 11 nộp đơn', CONCAT('CALL sp_apply(11, ', @pos, ', ''Xin vào'')'));
SELECT MAX(id) INTO @a1 FROM application WHERE position_id = @pos AND applicant_id = 11;
CALL t_expect_error('C: FR06 nộp đơn pending thứ hai', CONCAT('CALL sp_apply(11, ', @pos, ', ''lần 2'')'), 'FR06');
CALL t_expect_error('C: FR06 người khác rút đơn', CONCAT('CALL sp_withdraw_application(10, ', @a1, ')'), 'FR06');
CALL t_expect_ok('C: người nộp rút đơn', CONCAT('CALL sp_withdraw_application(11, ', @a1, ')'));
CALL t_expect_error('C: BR11 duyệt đơn đã rút', CONCAT('CALL sp_accept_application(5, ', @a1, ')'), 'BR11');
CALL t_expect_ok('C: FR06 nộp đơn mới sau khi rút', CONCAT('CALL sp_apply(11, ', @pos, ', ''lần 3'')'));
SELECT MAX(id) INTO @a2 FROM application WHERE position_id = @pos AND applicant_id = 11;
CALL t_expect_ok('C: FR07 owner xem danh sách đơn kèm hồ sơ', CONCAT('CALL sp_list_position_applications(5, ', @pos, ', ''pending'')'));
CALL t_expect_error('C: BR9 người khác xem đơn', CONCAT('CALL sp_list_position_applications(6, ', @pos, ', NULL)'), 'BR9');
CALL t_expect_ok('C: owner duyệt đơn', CONCAT('CALL sp_accept_application(5, ', @a2, ')'));
SELECT status = 'accepted' AND processed_by = 5 AND decided_at IS NOT NULL INTO @b FROM application WHERE id = @a2;
CALL t_check('C: đơn ghi người xử lý + thời điểm', @b, NULL);
CALL t_expect_error('C: FR06 nộp đơn vào vị trí đang đảm nhiệm', CONCAT('CALL sp_apply(11, ', @pos, ', ''x'')'), 'FR06');
CALL t_expect_ok('C: user 10 nộp đơn', CONCAT('CALL sp_apply(10, ', @pos, ', ''x'')'));
SELECT MAX(id) INTO @a3 FROM application WHERE position_id = @pos AND applicant_id = 10;
CALL t_expect_ok('C: owner từ chối đơn', CONCAT('CALL sp_reject_application(5, ', @a3, ')'));
CALL t_expect_error('C: BR11 chấp nhận đơn đã từ chối', CONCAT('CALL sp_accept_application(5, ', @a3, ')'), 'BR11');

-- slots
CALL t_expect_ok('C: giảm slots 2 -> 1 (bằng filled)', CONCAT('CALL sp_update_position_slots(5, ', @pos, ', 1)'));
CALL t_expect_error('C: BR5 sửa slots về 0', 'CALL sp_update_position_slots(2, 1, 0)', 'BR5');
CALL t_expect_ok('C: tăng slots vị trí 2 lên 2', 'CALL sp_update_position_slots(2, 2, 2)');
CALL t_expect_ok('C: user 7 nộp đơn vị trí 2', 'CALL sp_apply(7, 2, ''x'')');
SELECT MAX(id) INTO @a4 FROM application WHERE position_id = 2 AND applicant_id = 7;
CALL t_expect_ok('C: duyệt user 7 vào vị trí 2 -> filled = 2', CONCAT('CALL sp_accept_application(2, ', @a4, ')'));
CALL t_expect_error('C: FR04 giảm slots vị trí 2 xuống 1 khi filled = 2', 'CALL sp_update_position_slots(2, 2, 1)', 'FR04');
CALL t_expect_error('C: BR6 trigger chặn UPDATE trực tiếp slots dưới filled', 'UPDATE positions SET slots = 1 WHERE id = 2', 'BR6');

-- đóng / mở / dự án kết thúc
CALL t_expect_ok('C: đóng vị trí', CONCAT('CALL sp_close_position(5, ', @pos, ')'));
CALL t_expect_error('C: FR06 nộp đơn vị trí đã đóng', CONCAT('CALL sp_apply(4, ', @pos, ', ''x'')'), 'FR06');
CALL t_expect_ok('C: mở lại vị trí', CONCAT('CALL sp_open_position(5, ', @pos, ')'));
SELECT status = 'open' AND closed_at IS NULL INTO @b FROM positions WHERE id = @pos;
CALL t_check('C: mở lại thì closed_at = NULL', @b, NULL);
CALL t_expect_ok('B+C+D: chuyển dự án sang completed', CONCAT('CALL sp_change_project_status(5, ', @p, ', ''completed'', ''Xong'')'));
SELECT COUNT(*) INTO @n FROM positions WHERE project_id = @p AND status = 'open';
CALL t_check('B+C: dự án completed -> mọi vị trí đã đóng', @n = 0, CONCAT('còn mở ', @n));
SELECT COUNT(*) INTO @n FROM project_status_history WHERE project_id = @p;
CALL t_check('B+D: lịch sử có 2 lần đổi trạng thái', @n = 2, CONCAT(@n, ' dòng'));
CALL t_expect_error('C: không mở lại vị trí của dự án đã kết thúc', CONCAT('CALL sp_open_position(5, ', @pos, ')'), 'FR04');
CALL t_expect_error('C: FR06 nộp đơn khi dự án completed', CONCAT('CALL sp_apply(4, ', @pos, ', ''x'')'), 'FR06');

-- =====================================================================
-- GÓI D — công việc, tiến độ, đình trệ
-- =====================================================================
-- Dự án 910: active, owner 2, member 4, created 20 ngày trước (để thấy last_activity_at thay đổi)
INSERT INTO project (id, creator_id, title, description, status, created_at, last_activity_at)
VALUES (910, 2, 'Dự án kiểm thử D', 'test', 'active', NOW() - INTERVAL 20 DAY, NOW() - INTERVAL 20 DAY);
INSERT INTO project_domain VALUES (910, 1);
INSERT INTO project_member (project_id, user_id, role, joined_at) VALUES
  (910, 2, 'owner', NOW() - INTERVAL 20 DAY), (910, 4, 'member', NOW() - INTERVAL 20 DAY);

SELECT progress_percent IS NULL AND tien_do = 'Chưa có dữ liệu' INTO @b FROM v_project_progress WHERE project_id = 910;
CALL t_check('D: FR10 chưa có task -> "Chưa có dữ liệu"', @b, NULL);
SELECT COUNT(*) INTO @n FROM project WHERE id = 910 AND status = 'active' AND last_activity_at < NOW() - INTERVAL 14 DAY;
CALL t_check('D: FR11 dự án 910 đang bị coi là đình trệ (20 ngày)', @n = 1, NULL);

CALL t_expect_error('D: BR9 member tạo task', 'CALL sp_create_task(4, 910, ''x'', ''x'', NULL)', 'BR9');
CALL t_expect_ok('D: owner tạo task', 'CALL sp_create_task(2, 910, ''Task D1'', ''mô tả'', CURDATE() + INTERVAL 3 DAY)');
SELECT MAX(id) INTO @t FROM task WHERE project_id = 910;
SELECT last_activity_at >= NOW() - INTERVAL 1 MINUTE INTO @b FROM project WHERE id = 910;
CALL t_check('D: FR11 tạo task cập nhật last_activity_at', @b, NULL);

UPDATE project SET last_activity_at = created_at WHERE id = 910;   -- đưa về quá khứ để kiểm tra tiếp
CALL t_expect_ok('D: owner sửa tiêu đề task', CONCAT('CALL sp_update_task(2, ', @t, ', ''Task D1 (sửa)'', ''mô tả'', NULL)'));
SELECT last_activity_at = created_at INTO @b FROM project WHERE id = 910;
CALL t_check('D: FR11 sửa tiêu đề KHÔNG tính là hoạt động', @b, NULL);

CALL t_expect_error('D: FR09 member chưa được giao không được đổi trạng thái',
  CONCAT('CALL sp_update_task_status(4, ', @t, ', ''in_progress'')'), 'BR9');
CALL t_expect_error('D: BR7 giao task cho người ngoài dự án', CONCAT('CALL sp_assign_task(2, ', @t, ', 9)'), 'BR7');
CALL t_expect_error('D: BR7 trigger chặn INSERT trực tiếp',
  CONCAT('INSERT INTO task_assignment (task_id, user_id) VALUES (', @t, ', 9)'), 'BR7');
CALL t_expect_ok('D: giao task cho member 4', CONCAT('CALL sp_assign_task(2, ', @t, ', 4)'));
CALL t_expect_error('D: giao trùng khi đang được giao', CONCAT('CALL sp_assign_task(2, ', @t, ', 4)'), 'FR09');
CALL t_expect_ok('D: người được giao đổi sang done', CONCAT('CALL sp_update_task_status(4, ', @t, ', ''done'')'));
SELECT completed_at IS NOT NULL INTO @b FROM task WHERE id = @t;
CALL t_check('D: done -> có completed_at', @b, NULL);
SELECT last_activity_at >= NOW() - INTERVAL 1 MINUTE INTO @b FROM project WHERE id = 910;
CALL t_check('D: FR11 đổi trạng thái task là hoạt động', @b, NULL);
SELECT progress_percent INTO @pp FROM v_project_progress WHERE project_id = 910;
CALL t_check('D: tiến độ 100%', @pp = 100, CONCAT(@pp, '%'));
CALL t_expect_ok('D: mở lại task', CONCAT('CALL sp_update_task_status(2, ', @t, ', ''todo'')'));
SELECT completed_at IS NULL INTO @b FROM task WHERE id = @t;
CALL t_check('D: mở lại -> xóa completed_at', @b, NULL);
CALL t_expect_ok('D: bỏ giao', CONCAT('CALL sp_unassign_task(2, ', @t, ', 4)'));
CALL t_expect_error('D: người đã bị bỏ giao không đổi trạng thái được',
  CONCAT('CALL sp_update_task_status(4, ', @t, ', ''done'')'), 'BR9');
CALL t_expect_ok('D: giao lại (khôi phục dòng cũ)', CONCAT('CALL sp_assign_task(2, ', @t, ', 4)'));
SELECT COUNT(*) INTO @n FROM task_assignment WHERE task_id = @t AND user_id = 4 AND unassigned_at IS NULL;
CALL t_check('D: một dòng phân công, đang hiệu lực', @n = 1, NULL);

-- Đình trệ trên dữ liệu mẫu: P3 (30 ngày) có, P1 (2 ngày) không
SELECT COUNT(*) INTO @n FROM project WHERE id = 3 AND status = 'active' AND last_activity_at < NOW() - INTERVAL 14 DAY;
CALL t_check('D: FR11 dự án mẫu 3 bị cảnh báo đình trệ (ngưỡng 14 ngày)', @n = 1, NULL);
SELECT COUNT(*) INTO @n FROM project WHERE id = 1 AND last_activity_at < NOW() - INTERVAL 14 DAY;
CALL t_check('D: FR11 dự án mẫu 1 KHÔNG bị cảnh báo', @n = 0, NULL);
CALL t_expect_ok('D: sp_stale_projects(14)', 'CALL sp_stale_projects(14)');

-- =====================================================================
-- GÓI E — thành viên, đảm nhiệm
-- =====================================================================
-- Dự án mẫu 1: user 8 đang đảm nhiệm vị trí 1 và được giao task 2
CALL t_expect_error('E: FR08 member khác kết thúc đảm nhiệm của user 8', 'CALL sp_end_position_assignment(4, 8, 1)', 'FR08');
CALL t_expect_ok('E: user 8 tự kết thúc vị trí 1', 'CALL sp_end_position_assignment(8, 8, 1)');
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 1 AND user_id = 8 AND left_at IS NULL;
CALL t_check('E: FR08 kết thúc vị trí KHÔNG buộc rời dự án', @n = 1, NULL);
CALL t_expect_error('E: FR08 trigger chặn đặt left_at khi còn task đang giao',
  'UPDATE project_member SET left_at = NOW() WHERE project_id = 1 AND user_id = 8', 'FR08');
CALL t_expect_error('E: BR12 không xóa thành viên', 'DELETE FROM project_member WHERE project_id = 1 AND user_id = 9', 'BR12');
CALL t_expect_error('E: BR7 trigger chặn đảm nhiệm khi không là thành viên',
  'INSERT INTO position_assignment (user_id, position_id) VALUES (5, 1)', 'BR7');
CALL t_expect_ok('E: user 8 rời dự án 1', 'CALL sp_leave_project(8, 1)');
SELECT COUNT(*) INTO @n FROM task_assignment ta JOIN task t ON t.id = ta.task_id
 WHERE t.project_id = 1 AND ta.user_id = 8 AND ta.unassigned_at IS NULL;
CALL t_check('E: user 8 không còn task đang giao', @n = 0, CONCAT('còn ', @n));
SELECT COUNT(*) INTO @n FROM v_project_members WHERE project_id = 1 AND trang_thai = 'Đã rời';
CALL t_check('E: v_project_members hiển thị 2 người đã rời (9 và 8)', @n = 2, CONCAT(@n, ' người'));
SELECT so_thanh_vien, so_nguoi_dam_nhiem INTO @m, @d FROM v_project_staffing WHERE project_id = 1;
CALL t_check('E: FR10 người kiêm nhiều vị trí chỉ tính 1 thành viên', @d <= @m, CONCAT(@m, ' thành viên, ', @d, ' người đảm nhiệm'));

-- =====================================================================
-- KẾT QUẢ
-- =====================================================================
SELECT id, IF(ok, 'PASS', 'FAIL') AS kq, label, detail FROM t_result ORDER BY id;
SELECT CONCAT('Tổng: ', COUNT(*), ' kiểm tra — PASS = ', SUM(ok), ', FAIL = ', SUM(1 - ok)) AS ket_qua FROM t_result;

DROP PROCEDURE IF EXISTS t_expect_error;
DROP PROCEDURE IF EXISTS t_expect_ok;
DROP PROCEDURE IF EXISTS t_check;
DROP TEMPORARY TABLE IF EXISTS t_result;
DROP TEMPORARY TABLE IF EXISTS t_sugg;
