-- Chạy trên database nhom9_csdl đã có để cập nhật hai tài khoản demo.
UPDATE users
SET full_name = CASE id WHEN 7 THEN 'Bình' ELSE 'An' END,
    email = CASE id WHEN 7 THEN 'binh.le@demo.vn' ELSE 'an.tran@demo.vn' END
WHERE (id = 7 AND email IN ('tue.le@demo.vn', 'khoi.ngo@demo.vn'))
   OR (id = 11 AND email IN ('lan.tran@demo.vn', 'kang.song@demo.vn'));
