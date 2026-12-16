-- =====================================================================
-- 95_demo_data.sql — Dữ liệu demo BỔ SUNG cho bản web (nạp SAU 90_seed.sql)
-- Chỉ THÊM dòng mới với ID nằm ngoài dải của 90_seed.sql; với seed gốc chỉ lùi users.created_at
-- (ngày đăng ký, để hồ sơ hiển thị tự nhiên). tests/ (dựa trên ID 1–11 và ID ≥ 900) vẫn chạy đúng.
--   users 12–24 · skill 16–26 · domain 5–7 · project 4–11 · positions 10–28
--   application 14–44 · task 5–33
-- Thứ tự giống 90_seed.sql: A -> B -> C -> E -> D (trigger BR7 cần thành viên trước khi giao việc).
-- Mật khẩu mọi tài khoản: 123456.
-- =====================================================================

SET @now := NOW();
SET @pw := '$2y$10$zomEGfeW/u8r6SPSy3O7F.FbqOSPYz7Sz4FNaRB4aoqKReQmxzpsm';

-- Ngày đăng ký của người dùng seed gốc: trước khi họ tạo / tham gia dự án
UPDATE users SET created_at = @now - INTERVAL (110 - id * 2) DAY WHERE id BETWEEN 1 AND 11;

-- ---------------------------------------------------------------------
-- [A] users 12–24
-- ---------------------------------------------------------------------
INSERT INTO users (id, email, password_hash, full_name, bio, profile_url, created_at) VALUES
 (12, 'danielle.marsh@demo.vn', @pw, 'Danielle June Marsh',  'Lập trình viên mobile, yêu thích Flutter và thiết kế tối giản.', 'https://github.com/danielle-demo',   @now - INTERVAL 70 DAY),
 (13, 'kien.phan@demo.vn',  @pw, 'Phan Trung Kiên',  'Backend Node.js, đang xây ứng dụng tìm phòng trọ cho sinh viên.', 'https://github.com/kien-demo', @now - INTERVAL 68 DAY),
 (14, 'linh.vo@demo.vn',    @pw, 'Võ Khánh Linh',    'Quay dựng video, kể chuyện bằng hình ảnh.',                      NULL,                            @now - INTERVAL 95 DAY),
 (15, 'nam.ly@demo.vn',     @pw, 'Lý Hoàng Nam',     'Thống kê ứng dụng, R và Python.',                                NULL,                            @now - INTERVAL 60 DAY),
 (16, 'oanh.mai@demo.vn',   @pw, 'Mai Kim Oanh',     'Quản lý dự án giáo dục cộng đồng.',                              'https://linkedin.com/in/oanh-demo', @now - INTERVAL 66 DAY),
 (17, 'phuc.ha@demo.vn',    @pw, 'Hà Gia Phúc',      'Nghiên cứu môi trường đô thị, GIS.',                             NULL,                            @now - INTERVAL 20 DAY),
 (18, 'quynh.to@demo.vn',   @pw, 'Tô Diễm Quỳnh',    'Họa sĩ minh họa, nhận diện thương hiệu.',                        'https://behance.net/quynh-demo', @now - INTERVAL 92 DAY),
 (19, 'son.duong@demo.vn',  @pw, 'Dương Thái Sơn',   'Data engineer: Python, SQL, Docker.',                            'https://github.com/son-demo',   @now - INTERVAL 80 DAY),
 (20, 'trang.luu@demo.vn',  @pw, 'Lưu Huyền Trang',  'Gia sư tiếng Anh, IELTS 8.0.',                                   NULL,                            @now - INTERVAL 45 DAY),
 (21, 'tuan.cao@demo.vn',   @pw, 'Cao Anh Tuấn',     'Fullstack React + Node.js.',                                     'https://github.com/tuan-demo',  @now - INTERVAL 40 DAY),
 (22, 'uyen.lam@demo.vn',   @pw, 'Lâm Tú Uyên',      'Marketing nội dung và SEO.',                                     NULL,                            @now - INTERVAL 15 DAY),
 (23, 'vy.trieu@demo.vn',   @pw, 'Triệu Tường Vy',   'UI/UX junior, đang xây portfolio.',                              NULL,                            @now - INTERVAL 35 DAY),
 (24, 'tinh.tran@demo.vn',  @pw, 'Trần Cẩm Tình',    'Nghệ sĩ đàn bầu, yêu dân ca và thích phối khí đương đại.',       'https://youtube.com/@camtinh-danbau-demo', @now - INTERVAL 30 DAY);

