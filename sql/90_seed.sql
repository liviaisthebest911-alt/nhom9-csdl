-- =====================================================================
-- 90_seed.sql — Dữ liệu mẫu dùng chung cho cả nhóm
-- Quy ước ID cố định (để seed của các gói khớp nhau) — xem CONVENTIONS.md mục 6.
-- Mật khẩu demo của mọi tài khoản: 123456 (đã băm bcrypt, tương thích password_verify của PHP)
-- Thứ tự nạp: A -> B -> C -> D -> E. Mỗi gói chỉ sửa phần của mình.
-- =====================================================================

-- Mọi mốc thời gian tính tương đối so với @now để demo "đình trệ" đúng ở bất kỳ ngày nào.
SET @now := NOW();
SET @pw := '$2y$10$zomEGfeW/u8r6SPSy3O7F.FbqOSPYz7Sz4FNaRB4aoqKReQmxzpsm';

-- ---------------------------------------------------------------------
-- [A] users (id 1 = tài khoản hệ thống, 2–11 = người dùng demo)
-- ---------------------------------------------------------------------
INSERT INTO users (id, email, password_hash, full_name, bio, profile_url) VALUES
 (1,  'system@nhom9.local',  @pw, 'Hệ thống',        'Tài khoản dùng cho thay đổi tự động', NULL),
 (2,  'thaolinh.tran@demo.vn',   @pw, 'Trần Lê Thảo Linh',   'Backend developer, thích Java',        'https://github.com/thaolinh-demo'),
 (3,  'thaolinh.hoang@demo.vn',   @pw, 'Hoàng Thảo Linh',   'UI/UX designer',                       'https://behance.net/thaolinh-hoang-demo'),
 (4,  'nguyet.vu@demo.vn',    @pw, 'Vũ Thị Ánh Nguyệt',   'Frontend React',                       NULL),
 (5,  'gialinh.thai@demo.vn',   @pw, 'Thái Thị Gia Linh',   'Digital marketing',                    NULL),
 (6,  'nhatlinh.tran@demo.vn',    @pw, 'Trần Đậu Nhật Linh',    'Nghiên cứu dữ liệu',                   NULL),
 (7,  'khoi.ngo@demo.vn',     @pw, 'Ngô Minh Khôi',  'Fullstack, mới bắt đầu',               NULL),
 (8,  'thi.le@demo.vn',      @pw, 'Lê Thị Thi',    'DevOps',                               NULL),
 (9,  'ngan.dinh@demo.vn',   @pw, 'Đinh Thảo Ngân',  'Graphic designer',                     NULL),
 (10, 'haerin.kang@demo.vn',    @pw, 'Kang Haerin', 'Content writer',                       NULL),
 (11, 'kang.song@demo.vn',    @pw, 'Song Kang',    'Data analyst',                         NULL);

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
-- [B] project (id 1–3) + project_domain + owner — tạo bằng sp_create_project
--   P1 'active' (owner 2), P2 'planning' (owner 3), P3 'active' nhưng lâu không hoạt động (owner 6)
-- ---------------------------------------------------------------------
CALL sp_create_project(2, 'Hệ thống quản lý thư viện',
    'Xây dựng ứng dụng web quản lý mượn trả sách cho thư viện trường, backend Java Spring Boot, giao diện React.',
   'https://github.com/nhom9-demo/library', '1,2');

CALL sp_create_project(3, 'Chiến dịch truyền thông tình nguyện',
    'Thiết kế bộ nhận diện và chạy quảng cáo cho chiến dịch tình nguyện mùa hè của sinh viên.',
    NULL, '2,3');

CALL sp_create_project(6, 'Phân tích dữ liệu khảo sát sinh viên',
    'Làm sạch, phân tích và dự đoán xu hướng từ dữ liệu khảo sát, viết báo cáo khoa học.',
    NULL, '1,4');

-- Lùi mốc thời gian cho giống dữ liệu thật (sp_create_project ghi NOW()).
-- P1, P3 chuyển sang active; lịch sử chuyển trạng thái do phần [D] ghi bên dưới.
UPDATE project SET status = 'active',   created_at = @now - INTERVAL 40 DAY, last_activity_at = @now - INTERVAL 40 DAY WHERE id = 1;
UPDATE project SET                      created_at = @now - INTERVAL 5 DAY,  last_activity_at = @now - INTERVAL 5 DAY  WHERE id = 2;
UPDATE project SET status = 'active',   created_at = @now - INTERVAL 60 DAY, last_activity_at = @now - INTERVAL 40 DAY WHERE id = 3;
UPDATE project_member pm JOIN project p ON p.id = pm.project_id
   SET pm.joined_at = p.created_at
 WHERE pm.role = 'owner';

