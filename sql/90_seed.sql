-- =====================================================================
-- 90_seed.sql — Dữ liệu mẫu dùng chung cho cả nhóm
-- Quy ước ID cố định (để seed của các gói khớp nhau) — xem CONVENTIONS.md mục 6.
-- Mật khẩu demo của mọi tài khoản: 123456 (đã băm bcrypt, tương thích password_verify của PHP)
-- Thứ tự nạp: A -> B -> C -> D -> E. Mỗi gói chỉ sửa phần của mình.
-- =====================================================================

SET @pw := '$2y$10$zomEGfeW/u8r6SPSy3O7F.FbqOSPYz7Sz4FNaRB4aoqKReQmxzpsm';

-- ---------------------------------------------------------------------
-- [A] users (id 1 = tài khoản hệ thống, 2–11 = người dùng demo)
-- ---------------------------------------------------------------------
INSERT INTO users (id, email, password_hash, full_name, bio, profile_url) VALUES
 (1,  'system@nhom9.local',  @pw, 'Hệ thống',        'Tài khoản dùng cho thay đổi tự động', NULL),
 (2,  'an.nguyen@demo.vn',   @pw, 'Nguyễn Văn An',   'Backend developer, thích Java',        'https://github.com/an-demo'),
 (3,  'binh.tran@demo.vn',   @pw, 'Trần Thị Bình',   'UI/UX designer',                       'https://behance.net/binh-demo'),
 (4,  'cuong.le@demo.vn',    @pw, 'Lê Minh Cường',   'Frontend React',                       NULL),
 (5,  'dung.pham@demo.vn',   @pw, 'Phạm Thu Dung',   'Digital marketing',                    NULL),
 (6,  'em.hoang@demo.vn',    @pw, 'Hoàng Gia Em',    'Nghiên cứu dữ liệu',                   NULL),
 (7,  'giang.vu@demo.vn',    @pw, 'Vũ Hương Giang',  'Fullstack, mới bắt đầu',               NULL),
 (8,  'hai.do@demo.vn',      @pw, 'Đỗ Quang Hải',    'DevOps',                               NULL),
 (9,  'khanh.bui@demo.vn',   @pw, 'Bùi Ngọc Khánh',  'Graphic designer',                     NULL),
 (10, 'lan.dang@demo.vn',    @pw, 'Đặng Phương Lan', 'Content writer',                       NULL),
 (11, 'minh.ngo@demo.vn',    @pw, 'Ngô Đức Minh',    'Data analyst',                         NULL);

-- ---------------------------------------------------------------------
-- [A] skill (id 1–15) — danh mục chuẩn bị trước (FR02)
-- ---------------------------------------------------------------------
INSERT INTO skill (id, name) VALUES
 (1, 'Java'), (2, 'Python'), (3, 'SQL'), (4, 'React'), (5, 'Spring Boot'),
 (6, 'Docker'), (7, 'Figma'), (8, 'UI/UX Design'), (9, 'Photoshop'), (10, 'SEO'),
 (11, 'Content Writing'), (12, 'Facebook Ads'), (13, 'Data Analysis'), (14, 'Machine Learning'), (15, 'Viết báo cáo khoa học');

-- ---------------------------------------------------------------------
-- [B] domain (id 1–4) và skill_domain — mỗi kỹ năng ≥ 1 lĩnh vực (BR4)
-- ---------------------------------------------------------------------
INSERT INTO domain (id, name) VALUES
 (1, 'Công nghệ thông tin'), (2, 'Thiết kế'), (3, 'Marketing'), (4, 'Nghiên cứu');

INSERT INTO skill_domain (skill_id, domain_id) VALUES
 (1,1), (2,1), (2,4), (3,1), (3,4), (4,1), (5,1), (6,1),
 (7,2), (8,1), (8,2), (9,2), (10,3), (11,3), (11,4), (12,3),
 (13,1), (13,3), (13,4), (14,1), (14,4), (15,4);

-- ---------------------------------------------------------------------
-- [A] user_skill — mức 1–5
-- ---------------------------------------------------------------------
INSERT INTO user_skill (user_id, skill_id, level) VALUES
 (2,1,5), (2,3,4), (2,5,4), (2,6,2),
 (3,7,5), (3,8,4), (3,9,3),
 (4,4,4), (4,3,2), (4,8,2),
 (5,10,4), (5,12,5), (5,11,3),
 (6,2,4), (6,13,4), (6,14,3), (6,15,4),
 (7,1,2), (7,4,2), (7,3,2),
 (8,6,5), (8,2,3),
 (9,9,5), (9,7,3),
 (10,11,5), (10,10,2),
 (11,13,5), (11,3,4), (11,2,3);

-- ---------------------------------------------------------------------
-- [B] project (id 1–3) + project_domain
-- TODO(B): tạo 3 dự án bằng procedure sp_create_project (để có owner) HOẶC
--          INSERT trực tiếp project + project_domain + project_member(owner).
--          Gợi ý: P1 'active' (owner 2), P2 'planning' (owner 3), P3 'active' nhưng lâu không hoạt động (owner 6)
-- ---------------------------------------------------------------------
--CALL sp_create_project(2, 'Hệ thống quản lý thư viện',
--     'Xây dựng ứng dụng web quản lý mượn trả sách cho thư viện trường, backend Java Spring Boot, giao diện React.',
--    'https://github.com/nhom9-demo/library', '1,2');

--CALL sp_create_project(3, 'Chiến dịch truyền thông tình nguyện',
--     'Thiết kế bộ nhận diện và chạy quảng cáo cho chiến dịch tình nguyện mùa hè của sinh viên.',
--     NULL, '2,3');

--CALL sp_create_project(6, 'Phân tích dữ liệu khảo sát sinh viên',
--     'Làm sạch, phân tích và dự đoán xu hướng từ dữ liệu khảo sát, viết báo cáo khoa học.',
--     NULL, '1,4');

--UPDATE project SET status = 'active' WHERE id IN (1, 3);

--UPDATE project
--   SET created_at = NOW() - INTERVAL 60 DAY,
--       last_activity_at = NOW() - INTERVAL 40 DAY
-- WHERE id = 3;
-- ---------------------------------------------------------------------
-- [C] positions (id 1–9) + position_skill_requirement + application (id 1–20)
-- TODO(C): mỗi dự án 2–3 vị trí; có 1 vị trí chỉ còn 1 chỗ để demo duyệt đồng thời
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- [D] task (id 1–30) + task_assignment + project_status_history
-- TODO(D): P1 có vài task done để tiến độ khác 0%; P2 chưa có task ("Chưa có dữ liệu")
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- [E] project_member (member thường) + position_assignment + project_handover
-- TODO(E): owner của từng dự án do phần [B] tạo; ở đây thêm member và đảm nhiệm
-- ---------------------------------------------------------------------