-- ---------------------------------------------------------------------
-- [A] skill 16–23 · [B] domain 5–6, skill_domain (mỗi kỹ năng ≥ 1 lĩnh vực)
-- ---------------------------------------------------------------------
INSERT INTO skill (id, name) VALUES
 (16, 'Node.js'), (17, 'Flutter'), (18, 'Dựng video'), (19, 'Thống kê (R)'),
 (20, 'Quản lý dự án'), (21, 'Thuyết trình'), (22, 'Tiếng Anh'), (23, 'Illustrator'),
 (24, 'Đàn bầu'), (25, 'Hòa âm phối khí'), (26, 'Thu âm & mix nhạc');

INSERT INTO domain (id, name) VALUES (5, 'Giáo dục'), (6, 'Môi trường'), (7, 'Âm nhạc');

INSERT INTO skill_domain (skill_id, domain_id) VALUES
 (16,1), (17,1), (18,2), (18,3), (19,4), (20,1), (20,3), (21,3), (21,5), (22,5), (23,2),
 (13,6), (15,6),
 (24,7), (25,7), (26,7);

-- ---------------------------------------------------------------------
-- [A] user_skill
-- ---------------------------------------------------------------------
INSERT INTO user_skill (user_id, skill_id, level) VALUES
 (12,17,5), (12,4,3), (12,7,3),
 (13,16,5), (13,3,4), (13,6,3), (13,20,3),
 (14,18,5), (14,11,4), (14,21,3),
 (15,19,5), (15,2,4), (15,13,4), (15,15,3),
 (16,20,5), (16,21,4), (16,22,4), (16,11,3),
 (17,13,3), (17,15,4), (17,2,2), (17,21,3),
 (18,23,5), (18,9,4), (18,7,3),
 (19,2,5), (19,3,5), (19,6,4), (19,14,3),
 (20,22,5), (20,11,4), (20,21,4),
 (21,4,4), (21,16,4), (21,3,3), (21,8,2),
 (22,10,4), (22,11,4), (22,12,3), (22,22,3),
 (23,8,3), (23,7,3), (23,23,2),
 -- người dùng cũ khai thêm kỹ năng mới
 (2,16,2), (4,16,2), (6,19,3), (10,22,3),
 (24,24,5), (24,25,4), (24,21,3), (21,26,3);

-- ---------------------------------------------------------------------
-- [B] project 4–10 — tạo bằng sp_create_project (owner + lĩnh vực đúng luật), rồi lùi mốc thời gian
-- ---------------------------------------------------------------------
CALL sp_create_project(13, 'Ứng dụng tìm phòng trọ sinh viên',
    'Ứng dụng di động giúp sinh viên tìm phòng trọ gần trường: lọc theo giá, khu vực, đánh giá của người thuê trước. Backend Node.js, app Flutter.',
    'https://github.com/nhom9-demo/phong-tro', '1,2');
CALL sp_create_project(16, 'Nền tảng học tiếng Anh cho học sinh vùng cao',
    'Xây dựng kho bài học tiếng Anh miễn phí, có phát âm mẫu và bảng xếp hạng luyện tập, phục vụ học sinh THCS ở các tỉnh miền núi.',
    'https://github.com/nhom9-demo/english-highland', '1,5');
CALL sp_create_project(17, 'Bản đồ điểm thu gom rác tái chế Hà Nội',
    'Thu thập vị trí các điểm thu gom pin, nhựa, giấy và hiển thị trên bản đồ mở. Kết hợp phân tích dữ liệu không gian và truyền thông cộng đồng.',
    NULL, '1,4,6');
CALL sp_create_project(14, 'Chuỗi video hướng nghiệp cho tân sinh viên',
    'Sản xuất 6 video ngắn giới thiệu ngành học và cơ hội nghề nghiệp, phát hành trên kênh của khoa.',
    NULL, '2,3,5');
CALL sp_create_project(19, 'Dashboard chất lượng không khí theo thời gian thực',
    'Thu thập dữ liệu PM2.5 từ các trạm quan trắc mở, dự báo ngắn hạn và hiển thị dashboard.',
    'https://github.com/nhom9-demo/air-quality', '1,4,6');
CALL sp_create_project(2, 'Chatbot hỗ trợ tuyển sinh',
    'Chatbot trả lời câu hỏi thường gặp về tuyển sinh: ngành, điểm chuẩn, học phí, ký túc xá.',
    NULL, '1,5');
CALL sp_create_project(18, 'Bộ sticker linh vật của trường',
    'Thiết kế bộ sticker linh vật dùng trong các kênh mạng xã hội của trường.',
    NULL, '2');
CALL sp_create_project(24, 'Album đàn bầu đương đại "Dân ca phối mới"',
    'Thu âm 8 bản dân ca phối mới cho đàn bầu cùng guitar và beat điện tử, quay video biểu diễn và phát hành trên YouTube, Spotify.',
    'https://youtube.com/@camtinh-danbau-demo', '7,3');

