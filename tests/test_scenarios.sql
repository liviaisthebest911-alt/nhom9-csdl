-- =====================================================================
-- 3 tình huống liên gói — cả nhóm cùng kiểm tra khi ghép (gói B điều phối)
-- Chạy NGAY SAU 00_run_all.sql, từ thư mục gốc repo (KHÔNG cần --force):
--   mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_scenarios.sql"
--
-- File tự chấm: mỗi kiểm tra ghi PASS/FAIL vào bảng tạm, cuối file in bảng kết quả và tổng số.
-- Kết quả đúng: dòng cuối "FAIL = 0".
--
-- Dữ liệu thử dùng ID 900–909. Vì các sp_ tự COMMIT (CONVENTIONS mục 4) nên KHÔNG ROLLBACK được
-- như test_schema_constraints.sql; muốn chạy lại thì dựng lại DB bằng 00_run_all.sql trước.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Công cụ kiểm thử (xóa ở cuối file)
-- ---------------------------------------------------------------------
DROP TEMPORARY TABLE IF EXISTS t_result;
CREATE TEMPORARY TABLE t_result (
  id     INT AUTO_INCREMENT PRIMARY KEY,
  label  VARCHAR(255),
  ok     TINYINT,
  detail TEXT
);

DELIMITER $$
-- Chạy câu lệnh, kỳ vọng LỖI có thông báo bắt đầu bằng p_prefix (vd. 'BR6', 'FR08')
DROP PROCEDURE IF EXISTS t_expect_error$$
CREATE PROCEDURE t_expect_error(IN p_label VARCHAR(255), IN p_sql TEXT, IN p_prefix VARCHAR(20))
BEGIN
  DECLARE v_msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
  SET @t_sql = p_sql;
  PREPARE t_stmt FROM @t_sql;
  EXECUTE t_stmt;
  DEALLOCATE PREPARE t_stmt;
  INSERT INTO t_result (label, ok, detail)
  VALUES (CONCAT('[PHẢI LỖI] ', p_label),
          v_msg IS NOT NULL AND v_msg LIKE CONCAT(p_prefix, '%'),
          IFNULL(v_msg, '(không có lỗi)'));
END$$

-- Chạy câu lệnh, kỳ vọng KHÔNG lỗi
DROP PROCEDURE IF EXISTS t_expect_ok$$
CREATE PROCEDURE t_expect_ok(IN p_label VARCHAR(255), IN p_sql TEXT)
BEGIN
  DECLARE v_msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
  SET @t_sql = p_sql;
  PREPARE t_stmt FROM @t_sql;
  EXECUTE t_stmt;
  DEALLOCATE PREPARE t_stmt;
  INSERT INTO t_result (label, ok, detail)
  VALUES (CONCAT('[PHẢI ĐƯỢC] ', p_label), v_msg IS NULL, IFNULL(v_msg, 'OK'));
END$$

-- Kiểm tra một điều kiện đúng/sai
DROP PROCEDURE IF EXISTS t_check$$
CREATE PROCEDURE t_check(IN p_label VARCHAR(255), IN p_cond TINYINT, IN p_detail TEXT)
BEGIN
  INSERT INTO t_result (label, ok, detail)
  VALUES (CONCAT('[KIỂM TRA] ', p_label), IFNULL(p_cond, 0), p_detail);
END$$
DELIMITER ;

-- =====================================================================
-- Tình huống 1: Rời dự án khi còn task đang được giao (E + D, kèm C duyệt đơn)
-- Kỳ vọng: sau sp_leave_project, member có left_at; mọi position_assignment
--          của người đó trong dự án có ended_at; mọi task_assignment có unassigned_at.
--          Owner gọi sp_leave_project -> lỗi 'FR08: ...'
-- =====================================================================
-- Dữ liệu nền: dự án 900 (owner = user 2), 2 vị trí, user 4 nộp đơn vào cả hai
INSERT INTO project (id, creator_id, title, description, status) VALUES (900, 2, 'TH1 rời dự án', 'test', 'active');
INSERT INTO project_domain (project_id, domain_id) VALUES (900, 1);
INSERT INTO project_member (project_id, user_id, role) VALUES (900, 2, 'owner');
INSERT INTO positions (id, project_id, title, description, slots) VALUES
  (900, 900, 'TH1 Backend', 'test', 2), (901, 900, 'TH1 Tester', 'test', 1);
INSERT INTO application (id, position_id, applicant_id, message) VALUES
  (900, 900, 4, 'TH1'), (901, 901, 4, 'TH1');