-- ---------------------------------------------------------------------
-- [C] positions (id 1–9) + position_skill_requirement
--   Vị trí 1 (Backend, 2 chỗ) đang có 1 người -> còn đúng 1 chỗ, có 2 đơn pending (đơn 5, 6)
--   để demo duyệt đồng thời. Vị trí 3 đã đủ người và đã đóng.
--   Vị trí 9 không có yêu cầu kỹ năng ("Chưa có tiêu chí đánh giá").
-- ---------------------------------------------------------------------
INSERT INTO positions (id, project_id, title, description, slots, status, created_at, closed_at) VALUES
 (1, 1, 'Lập trình viên Backend Java',   'Phát triển REST API mượn trả sách bằng Spring Boot.',   2, 'open',   @now - INTERVAL 39 DAY, NULL),
 (2, 1, 'Lập trình viên Frontend React', 'Xây dựng giao diện tìm kiếm và mượn sách.',             1, 'open',   @now - INTERVAL 39 DAY, NULL),
 (3, 1, 'Thiết kế UI/UX',                'Thiết kế wireframe và giao diện trên Figma.',           1, 'closed', @now - INTERVAL 39 DAY, @now - INTERVAL 19 DAY),
 (4, 2, 'Biên tập viên nội dung',        'Viết bài truyền thông, kịch bản video ngắn.',           2, 'open',   @now - INTERVAL 5 DAY,  NULL),
 (5, 2, 'Thiết kế ấn phẩm',              'Thiết kế poster, banner cho chiến dịch.',               1, 'open',   @now - INTERVAL 5 DAY,  NULL),
 (6, 2, 'Chạy quảng cáo Facebook',       'Lên ngân sách và tối ưu quảng cáo Facebook.',           1, 'open',   @now - INTERVAL 5 DAY,  NULL),
 (7, 3, 'Chuyên viên phân tích dữ liệu', 'Làm sạch, phân tích và trực quan hóa dữ liệu khảo sát.', 2, 'open',   @now - INTERVAL 59 DAY, NULL),
 (8, 3, 'Kỹ sư học máy',                 'Xây dựng mô hình dự đoán xu hướng từ dữ liệu khảo sát.', 1, 'open',   @now - INTERVAL 59 DAY, NULL),
 (9, 3, 'Cộng tác viên tổng hợp tài liệu', 'Tìm và tóm tắt các bài báo liên quan.',               1, 'open',   @now - INTERVAL 59 DAY, NULL);

INSERT INTO position_skill_requirement (position_id, skill_id, min_level) VALUES
 (1,1,3), (1,3,3), (1,5,3),
 (2,4,3),
 (3,7,3), (3,8,3),
 (4,11,3), (4,10,2),
 (5,9,3),
 (6,12,3),
 (7,13,3), (7,3,3), (7,2,2),
 (8,14,3), (8,2,3);
-- vị trí 9: cố ý không có yêu cầu kỹ năng

-- ---------------------------------------------------------------------
-- [E] project_member (member thường) + position_assignment + project_handover
--   Owner của từng dự án do phần [B] tạo. Thành viên dưới đây khớp với các đơn
--   'accepted' ở phần [C] (người được duyệt thì vào dự án và đảm nhiệm vị trí).
--   Nạp TRƯỚC task_assignment vì trigger BR7 cần thành viên đang hoạt động.
-- ---------------------------------------------------------------------
INSERT INTO project_member (project_id, user_id, role, joined_at, left_at) VALUES
 (1, 9,  'member', @now - INTERVAL 37 DAY, @now - INTERVAL 25 DAY),   -- Thảo Ngân: đã rời dự án
 (1, 4,  'member', @now - INTERVAL 34 DAY, NULL),                     -- Ánh Nguyệt: đơn 1
 (1, 8,  'member', @now - INTERVAL 29 DAY, NULL),                     -- Thi: đơn 2
 (1, 3,  'member', @now - INTERVAL 19 DAY, NULL),                     -- Hoàng Thảo Linh: đơn 4 (member ở P1, owner ở P2)
 (2, 10, 'member', @now - INTERVAL 3 DAY,  NULL),                     -- Haerin: đơn 8
 (2, 5,  'member', @now - INTERVAL 4 DAY,  NULL),                     -- Gia Linh: được mời vào, sắp nhận bàn giao
 (3, 11, 'member', @now - INTERVAL 50 DAY, NULL);                     -- Song Kang

-- Lượt đã kết thúc nạp trước để không chiếm chỗ của vị trí 3 (1 chỗ)
INSERT INTO position_assignment (user_id, position_id, started_at, ended_at) VALUES
 (9,  3, @now - INTERVAL 37 DAY, @now - INTERVAL 25 DAY);
INSERT INTO position_assignment (user_id, position_id, started_at, ended_at) VALUES
 (4,  2, @now - INTERVAL 34 DAY, NULL),
 (8,  1, @now - INTERVAL 29 DAY, NULL),
 (3,  3, @now - INTERVAL 19 DAY, NULL),
 (10, 4, @now - INTERVAL 3 DAY,  NULL);

INSERT INTO project_handover (project_id, from_user_id, to_user_id, requested_at, status, note) VALUES
 (2, 3, 5, @now - INTERVAL 1 DAY, 'pending', 'Bàn giao kế hoạch truyền thông cho Gia Linh.');