-- 4 active · 5 active · 6 planning · 7 completed · 8 paused · 9 planning · 10 cancelled
UPDATE project SET status = 'active',    created_at = @now - INTERVAL 25 DAY, last_activity_at = @now - INTERVAL 25 DAY WHERE id = 4;
UPDATE project SET status = 'active',    created_at = @now - INTERVAL 32 DAY, last_activity_at = @now - INTERVAL 32 DAY WHERE id = 5;
UPDATE project SET                       created_at = @now - INTERVAL 6 DAY,  last_activity_at = @now - INTERVAL 6 DAY  WHERE id = 6;
UPDATE project SET status = 'completed', created_at = @now - INTERVAL 90 DAY, last_activity_at = @now - INTERVAL 90 DAY WHERE id = 7;
UPDATE project SET status = 'paused',    created_at = @now - INTERVAL 50 DAY, last_activity_at = @now - INTERVAL 50 DAY WHERE id = 8;
UPDATE project SET                       created_at = @now - INTERVAL 8 DAY,  last_activity_at = @now - INTERVAL 8 DAY  WHERE id = 9;
UPDATE project SET status = 'cancelled', created_at = @now - INTERVAL 75 DAY, last_activity_at = @now - INTERVAL 75 DAY WHERE id = 10;
UPDATE project SET status = 'active',    created_at = @now - INTERVAL 20 DAY, last_activity_at = @now - INTERVAL 20 DAY WHERE id = 11;
UPDATE project_member pm JOIN project p ON p.id = pm.project_id
   SET pm.joined_at = p.created_at
 WHERE pm.role = 'owner' AND p.id BETWEEN 4 AND 11;

-- ---------------------------------------------------------------------
-- [C] positions 10–25 + yêu cầu kỹ năng
-- ---------------------------------------------------------------------
INSERT INTO positions (id, project_id, title, description, slots, status, created_at, closed_at) VALUES
 (10, 4,  'Lập trình viên Flutter',      'Phát triển ứng dụng Android/iOS: danh sách phòng, bản đồ, bộ lọc.',            2, 'open',   @now - INTERVAL 24 DAY, NULL),
 (11, 4,  'Backend Node.js',             'Xây REST API phòng trọ, đánh giá và xác thực người dùng.',                    1, 'open',   @now - INTERVAL 24 DAY, NULL),
 (12, 4,  'Thiết kế UI mobile',          'Thiết kế giao diện ứng dụng trên Figma theo hướng dẫn Material.',             1, 'closed', @now - INTERVAL 24 DAY, @now - INTERVAL 20 DAY),
 (13, 5,  'Biên soạn bài học tiếng Anh', 'Soạn bài từ vựng, ngữ pháp theo chủ đề gần gũi với học sinh vùng cao.',       3, 'open',   @now - INTERVAL 31 DAY, NULL),
 (14, 5,  'Lập trình viên React',        'Xây trang luyện tập và bảng xếp hạng.',                                       1, 'open',   @now - INTERVAL 31 DAY, NULL),
 (15, 5,  'Điều phối tình nguyện viên',  'Liên hệ trường học, sắp xếp lịch dạy thử trực tuyến.',                        2, 'open',   @now - INTERVAL 31 DAY, NULL),
 (16, 6,  'Phân tích dữ liệu không gian','Làm sạch toạ độ, phân cụm điểm thu gom, đề xuất vị trí mới.',                 1, 'open',   @now - INTERVAL 6 DAY,  NULL),
 (17, 6,  'Thiết kế bản đồ & infographic','Thiết kế biểu tượng, bảng màu bản đồ và infographic truyền thông.',          1, 'open',   @now - INTERVAL 6 DAY,  NULL),
 (18, 6,  'Truyền thông cộng đồng',      'Viết bài, chạy fanpage kêu gọi đóng góp điểm thu gom.',                       2, 'open',   @now - INTERVAL 6 DAY,  NULL),
 (19, 7,  'Quay dựng video',             'Quay phỏng vấn và dựng video 3–5 phút.',                                      2, 'closed', @now - INTERVAL 89 DAY, @now - INTERVAL 10 DAY),
 (20, 7,  'Viết kịch bản',               'Viết kịch bản và lời dẫn cho từng tập.',                                      1, 'closed', @now - INTERVAL 89 DAY, @now - INTERVAL 10 DAY),
 (21, 8,  'Kỹ sư dữ liệu',               'Dựng pipeline thu thập dữ liệu quan trắc, đóng gói bằng Docker.',             1, 'open',   @now - INTERVAL 49 DAY, NULL),
 (22, 8,  'Phân tích thống kê',          'Mô hình chuỗi thời gian dự báo PM2.5.',                                       1, 'open',   @now - INTERVAL 49 DAY, NULL),
 (23, 9,  'Kỹ sư NLP / Chatbot',         'Chọn mô hình ngôn ngữ, xây luồng hỏi đáp tuyển sinh.',                        1, 'open',   @now - INTERVAL 8 DAY,  NULL),
 (24, 9,  'Thiết kế hội thoại',          'Soạn kịch bản hội thoại, câu trả lời mẫu thân thiện.',                        1, 'open',   @now - INTERVAL 8 DAY,  NULL),
 (25, 10, 'Minh họa linh vật',           'Vẽ 12 biểu cảm linh vật.',                                                     1, 'closed', @now - INTERVAL 74 DAY, @now - INTERVAL 60 DAY),
 (26, 11, 'Kỹ thuật viên thu âm & mix',  'Thu âm đàn bầu và nhạc cụ đệm, mix và master 8 bài.',                         1, 'open',   @now - INTERVAL 19 DAY, NULL),
 (27, 11, 'Quay dựng video biểu diễn',   'Quay và dựng MV biểu diễn cho từng bài.',                                     1, 'open',   @now - INTERVAL 19 DAY, NULL),
 (28, 11, 'Truyền thông & fanpage',      'Lên lịch đăng bài, chạy quảng cáo ra mắt album.',                             1, 'open',   @now - INTERVAL 19 DAY, NULL);

