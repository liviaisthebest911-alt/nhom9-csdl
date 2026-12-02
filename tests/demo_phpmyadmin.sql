-- =====================================================================
-- KỊCH BẢN DEMO TRÊN phpMyAdmin (luồng A -> B, C -> A, C -> C, E -> D -> E)
--
-- CÁCH CHẠY
--   * Bấm vào database nhom9_csdl ở cột trái, mở tab "SQL".
--   * Dán TỪNG KHỐI (một câu lệnh), bấm "Thực hiện", nói phần "Nói" cho thầy/cô.
--     Mỗi khối chỉ có MỘT câu lệnh trả kết quả nên không bị lỗi #2014.
--   * Không dùng biến @...: các id được tra bằng email / tên dự án / tên vị trí.
--   * Khối có dấu [LỖI CỐ Ý] sẽ báo lỗi đỏ (#1644) — đó là kết quả mong muốn:
--     CSDL tự chặn thao tác vi phạm quy tắc nghiệp vụ.
--
-- CHẠY LẠI ĐƯỢC KHÔNG?
--   Khối 1 dùng email demo.gv@demo.vn. Nếu đã chạy kịch bản này một lần,
--   dựng lại DB bằng sql/00_run_all.sql (khuyên dùng trước buổi trình bày),
--   hoặc thay demo.gv@demo.vn bằng email mới ở TẤT CẢ các khối (Ctrl+H).
-- =====================================================================


-- ===== KHỐI 1 — [A] Đăng ký tài khoản =====
-- Nói: "Sinh viên đăng ký tài khoản; mật khẩu đã được băm ở tầng ứng dụng, CSDL chỉ lưu chuỗi băm."
CALL sp_register_user('demo.gv@demo.vn', '$2y$10$zomEGfeW/u8r6SPSy3O7F.FbqOSPYz7Sz4FNaRB4aoqKReQmxzpsm', 'Sinh Viên Trình Bày');

-- ===== KHỐI 2 — [A] Khai báo kỹ năng: Python mức 4 =====
-- Nói: "Người dùng tự khai báo kỹ năng kèm mức độ từ 1 đến 5."
CALL sp_set_user_skill((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), 2, 4);

-- ===== KHỐI 3 — [A] Khai báo kỹ năng: Data Analysis mức 3 =====
-- Nói: "Khai báo thêm kỹ năng phân tích dữ liệu."
CALL sp_set_user_skill((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), 13, 3);

-- ===== KHỐI 4 — [A] Khai báo kỹ năng: SQL mức 3 =====
-- Nói: "Và kỹ năng SQL; mỗi cặp người dùng – kỹ năng chỉ lưu một dòng."
CALL sp_set_user_skill((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), 3, 3);

-- ===== KHỐI 5 — [A] Xem hồ sơ =====
-- Nói: "Hồ sơ hiển thị thông tin cá nhân; kỹ năng nằm trong bảng user_skill."
CALL sp_view_profile((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'));


-- ===== KHỐI 6 — [B] Owner (user 2, Trần Lê Thảo Linh) tạo dự án =====
-- Nói: "Tạo dự án bắt buộc có ít nhất một lĩnh vực (BR4); người tạo tự động thành owner."
CALL sp_create_project(2, 'Đặt lịch phòng lab (demo trình bày)', 'Mục tiêu: đặt lịch phòng lab online. Cần hỗ trợ: phân tích dữ liệu sử dụng phòng.', NULL, '1,4');

-- ===== KHỐI 7 — [C] Mở vị trí tuyển 1 người =====
-- Nói: "Owner mở vị trí 'Phân tích dữ liệu sử dụng', số chỗ là 1."
CALL sp_create_position(2, (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'), 'Phân tích dữ liệu sử dụng', 'Thống kê tần suất dùng phòng', 1);

-- ===== KHỐI 8 — [C] Yêu cầu kỹ năng: Data Analysis ≥ 3 =====
-- Nói: "Mỗi vị trí có tiêu chí kỹ năng tối thiểu để hệ thống gợi ý và đánh giá."
CALL sp_set_position_requirement(2, (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng'), 13, 3);

-- ===== KHỐI 9 — [C] Yêu cầu kỹ năng: SQL ≥ 3 =====
-- Nói: "Thêm yêu cầu SQL mức 3."
CALL sp_set_position_requirement(2, (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng'), 3, 3);

-- ===== KHỐI 10 — [B] Chuyển dự án sang 'active' =====
-- Nói: "Đổi trạng thái dự án; mỗi lần đổi được ghi vào lịch sử trạng thái."
CALL sp_change_project_status(2, (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'), 'active', 'Bắt đầu tuyển');


-- ===== KHỐI 11 — [A] Gợi ý vị trí phù hợp =====
-- Nói: "Hệ thống so khớp kỹ năng của sinh viên với yêu cầu các vị trí đang mở để gợi ý."
CALL sp_suggest_positions((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'));

-- ===== KHỐI 12 — [A] Xem kỹ năng còn thiếu cho vị trí =====
-- Nói: "Trước khi nộp, sinh viên xem mình đạt / thiếu kỹ năng nào."
CALL sp_position_skill_gap((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng'));

-- ===== KHỐI 13 — [C] Tìm vị trí theo từ khóa =====
-- Nói: "Tìm kiếm vị trí còn chỗ theo từ khóa 'dữ liệu'."
CALL sp_search_positions('dữ liệu', NULL, NULL, 1, 10, 0);

-- ===== KHỐI 14 — [C] Nộp đơn ứng tuyển =====
-- Nói: "Sinh viên nộp đơn; đơn ở trạng thái pending chờ owner xử lý."
CALL sp_apply((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng'), 'Em có kinh nghiệm phân tích dữ liệu bằng Python.');


-- ===== KHỐI 15 — [C] Owner xem danh sách đơn đang chờ =====
-- Nói: "Chỉ owner của dự án mới xem được danh sách đơn của vị trí."
CALL sp_list_position_applications(2, (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng'), 'pending');

-- ===== KHỐI 16 — [E] Owner duyệt đơn =====
-- Nói: "Duyệt đơn trong một transaction: đơn accepted, sinh viên thành thành viên và nhận vị trí."
CALL sp_accept_application(2, (SELECT MAX(id) FROM application WHERE applicant_id = (SELECT id FROM users WHERE email = 'demo.gv@demo.vn')));

-- ===== KHỐI 17 — Kiểm tra số chỗ của vị trí =====
-- Nói: "Vị trí cần 1 người, đã có 1 người, còn 0 chỗ."
SELECT * FROM v_position_slots WHERE position_id = (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng');

-- ===== KHỐI 18 — [LỖI CỐ Ý] Người khác nộp vào vị trí đã đủ người =====
-- Nói: "Thử cho user 5 nộp đơn vào vị trí đã đủ: CSDL chặn lại (BR6), không có đơn nào được tạo."
CALL sp_apply(5, (SELECT MAX(po.id) FROM positions po JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND po.title = 'Phân tích dữ liệu sử dụng'), 'Em cũng muốn tham gia.');

-- ===== KHỐI 19 — Danh sách thành viên dự án =====
-- Nói: "Dự án giờ có owner và một member mới."
SELECT * FROM v_project_members WHERE project_id = (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)');


-- ===== KHỐI 20 — [D] Owner tạo task 1 =====
-- Nói: "Owner tạo công việc có hạn chót 7 ngày."
CALL sp_create_task(2, (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'), 'Thu thập log đặt phòng', 'Lấy dữ liệu 3 tháng gần nhất', CURDATE() + INTERVAL 7 DAY);

-- ===== KHỐI 21 — [D] Owner tạo task 2 =====
-- Nói: "Tạo thêm một công việc để thấy tiến độ là phần trăm."
CALL sp_create_task(2, (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'), 'Vẽ biểu đồ tần suất', 'Theo giờ và theo ngày', CURDATE() + INTERVAL 14 DAY);

-- ===== KHỐI 22 — [LỖI CỐ Ý] Người không phải owner tạo task =====
-- Nói: "User 5 không phải owner nên không được tạo công việc (BR9)."
CALL sp_create_task(5, (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'), 'Task trái phép', 'Không được phép', CURDATE() + INTERVAL 3 DAY);

-- ===== KHỐI 23 — [LỖI CỐ Ý] Giao việc cho người ngoài dự án =====
-- Nói: "Chỉ giao việc cho thành viên đang hoạt động của dự án (BR7); user 5 không phải thành viên."
CALL sp_assign_task(2, (SELECT MAX(t.id) FROM task t JOIN project p ON p.id = t.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND t.title = 'Thu thập log đặt phòng'), 5);

-- ===== KHỐI 24 — [D] Giao task 1 cho thành viên mới =====
-- Nói: "Giao đúng cho thành viên thì thành công."
CALL sp_assign_task(2, (SELECT MAX(t.id) FROM task t JOIN project p ON p.id = t.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND t.title = 'Thu thập log đặt phòng'), (SELECT id FROM users WHERE email = 'demo.gv@demo.vn'));

-- ===== KHỐI 25 — [D] Thành viên chuyển task sang in_progress =====
-- Nói: "Người được giao tự cập nhật trạng thái công việc."
CALL sp_update_task_status((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), (SELECT MAX(t.id) FROM task t JOIN project p ON p.id = t.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND t.title = 'Thu thập log đặt phòng'), 'in_progress');

-- ===== KHỐI 26 — [D] Thành viên hoàn thành task =====
-- Nói: "Chuyển sang done thì trigger ghi thời điểm hoàn thành và cập nhật hoạt động dự án."
CALL sp_update_task_status((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), (SELECT MAX(t.id) FROM task t JOIN project p ON p.id = t.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)' AND t.title = 'Thu thập log đặt phòng'), 'done');

-- ===== KHỐI 27 — [D] Danh sách task của dự án =====
-- Nói: "Xem các công việc, người được giao và trạng thái."
CALL sp_project_tasks((SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'));

-- ===== KHỐI 28 — [D] Tiến độ dự án =====
-- Nói: "Tiến độ = số task done / tổng số task, tính sẵn bằng view."
SELECT * FROM v_project_progress WHERE project_id = (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)');

-- ===== KHỐI 29 — [D] Dự án đình trệ quá 14 ngày =====
-- Nói: "Phát hiện dự án đang chạy mà 14 ngày không có hoạt động (dữ liệu mẫu có sẵn dự án như vậy)."
CALL sp_stale_projects(14);


-- ===== KHỐI 30 — [E] Owner đề nghị bàn giao quyền owner =====
-- Nói: "Owner đề nghị chuyển quyền cho thành viên mới; đề nghị chờ người nhận đồng ý."
CALL sp_request_handover(2, (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'), (SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), 'Đã thêm quyền admin trên GitHub cho bạn.');

-- ===== KHỐI 31 — [E] Người nhận chấp nhận bàn giao =====
-- Nói: "Người nhận đồng ý: vai trò hai người đổi cho nhau trong cùng một transaction."
CALL sp_respond_handover((SELECT id FROM users WHERE email = 'demo.gv@demo.vn'), (SELECT MAX(h.id) FROM project_handover h JOIN project p ON p.id = h.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)'), 1);


-- ===== KHỐI 32 — KIỂM TRA: thành viên sau bàn giao =====
-- Nói: "Sinh viên giờ là owner, người tạo cũ trở thành member."
SELECT * FROM v_project_members WHERE project_id = (SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)');

-- ===== KHỐI 33 — KIỂM TRA: lịch sử bàn giao =====
-- Nói: "Mọi lần bàn giao đều được lưu lại."
CALL sp_project_handovers((SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'));

-- ===== KHỐI 34 — KIỂM TRA: lịch sử trạng thái dự án =====
-- Nói: "Lịch sử đổi trạng thái planning -> active do trigger/procedure ghi lại."
CALL sp_project_status_history((SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'));

-- ===== KHỐI 35 — KIỂM TRA: đơn ứng tuyển của dự án =====
-- Nói: "Chỉ có một đơn và đã accepted; đơn của user 5 ở khối 18 không hề được tạo."
SELECT a.id, u.email, a.status, a.applied_at, a.decided_at FROM application a JOIN users u ON u.id = a.applicant_id JOIN positions po ON po.id = a.position_id JOIN project p ON p.id = po.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)';

-- ===== KHỐI 36 — KIỂM TRA: task của dự án =====
-- Nói: "Không có 'Task trái phép' từ khối 22 — thao tác vi phạm không để lại dữ liệu."
SELECT t.id, t.title, t.status, t.due_date, t.completed_at FROM task t JOIN project p ON p.id = t.project_id WHERE p.title = 'Đặt lịch phòng lab (demo trình bày)';

-- ===== KHỐI 37 — KIỂM TRA: chi tiết dự án =====
-- Nói: "Tổng hợp: dự án, owner hiện tại, lĩnh vực, vị trí, tiến độ."
CALL sp_project_detail((SELECT MAX(id) FROM project WHERE title = 'Đặt lịch phòng lab (demo trình bày)'));