-- ---------------------------------------------------------------------
-- [C] application (id 1–20) — khớp với thành viên / đảm nhiệm ở phần [E]
-- ---------------------------------------------------------------------
INSERT INTO application (id, position_id, applicant_id, processed_by, message, status, applied_at, decided_at) VALUES
 (1,  2, 4,  2,    'Mình làm React 2 năm, đã có sản phẩm cá nhân.',      'accepted',  @now - INTERVAL 36 DAY, @now - INTERVAL 34 DAY),
 (2,  1, 8,  2,    'Mình làm backend và DevOps, quen Docker.',            'accepted',  @now - INTERVAL 31 DAY, @now - INTERVAL 29 DAY),
 (3,  3, 9,  2,    'Mình thiết kế đồ họa, muốn thử UI/UX.',               'accepted',  @now - INTERVAL 38 DAY, @now - INTERVAL 37 DAY),
 (4,  3, 3,  2,    'Mình có 3 năm kinh nghiệm Figma.',                    'accepted',  @now - INTERVAL 21 DAY, @now - INTERVAL 19 DAY),
 (5,  1, 7,  NULL, 'Mình mới học Java, rất muốn tham gia.',               'pending',   @now - INTERVAL 2 DAY,  NULL),
 (6,  1, 11, NULL, 'Mình mạnh SQL, có thể hỗ trợ phần dữ liệu.',          'pending',   @now - INTERVAL 1 DAY,  NULL),
 (7,  2, 7,  2,    'Mình biết React cơ bản.',                             'rejected',  @now - INTERVAL 37 DAY, @now - INTERVAL 35 DAY),
 (8,  4, 10, 3,    'Mình là content writer.',                             'accepted',  @now - INTERVAL 4 DAY,  @now - INTERVAL 3 DAY),
 (9,  6, 5,  NULL, 'Mình chạy quảng cáo Facebook cho 3 shop online.',     'pending',   @now - INTERVAL 2 DAY,  NULL),
 (10, 5, 9,  NULL, 'Mình dùng Photoshop thành thạo.',                     'pending',   @now - INTERVAL 1 DAY,  NULL),
 (11, 4, 4,  NULL, 'Mình muốn thử viết nội dung.',                        'withdrawn', @now - INTERVAL 4 DAY,  NULL),
 (12, 8, 2,  6,    'Mình muốn học thêm về ML.',                           'rejected',  @now - INTERVAL 45 DAY, @now - INTERVAL 44 DAY),
 (13, 4, 5,  NULL, 'Mình viết content và làm SEO.',                       'pending',   @now - INTERVAL 1 DAY,  NULL);

-- ---------------------------------------------------------------------
-- [D] task (id 1–30) + task_assignment + project_status_history
--   P1: 4 task, 1 done -> 25 %. P2: chưa có task ("Chưa có dữ liệu").
--   P3: không có task, lần hoạt động cuối cách đây 40 ngày -> đình trệ (FR11).
--   trg_task_ai chỉ đẩy last_activity_at lên tới task.created_at mới nhất, nên mốc cũ vẫn giữ được.
-- ---------------------------------------------------------------------
INSERT INTO task (id, project_id, title, description, status, due_date, created_at, updated_at, completed_at) VALUES
 (1, 1, 'Thiết kế CSDL',      'Vẽ ERD và tạo bảng',     'done',        NULL,                         @now - INTERVAL 38 DAY, @now - INTERVAL 30 DAY, @now - INTERVAL 30 DAY),
 (2, 1, 'API mượn trả sách',  'Viết endpoint mượn/trả', 'in_progress', DATE(@now + INTERVAL 5 DAY),  @now - INTERVAL 28 DAY, @now - INTERVAL 3 DAY,  NULL),
 (3, 1, 'Giao diện tìm sách', 'Trang tìm kiếm',         'todo',        DATE(@now + INTERVAL 10 DAY), @now - INTERVAL 20 DAY, @now - INTERVAL 20 DAY, NULL),
 (4, 1, 'Viết tài liệu',      'README và hướng dẫn',    'todo',        NULL,                         @now - INTERVAL 2 DAY,  @now - INTERVAL 2 DAY,  NULL);

-- [D] task_assignment: đặt SAU phần [E] vì trigger BR7 cần project_member
INSERT INTO task_assignment (task_id, user_id, assigned_at, unassigned_at) VALUES
 (1, 2, @now - INTERVAL 38 DAY, NULL),
 (2, 2, @now - INTERVAL 28 DAY, NULL),
 (2, 8, @now - INTERVAL 27 DAY, NULL),
 (3, 4, @now - INTERVAL 20 DAY, NULL);

-- [D] lịch sử: phần [B] đổi P1, P3 sang active bằng UPDATE trực tiếp nên ghi bù ở đây
INSERT INTO project_status_history (project_id, changed_by, old_status, new_status, changed_at, note) VALUES
 (1, 2, 'planning', 'active', @now - INTERVAL 30 DAY, 'Bắt đầu dự án'),
 (3, 6, 'planning', 'active', @now - INTERVAL 59 DAY, 'Bắt đầu dự án');