CALL t_expect_ok('TH1: owner duyệt đơn 900 (thêm thành viên + đảm nhiệm)', 'CALL sp_accept_application(2, 900)');
CALL t_expect_ok('TH1: owner duyệt đơn 901 (người đã là thành viên, nhận thêm vị trí)', 'CALL sp_accept_application(2, 901)');
SELECT COUNT(*) INTO @n FROM position_assignment WHERE user_id = 4 AND position_id IN (900, 901) AND ended_at IS NULL;
CALL t_check('TH1: user 4 đang đảm nhiệm 2 vị trí', @n = 2, CONCAT('số vị trí = ', @n));

INSERT INTO task (id, project_id, title, description) VALUES (900, 900, 'TH1 task A', 'test'), (901, 900, 'TH1 task B', 'test');
CALL t_expect_ok('TH1: giao task 900 cho user 4', 'CALL sp_assign_task(2, 900, 4)');
CALL t_expect_ok('TH1: giao task 901 cho user 4', 'CALL sp_assign_task(2, 901, 4)');
CALL t_expect_ok('TH1: giao task 901 cho owner', 'CALL sp_assign_task(2, 901, 2)');

CALL t_expect_ok('TH1: user 4 rời dự án', 'CALL sp_leave_project(4, 900)');

SELECT left_at IS NOT NULL INTO @b FROM project_member WHERE project_id = 900 AND user_id = 4;
CALL t_check('TH1: project_member của user 4 có left_at', @b, NULL);
SELECT COUNT(*) INTO @n FROM position_assignment pa JOIN positions po ON po.id = pa.position_id
 WHERE po.project_id = 900 AND pa.user_id = 4 AND pa.ended_at IS NULL;
CALL t_check('TH1: không còn position_assignment đang hiệu lực', @n = 0, CONCAT('còn ', @n));
SELECT COUNT(*) INTO @n FROM task_assignment ta JOIN task t ON t.id = ta.task_id
 WHERE t.project_id = 900 AND ta.user_id = 4 AND ta.unassigned_at IS NULL;
CALL t_check('TH1: không còn task_assignment đang hiệu lực', @n = 0, CONCAT('còn ', @n));
SELECT COUNT(*) INTO @n FROM task_assignment WHERE task_id = 901 AND user_id = 2 AND unassigned_at IS NULL;
CALL t_check('TH1: phân công của người khác không bị ảnh hưởng', @n = 1, NULL);
SELECT filled INTO @n FROM v_position_slots WHERE position_id = 900;
CALL t_check('TH1: vị trí 900 trả lại chỗ (filled = 0)', @n = 0, CONCAT('filled = ', @n));

CALL t_expect_error('TH1: owner rời dự án khi chưa bàn giao', 'CALL sp_leave_project(2, 900)', 'FR08');
CALL t_expect_error('TH1: đã rời rồi thì không rời lần nữa', 'CALL sp_leave_project(4, 900)', 'FR08');
CALL t_expect_error('TH1: BR7 giao task cho người đã rời', 'CALL sp_assign_task(2, 900, 4)', 'BR7');
CALL t_expect_error('TH1: owner đặt left_at trực tiếp cũng bị trigger chặn',
  'UPDATE project_member SET left_at = NOW() WHERE project_id = 900 AND user_id = 2', 'FR08');

-- Tái tham gia: nộp đơn lại, được duyệt -> khôi phục đúng dòng cũ (mục 6.1 báo cáo)
INSERT INTO application (id, position_id, applicant_id, message) VALUES (902, 900, 4, 'TH1 quay lại');
CALL t_expect_ok('TH1: duyệt đơn quay lại của user 4', 'CALL sp_accept_application(2, 902)');
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 900 AND user_id = 4 AND left_at IS NULL AND role = 'member';
CALL t_check('TH1: user 4 được khôi phục thành viên (cùng một dòng)', @n = 1, NULL);

-- =====================================================================
-- Tình huống 2: Bàn giao xong vẫn đúng một owner hoạt động (E)
-- Kỳ vọng: sau sp_respond_handover(..., 1):
--   SELECT COUNT(*) FROM project_member WHERE project_id=? AND role='owner' AND left_at IS NULL  => 1
--   owner cũ là member, chưa rời dự án; creator_id của project KHÔNG đổi (BR3)
-- =====================================================================
INSERT INTO project (id, creator_id, title, description, status) VALUES (901, 3, 'TH2 bàn giao', 'test', 'active');
INSERT INTO project_domain (project_id, domain_id) VALUES (901, 2);
INSERT INTO project_member (project_id, user_id, role) VALUES (901, 3, 'owner'), (901, 5, 'member');

