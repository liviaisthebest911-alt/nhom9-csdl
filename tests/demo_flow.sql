-- =====================================================================
-- Luồng demo (README): A -> B, C -> A, C -> C, E -> D -> E
-- Chạy NGAY SAU 00_run_all.sql, từ thư mục gốc repo:
--   mysql -u root nhom9_csdl -t --default-character-set=utf8mb4 -e "source tests/demo_flow.sql"
-- Dữ liệu được COMMIT; muốn demo lại thì dựng lại DB.
-- =====================================================================
SET @hash := '$2y$10$zomEGfeW/u8r6SPSy3O7F.FbqOSPYz7Sz4FNaRB4aoqKReQmxzpsm';

SELECT '1. [A] Đăng ký tài khoản, khai báo kỹ năng' AS buoc;
CALL sp_register_user('demo.sv@demo.vn', @hash, 'Sinh Viên Demo');
SELECT id INTO @me FROM users WHERE email = 'demo.sv@demo.vn';
CALL sp_set_user_skill(@me, 2, 4);    -- Python 4
CALL sp_set_user_skill(@me, 13, 3);   -- Data Analysis 3
CALL sp_set_user_skill(@me, 3, 3);    -- SQL 3
CALL sp_view_profile(@me);

SELECT '2. [B, C] Owner 2 tạo dự án và mở vị trí' AS buoc;
CALL sp_create_project(2, 'Hệ thống đặt lịch phòng lab', 'Mục tiêu: đặt lịch phòng lab online. Cần hỗ trợ: phân tích dữ liệu sử dụng phòng.', NULL, '1,4');
SELECT MAX(id) INTO @p FROM project WHERE creator_id = 2;
CALL sp_create_position(2, @p, 'Phân tích dữ liệu sử dụng', 'Thống kê tần suất dùng phòng', 1);
SELECT MAX(id) INTO @pos FROM positions WHERE project_id = @p;
CALL sp_set_position_requirement(2, @pos, 13, 3);
CALL sp_set_position_requirement(2, @pos, 3, 3);
CALL sp_change_project_status(2, @p, 'active', 'Bắt đầu tuyển');

SELECT '3. [A, C] Xem gợi ý, xem kỹ năng còn thiếu, nộp đơn' AS buoc;
CALL sp_suggest_positions(@me);
CALL sp_position_skill_gap(@me, @pos);
CALL sp_search_positions('dữ liệu', NULL, NULL, 1, 10, 0);
CALL sp_apply(@me, @pos, 'Em có kinh nghiệm phân tích dữ liệu bằng Python.');
SELECT MAX(id) INTO @app FROM application WHERE applicant_id = @me;

SELECT '4. [C, E] Owner xem hồ sơ người nộp và duyệt đơn' AS buoc;
CALL sp_list_position_applications(2, @pos, 'pending');
CALL sp_accept_application(2, @app);
SELECT * FROM v_position_slots WHERE position_id = @pos;
SELECT * FROM v_project_members WHERE project_id = @p;

SELECT '5. [D] Giao và hoàn thành task, xem tiến độ' AS buoc;
CALL sp_create_task(2, @p, 'Thu thập log đặt phòng', 'Lấy dữ liệu 3 tháng gần nhất', CURDATE() + INTERVAL 7 DAY);
SELECT MAX(id) INTO @t1 FROM task WHERE project_id = @p;
CALL sp_create_task(2, @p, 'Vẽ biểu đồ tần suất', 'Theo giờ và theo ngày', CURDATE() + INTERVAL 14 DAY);
CALL sp_assign_task(2, @t1, @me);
CALL sp_update_task_status(@me, @t1, 'in_progress');
CALL sp_update_task_status(@me, @t1, 'done');
CALL sp_project_tasks(@p);
SELECT * FROM v_project_progress WHERE project_id = @p;
CALL sp_stale_projects(14);

SELECT '6. [E] Bàn giao owner cho thành viên mới' AS buoc;
CALL sp_request_handover(2, @p, @me, 'Đã thêm quyền admin trên GitHub cho bạn.');
SELECT MAX(id) INTO @h FROM project_handover WHERE project_id = @p;
CALL sp_respond_handover(@me, @h, 1);
SELECT * FROM v_project_members WHERE project_id = @p;
CALL sp_project_handovers(@p);
CALL sp_project_status_history(@p);
CALL sp_project_detail(@p);