INSERT INTO position_skill_requirement (position_id, skill_id, min_level) VALUES
 (10,17,3), (10,7,2),
 (11,16,3), (11,3,2),
 (12,7,3), (12,8,3),
 (13,22,4), (13,11,3),
 (14,4,3),
 (15,21,3), (15,20,2),
 (16,2,3), (16,13,3),
 (17,23,3), (17,7,2),
 (18,11,2), (18,12,2),
 (19,18,4),
 (20,11,3),
 (21,2,3), (21,6,3),
 (22,19,3),
 (23,2,3), (23,14,3),
 (24,11,3), (24,8,2),
 (25,23,3),
 (26,26,3),
 (27,18,4),
 (28,11,3), (28,12,2);

-- ---------------------------------------------------------------------
-- [E] project_member + position_assignment (khớp với các đơn accepted bên dưới) + bàn giao
-- ---------------------------------------------------------------------
INSERT INTO project_member (project_id, user_id, role, joined_at, left_at) VALUES
 (4, 12, 'member', @now - INTERVAL 21 DAY, NULL),
 (4, 23, 'member', @now - INTERVAL 20 DAY, NULL),
 (4, 21, 'member', @now - INTERVAL 14 DAY, NULL),
 (5, 20, 'member', @now - INTERVAL 26 DAY, NULL),
 (5, 10, 'member', @now - INTERVAL 18 DAY, NULL),
 (5, 4,  'member', @now - INTERVAL 11 DAY, NULL),
 (7, 9,  'member', @now - INTERVAL 84 DAY, NULL),
 (7, 18, 'member', @now - INTERVAL 83 DAY, NULL),
 (7, 10, 'member', @now - INTERVAL 82 DAY, NULL),
 (8, 15, 'member', @now - INTERVAL 44 DAY, NULL),
 (8, 11, 'member', @now - INTERVAL 40 DAY, @now - INTERVAL 20 DAY),   -- Trần Hải Lân: đã rời
 (11, 14, 'member', @now - INTERVAL 16 DAY, NULL);                    -- Khánh Linh: quay MV cho album của Cẩm Tình

INSERT INTO position_assignment (user_id, position_id, started_at, ended_at) VALUES
 (12, 10, @now - INTERVAL 21 DAY, NULL),
 (23, 12, @now - INTERVAL 20 DAY, NULL),
 (21, 11, @now - INTERVAL 14 DAY, NULL),
 (20, 13, @now - INTERVAL 26 DAY, NULL),
 (10, 13, @now - INTERVAL 18 DAY, NULL),
 (4,  14, @now - INTERVAL 11 DAY, NULL),
 (9,  19, @now - INTERVAL 84 DAY, NULL),
 (18, 19, @now - INTERVAL 83 DAY, NULL),
 (10, 20, @now - INTERVAL 82 DAY, NULL),
 (15, 22, @now - INTERVAL 44 DAY, NULL),
 (14, 27, @now - INTERVAL 16 DAY, NULL);

INSERT INTO project_handover (project_id, from_user_id, to_user_id, requested_at, status, note, decided_at) VALUES
 (4, 13, 12, @now - INTERVAL 12 DAY, 'rejected', 'Nhờ Danielle làm owner trong lúc mình đi thực tập.', @now - INTERVAL 11 DAY),
 (8, 19, 15, @now - INTERVAL 9 DAY,  'cancelled', 'Tạm dừng dự án nên hủy bàn giao.', NULL);