CALL t_expect_error('TH2: BR10 bàn giao cho chính mình', 'CALL sp_request_handover(3, 901, 3, NULL)', 'BR10');
CALL t_expect_error('TH2: BR9 member không được gửi yêu cầu bàn giao', 'CALL sp_request_handover(5, 901, 3, NULL)', 'BR9');
CALL t_expect_ok('TH2: owner 3 gửi yêu cầu cho member 5', 'CALL sp_request_handover(3, 901, 5, ''Đã thêm quyền trên GitHub'')');
SELECT MAX(id) INTO @h1 FROM project_handover WHERE project_id = 901;
CALL t_expect_error('TH2: FR12 yêu cầu pending thứ hai', 'CALL sp_request_handover(3, 901, 6, NULL)', 'FR12');
SET @sql = CONCAT('CALL sp_respond_handover(6, ', @h1, ', 1)');
CALL t_expect_error('TH2: người không phải người nhận trả lời', @sql, 'FR12');
SET @sql = CONCAT('CALL sp_respond_handover(5, ', @h1, ', 1)');
CALL t_expect_ok('TH2: member 5 chấp nhận', @sql);

SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 901 AND role = 'owner' AND left_at IS NULL;
CALL t_check('TH2: đúng 1 owner đang hoạt động', @n = 1, CONCAT('số owner = ', @n));
SELECT user_id INTO @o FROM project_member WHERE project_id = 901 AND role = 'owner' AND left_at IS NULL;
CALL t_check('TH2: owner mới là user 5', @o = 5, CONCAT('owner = ', @o));
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 901 AND user_id = 3 AND role = 'member' AND left_at IS NULL;
CALL t_check('TH2: owner cũ thành member, chưa rời dự án', @n = 1, NULL);
SELECT creator_id INTO @c FROM project WHERE id = 901;
CALL t_check('TH2: BR3 creator_id không đổi', @c = 3, CONCAT('creator_id = ', @c));
SELECT status = 'accepted' AND decided_at IS NOT NULL INTO @b FROM project_handover WHERE id = @h1;
CALL t_check('TH2: yêu cầu bàn giao accepted, có decided_at', @b, NULL);
SET @sql = CONCAT('CALL sp_respond_handover(5, ', @h1, ', 1)');
CALL t_expect_error('TH2: không chấp nhận lại yêu cầu đã kết thúc', @sql, 'FR12');
CALL t_expect_error('TH2: owner cũ mất quyền owner', 'CALL sp_change_project_status(3, 901, ''paused'', NULL)', 'BR9');

-- Bàn giao cho người CHƯA là thành viên: được thêm trong cùng giao dịch (FR12)
CALL t_expect_ok('TH2: owner 5 gửi yêu cầu cho user 7 (chưa là thành viên)', 'CALL sp_request_handover(5, 901, 7, NULL)');
SELECT MAX(id) INTO @h2 FROM project_handover WHERE project_id = 901;
SET @sql = CONCAT('CALL sp_respond_handover(7, ', @h2, ', 0)');
CALL t_expect_ok('TH2: user 7 từ chối', @sql);
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 901 AND user_id = 7;
CALL t_check('TH2: từ chối thì user 7 không được thêm vào dự án', @n = 0, NULL);
CALL t_expect_ok('TH2: gửi lại cho user 7', 'CALL sp_request_handover(5, 901, 7, NULL)');
SELECT MAX(id) INTO @h3 FROM project_handover WHERE project_id = 901;
SET @sql = CONCAT('CALL sp_respond_handover(7, ', @h3, ', 1)');
CALL t_expect_ok('TH2: user 7 chấp nhận', @sql);
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 901 AND role = 'owner' AND left_at IS NULL AND user_id = 7;
CALL t_check('TH2: user 7 được thêm và trở thành owner duy nhất', @n = 1
     AND (SELECT COUNT(*) FROM project_member WHERE project_id = 901 AND role = 'owner' AND left_at IS NULL) = 1, NULL);

-- Hủy yêu cầu
CALL t_expect_ok('TH2: owner 7 gửi yêu cầu cho user 3', 'CALL sp_request_handover(7, 901, 3, NULL)');
SELECT MAX(id) INTO @h4 FROM project_handover WHERE project_id = 901;
SET @sql = CONCAT('CALL sp_cancel_handover(3, ', @h4, ')');
CALL t_expect_error('TH2: người nhận không được hủy', @sql, 'FR12');
SET @sql = CONCAT('CALL sp_cancel_handover(7, ', @h4, ')');
CALL t_expect_ok('TH2: người giao hủy yêu cầu đang chờ', @sql);

