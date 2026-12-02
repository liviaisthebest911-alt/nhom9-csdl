-- =====================================================================
-- 00_run_all.sql — Dựng lại TOÀN BỘ database từ đầu (gói B quản lý)
-- Chạy từ THƯ MỤC GỐC của repo:
--   C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
-- CẢNH BÁO: lệnh này XÓA database nhom9_csdl cũ.
-- =====================================================================

DROP DATABASE IF EXISTS nhom9_csdl;
CREATE DATABASE nhom9_csdl CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE nhom9_csdl;

-- 1. Tạo bảng theo thứ tự khóa ngoại A -> B -> C -> D -> E
SOURCE sql/10_A_schema.sql;
SOURCE sql/20_B_schema.sql;
SOURCE sql/30_C_schema.sql;
SOURCE sql/40_D_schema.sql;
SOURCE sql/50_E_schema.sql;

-- 2. Trigger, procedure, view của từng gói (nạp sau khi đủ 16 bảng)
SOURCE sql/61_A_logic.sql;
SOURCE sql/62_B_logic.sql;
SOURCE sql/63_C_logic.sql;
SOURCE sql/64_D_logic.sql;
SOURCE sql/65_E_logic.sql;

-- 3. Dữ liệu mẫu
SOURCE sql/90_seed.sql;
-- Dữ liệu demo bổ sung cho bản web (chỉ thêm ID mới, không đụng dữ liệu tests/ dùng)
SOURCE sql/95_demo_data.sql;

SELECT 'OK: nhom9_csdl da duoc dung lai' AS ket_qua;