-- ---------------------------------------------------------------------
-- [C] application 14–41 — đơn accepted khớp đảm nhiệm ở trên; đơn pending trải đều 2 tuần gần đây
-- ---------------------------------------------------------------------
INSERT INTO application (id, position_id, applicant_id, processed_by, message, status, applied_at, decided_at) VALUES
 (14, 10, 12, 13,   'Mình đã làm 2 app Flutter trên Play Store.',                 'accepted',  @now - INTERVAL 22 DAY, @now - INTERVAL 21 DAY),
 (15, 12, 23, 13,   'Mình muốn thiết kế app đầu tiên cho portfolio.',             'accepted',  @now - INTERVAL 22 DAY, @now - INTERVAL 20 DAY),
 (16, 11, 21, 13,   'Mình làm Node.js + Express được 1 năm.',                     'accepted',  @now - INTERVAL 15 DAY, @now - INTERVAL 14 DAY),
 (17, 13, 20, 16,   'Mình dạy tiếng Anh cho trẻ em 3 năm.',                       'accepted',  @now - INTERVAL 27 DAY, @now - INTERVAL 26 DAY),
 (18, 13, 10, 16,   'Mình viết nội dung, tiếng Anh khá.',                         'accepted',  @now - INTERVAL 20 DAY, @now - INTERVAL 18 DAY),
 (19, 14, 4,  16,   'Mình làm React, muốn đóng góp cho dự án giáo dục.',          'accepted',  @now - INTERVAL 12 DAY, @now - INTERVAL 11 DAY),
 (20, 19, 9,  14,   'Mình quay chụp sự kiện của khoa.',                           'accepted',  @now - INTERVAL 85 DAY, @now - INTERVAL 84 DAY),
 (21, 19, 18, 14,   'Mình dựng motion graphic.',                                  'accepted',  @now - INTERVAL 84 DAY, @now - INTERVAL 83 DAY),
 (22, 20, 10, 14,   'Mình viết kịch bản cho CLB truyền thông.',                   'accepted',  @now - INTERVAL 83 DAY, @now - INTERVAL 82 DAY),
 (23, 22, 15, 19,   'Mình làm luận văn về chuỗi thời gian.',                      'accepted',  @now - INTERVAL 45 DAY, @now - INTERVAL 44 DAY),
 (24, 11, 7,  13,   'Mình mới học Node.js.',                                      'rejected',  @now - INTERVAL 16 DAY, @now - INTERVAL 14 DAY),
 (25, 14, 7,  16,   'Mình biết React cơ bản.',                                    'rejected',  @now - INTERVAL 13 DAY, @now - INTERVAL 11 DAY),
 (26, 12, 9,  13,   'Mình thiết kế đồ họa, muốn thử mobile.',                     'rejected',  @now - INTERVAL 21 DAY, @now - INTERVAL 20 DAY),
 (27, 10, 7,  NULL, 'Mình đang tự học Flutter, rất muốn có dự án thật.',          'pending',   @now - INTERVAL 3 DAY,  NULL),
 (28, 10, 4,  NULL, 'Mình làm React, muốn thử sức với Flutter.',                  'pending',   @now - INTERVAL 5 DAY,  NULL),
 (29, 13, 22, NULL, 'Mình viết content tiếng Anh cho fanpage.',                   'pending',   @now - INTERVAL 2 DAY,  NULL),
 (30, 15, 5,  NULL, 'Mình từng điều phối 40 tình nguyện viên mùa hè xanh.',       'pending',   @now - INTERVAL 6 DAY,  NULL),
 (31, 16, 11, NULL, 'Mình phân tích dữ liệu, đã dùng GeoPandas.',                 'pending',   @now - INTERVAL 1 DAY,  NULL),
 (32, 16, 19, NULL, 'Mình có thể hỗ trợ cả phần pipeline dữ liệu.',               'pending',   @now - INTERVAL 0 DAY,  NULL),
 (33, 17, 18, NULL, 'Mình vẽ minh họa và làm infographic.',                       'pending',   @now - INTERVAL 2 DAY,  NULL),
 (34, 17, 23, NULL, 'Mình muốn thử thiết kế bản đồ.',                             'pending',   @now - INTERVAL 1 DAY,  NULL),
 (35, 18, 22, NULL, 'Mình làm SEO và quản lý fanpage.',                           'pending',   @now - INTERVAL 4 DAY,  NULL),
 (36, 23, 6,  NULL, 'Mình nghiên cứu học máy, đã fine-tune mô hình tiếng Việt.',  'pending',   @now - INTERVAL 4 DAY,  NULL),
 (37, 23, 19, NULL, 'Mình triển khai mô hình bằng Docker được.',                  'pending',   @now - INTERVAL 3 DAY,  NULL),
 (38, 24, 10, NULL, 'Mình viết kịch bản hội thoại thân thiện.',                   'pending',   @now - INTERVAL 1 DAY,  NULL),
 (39, 21, 13, NULL, 'Mình có kinh nghiệm Docker.',                                'pending',   @now - INTERVAL 9 DAY,  NULL),
 (40, 14, 21, NULL, 'Mình làm React được.',                                       'withdrawn', @now - INTERVAL 10 DAY, NULL),
 (41, 13, 12, NULL, 'Mình muốn hỗ trợ thêm phần bài học.',                        'pending',   @now - INTERVAL 7 DAY,  NULL),
 (42, 27, 14, 24,   'Mình rất thích nhạc dân tộc, đã quay MV cho ban nhạc của trường.', 'accepted', @now - INTERVAL 18 DAY, @now - INTERVAL 16 DAY),
 (43, 28, 22, NULL, 'Mình làm fanpage và quảng cáo cho nghệ sĩ indie.',           'pending',   @now - INTERVAL 2 DAY,  NULL),
 (44, 26, 21, NULL, 'Mình hay thu âm và mix cover tại nhà.',                      'pending',   @now - INTERVAL 1 DAY,  NULL);

