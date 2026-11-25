-- =====================================================================
-- Kiểm thử ràng buộc ở mức SCHEMA (CHECK, UNIQUE, cột sinh) — chạy được ngay
-- Chạy SAU 00_run_all.sql, từ thư mục gốc repo, PHẢI có --force:
--   mysql -u root nhom9_csdl --force --default-character-set=utf8mb4 -e "source tests/test_schema_constraints.sql"
-- Kết quả đúng: mỗi câu "[PHẢI LỖI]" in ra ERROR, mỗi câu "[PHẢI ĐƯỢC]" chạy êm.
-- Toàn bộ dữ liệu thử bị ROLLBACK ở cuối file, không ảnh hưởng seed.
-- =====================================================================
START TRANSACTION;

-- Dữ liệu nền: 1 dự án (id 900), 1 vị trí (id 900), 1 task (id 900)
INSERT INTO project (id, creator_id, title, description) VALUES (900, 2, 'Dự án test', 'test');
INSERT INTO positions (id, project_id, title, description, slots) VALUES (900, 900, 'Backend', 'test', 1);
INSERT INTO task (id, project_id, title, description) VALUES (900, 900, 'Task test', 'test');

SELECT '[PHẢI LỖI] BR8: level ngoài 1..5' AS test;
INSERT INTO user_skill (user_id, skill_id, level) VALUES (2, 2, 6);

SELECT '[PHẢI LỖI] BR5: slots = 0' AS test;
INSERT INTO positions (project_id, title, description, slots) VALUES (900, 'X', 'x', 0);

SELECT '[PHẢI LỖI] Trạng thái dự án không hợp lệ' AS test;
UPDATE project SET status = 'deleted' WHERE id = 900;

SELECT '[PHẢI LỖI] Vị trí closed nhưng thiếu closed_at' AS test;
UPDATE positions SET status = 'closed' WHERE id = 900;

SELECT '[PHẢI LỖI] Task done nhưng thiếu completed_at' AS test;
UPDATE task SET status = 'done' WHERE id = 900;

SELECT '[PHẢI ĐƯỢC] Đơn pending đầu tiên' AS test;
INSERT INTO application (position_id, applicant_id, message) VALUES (900, 4, 'Lần 1');

SELECT '[PHẢI LỖI] FR06: đơn pending thứ hai cùng người, cùng vị trí' AS test;
INSERT INTO application (position_id, applicant_id, message) VALUES (900, 4, 'Lần 2');

SELECT '[PHẢI LỖI] Đơn accepted nhưng thiếu processed_by/decided_at' AS test;
UPDATE application SET status = 'accepted' WHERE position_id = 900 AND applicant_id = 4;

SELECT '[PHẢI ĐƯỢC] Rút đơn, rồi nộp đơn mới (ứng tuyển lại)' AS test;
UPDATE application SET status = 'withdrawn' WHERE position_id = 900 AND applicant_id = 4;
INSERT INTO application (position_id, applicant_id, message) VALUES (900, 4, 'Lần 3');

SELECT '[PHẢI ĐƯỢC] Owner đầu tiên của dự án' AS test;
INSERT INTO project_member (project_id, user_id, role) VALUES (900, 2, 'owner');

SELECT '[PHẢI LỖI] BR2: owner đang hoạt động thứ hai' AS test;
INSERT INTO project_member (project_id, user_id, role) VALUES (900, 3, 'owner');

SELECT '[PHẢI ĐƯỢC] Đổi owner đúng thứ tự: hạ owner cũ trước, nâng owner mới sau' AS test;
INSERT INTO project_member (project_id, user_id, role) VALUES (900, 3, 'member');
UPDATE project_member SET role = 'member' WHERE project_id = 900 AND user_id = 2;
UPDATE project_member SET role = 'owner'  WHERE project_id = 900 AND user_id = 3;

SELECT '[PHẢI LỖI] BR14: left_at trước joined_at' AS test;
UPDATE project_member SET left_at = '2000-01-01' WHERE project_id = 900 AND user_id = 2;

SELECT '[PHẢI LỖI] BR10: bàn giao cho chính mình' AS test;
INSERT INTO project_handover (project_id, from_user_id, to_user_id) VALUES (900, 3, 3);

SELECT '[PHẢI ĐƯỢC] Yêu cầu bàn giao pending đầu tiên' AS test;
INSERT INTO project_handover (project_id, from_user_id, to_user_id) VALUES (900, 3, 2);

SELECT '[PHẢI LỖI] FR12: yêu cầu bàn giao pending thứ hai cùng dự án' AS test;
INSERT INTO project_handover (project_id, from_user_id, to_user_id) VALUES (900, 3, 4);

SELECT '[PHẢI LỖI] BR12: xóa người dùng đang được tham chiếu' AS test;
DELETE FROM users WHERE id = 2;

ROLLBACK;
SELECT 'Xong. Đối chiếu: 12 ERROR cho các câu [PHẢI LỖI], 0 ERROR cho [PHẢI ĐƯỢC].' AS ket_qua;