-- =====================================================================
-- Tình huống 3: Hai lượt duyệt cho chỗ cuối (C + E)
-- (a) Tuần tự — chạy tự động trong file này.
-- (b) Đồng thời THẬT — cần 2 phiên kết nối, xem hướng dẫn ở cuối mục này
--     hoặc chạy tests/test_concurrent_accept.bat.
-- =====================================================================
INSERT INTO project (id, creator_id, title, description, status) VALUES (902, 6, 'TH3 chỗ cuối', 'test', 'active');
INSERT INTO project_domain (project_id, domain_id) VALUES (902, 4);
INSERT INTO project_member (project_id, user_id, role) VALUES (902, 6, 'owner');
INSERT INTO positions (id, project_id, title, description, slots) VALUES (902, 902, 'TH3 một chỗ', 'test', 1);
INSERT INTO application (id, position_id, applicant_id, message) VALUES (903, 902, 2, 'A'), (904, 902, 3, 'B');

CALL t_expect_error('TH3: BR9 người không phải owner duyệt', 'CALL sp_accept_application(2, 903)', 'BR9');
CALL t_expect_ok('TH3: duyệt đơn A', 'CALL sp_accept_application(6, 903)');
CALL t_expect_error('TH3: BR6 duyệt đơn B khi đã hết chỗ', 'CALL sp_accept_application(6, 904)', 'BR6');
CALL t_expect_error('TH3: BR11 duyệt lại đơn A', 'CALL sp_accept_application(6, 903)', 'BR11');
SELECT status INTO @s FROM application WHERE id = 904;
CALL t_check('TH3: đơn B vẫn pending (giao dịch lỗi đã ROLLBACK)', @s = 'pending', @s);
SELECT COUNT(*) INTO @n FROM project_member WHERE project_id = 902 AND user_id = 3;
CALL t_check('TH3: user 3 KHÔNG bị thêm vào dự án (không lọt dữ liệu)', @n = 0, CONCAT('số dòng = ', @n));
SELECT filled = slots AND remaining_slots = 0 INTO @b FROM v_position_slots WHERE position_id = 902;
CALL t_check('TH3: filled = slots, remaining_slots = 0', @b, NULL);
CALL t_expect_error('TH3: BR6 trigger chặn INSERT trực tiếp vượt chỗ',
  'INSERT INTO position_assignment (user_id, position_id) VALUES (6, 902)', 'BR6');
CALL t_expect_error('TH3: FR06 nộp đơn vào vị trí đã hết chỗ', 'CALL sp_apply(4, 902, ''muộn'')', 'BR6');

-- (b) ĐỒNG THỜI THẬT — làm thủ công bằng 2 cửa sổ CMD trên dữ liệu mẫu (vị trí 1 còn 1 chỗ,
--     2 đơn pending 5 và 6, owner là user 2). Dựng lại DB bằng 00_run_all.sql trước.
--
--   Cửa sổ 1:  START TRANSACTION;
--              SELECT * FROM positions WHERE id = 1 FOR UPDATE;   -- giữ khóa vị trí
--   Cửa sổ 2:  CALL sp_accept_application(2, 5);                   -- BỊ TREO, chờ khóa
--   Cửa sổ 1:  COMMIT;                                             -- cửa sổ 2 chạy tiếp -> đơn 5 được duyệt
--   Cửa sổ 1:  CALL sp_accept_application(2, 6);                   -- lỗi 'BR6: Vị trí đã hết chỗ'
--
--   Kiểm tra: SELECT * FROM v_position_slots WHERE position_id = 1;  => filled = slots = 2, remaining_slots = 0
--
--   Hoặc chạy tests/test_concurrent_accept.bat: gọi 2 lượt duyệt CÙNG LÚC từ 2 tiến trình,
--   đúng một lượt thành công, lượt còn lại báo BR6.

-- =====================================================================
-- KẾT QUẢ
-- =====================================================================
SELECT id, IF(ok, 'PASS', 'FAIL') AS kq, label, detail FROM t_result ORDER BY id;
SELECT CONCAT('Tổng: ', COUNT(*), ' kiểm tra — PASS = ', SUM(ok), ', FAIL = ', SUM(1 - ok)) AS ket_qua FROM t_result;

DROP PROCEDURE IF EXISTS t_expect_error;
DROP PROCEDURE IF EXISTS t_expect_ok;
DROP PROCEDURE IF EXISTS t_check;
DROP TEMPORARY TABLE IF EXISTS t_result;