-- ---------------------------------------------------------------------
-- [D] task 5–28 + task_assignment + lịch sử trạng thái
-- ---------------------------------------------------------------------
INSERT INTO task (id, project_id, title, description, status, due_date, created_at, updated_at, completed_at) VALUES
 -- P4: tìm phòng trọ (active)
 (5,  4, 'Thiết kế màn hình đăng nhập', 'Wireframe + UI đăng nhập, đăng ký.',          'done',        DATE(@now - INTERVAL 15 DAY), @now - INTERVAL 22 DAY, @now - INTERVAL 16 DAY, @now - INTERVAL 16 DAY),
 (6,  4, 'API danh sách phòng trọ',     'Phân trang, lọc theo giá và quận.',           'in_progress', DATE(@now + INTERVAL 4 DAY),  @now - INTERVAL 14 DAY, @now - INTERVAL 2 DAY,  NULL),
 (7,  4, 'Tích hợp bản đồ',             'Hiển thị phòng trên OpenStreetMap.',          'in_progress', DATE(@now + INTERVAL 2 DAY),  @now - INTERVAL 12 DAY, @now - INTERVAL 1 DAY,  NULL),
 (8,  4, 'Bộ lọc giá & khu vực',        'Thanh trượt giá, chọn quận/huyện.',           'todo',        DATE(@now + INTERVAL 9 DAY),  @now - INTERVAL 10 DAY, @now - INTERVAL 10 DAY, NULL),
 (9,  4, 'Đánh giá & bình luận phòng',  'Cho người thuê trước chấm điểm phòng.',       'todo',        DATE(@now + INTERVAL 15 DAY), @now - INTERVAL 6 DAY,  @now - INTERVAL 6 DAY,  NULL),
 (10, 4, 'Kiểm thử trên Android',       'Chạy thử trên 3 dòng máy phổ biến.',          'todo',        DATE(@now - INTERVAL 1 DAY),  @now - INTERVAL 9 DAY,  @now - INTERVAL 9 DAY,  NULL),
 (11, 4, 'Thiết kế logo ứng dụng',      'Logo và icon ứng dụng.',                       'done',        DATE(@now - INTERVAL 12 DAY), @now - INTERVAL 20 DAY, @now - INTERVAL 13 DAY, @now - INTERVAL 13 DAY),
 -- P5: học tiếng Anh (active)
 (12, 5, 'Khung chương trình 12 tuần',  'Chủ đề, mục tiêu từng tuần.',                 'done',        DATE(@now - INTERVAL 20 DAY), @now - INTERVAL 30 DAY, @now - INTERVAL 22 DAY, @now - INTERVAL 22 DAY),
 (13, 5, 'Soạn 20 bài từ vựng',         'Mỗi bài 15 từ, có hình minh họa.',            'in_progress', DATE(@now + INTERVAL 6 DAY),  @now - INTERVAL 24 DAY, @now - INTERVAL 1 DAY,  NULL),
 (14, 5, 'Ghi âm phát âm mẫu',          'Ghi âm giọng chuẩn cho 300 từ.',              'todo',        DATE(@now - INTERVAL 3 DAY),  @now - INTERVAL 18 DAY, @now - INTERVAL 18 DAY, NULL),
 (15, 5, 'Trang luyện tập React',       'Trắc nghiệm, chấm điểm tự động.',             'in_progress', DATE(@now + INTERVAL 8 DAY),  @now - INTERVAL 10 DAY, @now - INTERVAL 3 DAY,  NULL),
 (16, 5, 'Tuyển tình nguyện viên',      'Đăng tin tuyển 10 tình nguyện viên dạy thử.', 'todo',        DATE(@now + INTERVAL 12 DAY), @now - INTERVAL 8 DAY,  @now - INTERVAL 8 DAY,  NULL),
 (17, 5, 'Thử nghiệm với một lớp học',  'Dạy thử trực tuyến 2 buổi, thu phản hồi.',    'todo',        DATE(@now + INTERVAL 20 DAY), @now - INTERVAL 5 DAY,  @now - INTERVAL 5 DAY,  NULL),
 (18, 5, 'Giao diện bảng xếp hạng',     'Top học sinh luyện tập theo tuần.',           'done',        DATE(@now - INTERVAL 2 DAY),  @now - INTERVAL 10 DAY, @now - INTERVAL 4 DAY,  @now - INTERVAL 4 DAY),
 -- P7: video hướng nghiệp (completed)
 (19, 7, 'Lên danh sách khách mời',     'Cựu sinh viên và giảng viên.',                'done',        DATE(@now - INTERVAL 80 DAY), @now - INTERVAL 88 DAY, @now - INTERVAL 82 DAY, @now - INTERVAL 82 DAY),
 (20, 7, 'Viết kịch bản 6 tập',         'Kịch bản và lời dẫn.',                        'done',        DATE(@now - INTERVAL 70 DAY), @now - INTERVAL 82 DAY, @now - INTERVAL 72 DAY, @now - INTERVAL 72 DAY),
 (21, 7, 'Quay phỏng vấn',              'Quay tại trường, 6 buổi.',                     'done',        DATE(@now - INTERVAL 45 DAY), @now - INTERVAL 70 DAY, @now - INTERVAL 46 DAY, @now - INTERVAL 46 DAY),
 (22, 7, 'Dựng và chỉnh màu',           'Dựng 6 video, phụ đề.',                       'done',        DATE(@now - INTERVAL 20 DAY), @now - INTERVAL 46 DAY, @now - INTERVAL 18 DAY, @now - INTERVAL 18 DAY),
 (23, 7, 'Phát hành và đo lượt xem',    'Đăng video, tổng hợp số liệu.',               'done',        DATE(@now - INTERVAL 10 DAY), @now - INTERVAL 18 DAY, @now - INTERVAL 11 DAY, @now - INTERVAL 11 DAY),
 -- P8: không khí (paused)
 (24, 8, 'Thu thập dữ liệu từ API mở',  'Lấy dữ liệu 30 trạm, lưu mỗi giờ.',           'done',        DATE(@now - INTERVAL 30 DAY), @now - INTERVAL 48 DAY, @now - INTERVAL 31 DAY, @now - INTERVAL 31 DAY),
 (25, 8, 'Mô hình dự báo PM2.5',        'ARIMA và so sánh với baseline.',              'in_progress', DATE(@now - INTERVAL 10 DAY), @now - INTERVAL 40 DAY, @now - INTERVAL 14 DAY, NULL),
 (26, 8, 'Dashboard realtime',          'Biểu đồ theo trạm, cảnh báo ngưỡng.',         'todo',        NULL,                         @now - INTERVAL 30 DAY, @now - INTERVAL 30 DAY, NULL),
 -- P9: chatbot (planning, owner Trần Lê Thảo Linh)
 (27, 9, 'Thu thập câu hỏi tuyển sinh', 'Tổng hợp 200 câu hỏi thường gặp.',            'in_progress', DATE(@now + INTERVAL 3 DAY),  @now - INTERVAL 7 DAY,  @now - INTERVAL 2 DAY,  NULL),
 (28, 9, 'Chọn mô hình ngôn ngữ',       'So sánh 3 mô hình, chi phí và độ chính xác.', 'todo',        DATE(@now + INTERVAL 7 DAY),  @now - INTERVAL 7 DAY,  @now - INTERVAL 7 DAY,  NULL),
 -- P11: album đàn bầu (active, owner Trần Cẩm Tình)
 (29, 11, 'Chọn 8 bài dân ca và phối khí', 'Lý cây đa, Trống cơm, Bèo dạt mây trôi...',  'done',        DATE(@now - INTERVAL 10 DAY), @now - INTERVAL 19 DAY, @now - INTERVAL 11 DAY, @now - INTERVAL 11 DAY),
 (30, 11, 'Thu âm đàn bầu',              'Thu tại phòng thu, 2 bài mỗi buổi.',          'in_progress', DATE(@now + INTERVAL 7 DAY),  @now - INTERVAL 10 DAY, @now - INTERVAL 1 DAY,  NULL),
 (31, 11, 'Quay MV "Bèo dạt mây trôi"',  'Quay ngoài trời bên hồ, dựng bản 4 phút.',    'in_progress', DATE(@now + INTERVAL 10 DAY), @now - INTERVAL 8 DAY,  @now - INTERVAL 2 DAY,  NULL),
 (32, 11, 'Mix và master',               'Cân bằng đàn bầu với guitar và beat.',        'todo',        DATE(@now + INTERVAL 20 DAY), @now - INTERVAL 8 DAY,  @now - INTERVAL 8 DAY,  NULL),
 (33, 11, 'Thiết kế bìa album',          'Bìa vuông 3000×3000 cho các nền tảng nhạc.',  'todo',        DATE(@now + INTERVAL 25 DAY), @now - INTERVAL 5 DAY,  @now - INTERVAL 5 DAY,  NULL);

INSERT INTO task_assignment (task_id, user_id, assigned_at, unassigned_at) VALUES
 (5, 23, @now - INTERVAL 20 DAY, NULL),
 (6, 21, @now - INTERVAL 14 DAY, NULL),
 (7, 12, @now - INTERVAL 12 DAY, NULL),
 (8, 12, @now - INTERVAL 10 DAY, NULL),
 (10, 13, @now - INTERVAL 9 DAY, NULL),
 (11, 23, @now - INTERVAL 20 DAY, NULL),
 (12, 16, @now - INTERVAL 30 DAY, NULL),
 (13, 20, @now - INTERVAL 24 DAY, NULL),
 (13, 10, @now - INTERVAL 18 DAY, NULL),
 (14, 20, @now - INTERVAL 18 DAY, NULL),
 (15, 4,  @now - INTERVAL 10 DAY, NULL),
 (16, 16, @now - INTERVAL 8 DAY,  NULL),
 (18, 4,  @now - INTERVAL 10 DAY, NULL),
 (19, 14, @now - INTERVAL 88 DAY, NULL),
 (20, 10, @now - INTERVAL 82 DAY, NULL),
 (21, 9,  @now - INTERVAL 70 DAY, NULL),
 (21, 14, @now - INTERVAL 70 DAY, NULL),
 (22, 18, @now - INTERVAL 46 DAY, NULL),
 (23, 14, @now - INTERVAL 18 DAY, NULL),
 (24, 19, @now - INTERVAL 48 DAY, NULL),
 (25, 15, @now - INTERVAL 40 DAY, NULL),
 (26, 19, @now - INTERVAL 30 DAY, NULL),
 (27, 2,  @now - INTERVAL 7 DAY,  NULL),
 (28, 2,  @now - INTERVAL 7 DAY,  NULL),
 (29, 24, @now - INTERVAL 19 DAY, NULL),
 (30, 24, @now - INTERVAL 10 DAY, NULL),
 (31, 14, @now - INTERVAL 8 DAY,  NULL),
 (31, 24, @now - INTERVAL 8 DAY,  NULL),
 (32, 24, @now - INTERVAL 8 DAY,  NULL);

INSERT INTO project_status_history (project_id, changed_by, old_status, new_status, changed_at, note) VALUES
 (4,  13, 'planning', 'active',    @now - INTERVAL 22 DAY, 'Đủ người cho giai đoạn 1'),
 (5,  16, 'planning', 'active',    @now - INTERVAL 28 DAY, 'Bắt đầu soạn bài'),
 (7,  14, 'planning', 'active',    @now - INTERVAL 85 DAY, 'Bắt đầu sản xuất'),
 (7,  14, 'active',   'completed', @now - INTERVAL 10 DAY, 'Đã phát hành đủ 6 video'),
 (8,  19, 'planning', 'active',    @now - INTERVAL 45 DAY, 'Bắt đầu thu thập dữ liệu'),
 (8,  19, 'active',   'paused',    @now - INTERVAL 12 DAY, 'Tạm dừng trong kỳ thi'),
 (10, 18, 'planning', 'cancelled', @now - INTERVAL 60 DAY, 'Trường đã có bộ nhận diện mới'),
 (11, 24, 'planning', 'active',    @now - INTERVAL 17 DAY, 'Chốt danh sách bài, bắt đầu thu âm');

-- Mốc hoạt động gần nhất khớp với lịch sử ở trên (trigger task chỉ đẩy tới created_at của task)
UPDATE project SET last_activity_at = @now - INTERVAL 1 DAY  WHERE id = 4;
UPDATE project SET last_activity_at = @now - INTERVAL 1 DAY  WHERE id = 5;
UPDATE project SET last_activity_at = @now - INTERVAL 10 DAY WHERE id = 7;
UPDATE project SET last_activity_at = @now - INTERVAL 12 DAY WHERE id = 8;
UPDATE project SET last_activity_at = @now - INTERVAL 2 DAY  WHERE id = 9;
UPDATE project SET last_activity_at = @now - INTERVAL 60 DAY WHERE id = 10;
UPDATE project SET last_activity_at = @now - INTERVAL 1 DAY  WHERE id = 11;
