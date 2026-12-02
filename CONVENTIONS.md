# Quy ước chung — Nhóm 9

Cả nhóm đọc file này trước khi viết code. Muốn đổi quy ước nào thì báo cả nhóm, không tự sửa riêng.

## 1. Hệ quản trị

- **MariaDB trên XAMPP** (cửa sổ XAMPP ghi là "MySQL"). Yêu cầu phiên bản **≥ 10.4**. Kiểm tra bằng:
  ```bat
  C:\xampp\mysql\bin\mysql -u root -e "SELECT VERSION();"
  ```
- Mọi bảng dùng `ENGINE=InnoDB`; database dùng `utf8mb4` / `utf8mb4_unicode_ci`.
- Không dùng các tính năng chỉ có từ MariaDB 10.5 trở lên, như `INSERT ... RETURNING` hay `JSON_TABLE`.
- Cột sinh viết `STORED`, không viết `PERSISTENT`. `STORED` chạy được trên cả MariaDB lẫn MySQL 8.

## 2. Tên bảng và cột

- Tên viết thường, dạng `snake_case`, giống báo cáo, **trừ 2 bảng**:

  | Báo cáo | Trong code | Lý do |
  |---|---|---|
  | USERS | `users` | `USER` là từ khóa |
  | POSITION | `positions` | MariaDB đọc `position(` thành hàm `POSITION()` và báo lỗi cú pháp |

- Tên cột giữ nguyên như báo cáo (`position_id`, `applicant_id`, `processed_by`, …).
- Tiền tố tên ràng buộc và chỉ mục: `pk_`, `fk_`, `uq_`, `ck_`, `ix_`, `ft_`. Tên trigger: `trg_<bảng>_<bi|bu|bd|ai|au|ad>`.

## 3. Kiểu dữ liệu

| Loại | Kiểu |
|---|---|
| ID | `INT UNSIGNED AUTO_INCREMENT` |
| Thời điểm | `DATETIME`, lấy bằng `NOW()` (giờ máy chủ). Không trộn với `UTC_TIMESTAMP()` |
| Ngày (hạn task) | `DATE` |
| Trạng thái | `VARCHAR` + `CHECK (status IN (...))`, giá trị đúng như báo cáo |
| Mức kỹ năng | `TINYINT` + `CHECK (... BETWEEN 1 AND 5)` |

## 4. Procedure: procedure chính và procedure phụ (QUAN TRỌNG)

Trong MariaDB/MySQL, **`START TRANSACTION` tự động COMMIT giao dịch đang chạy dở**. Nếu procedure phụ cũng mở transaction, toàn bộ phần việc trước đó của procedure chính bị commit luôn. Sau đó nếu có lỗi, `ROLLBACK` không hoàn tác được gì nữa. Điều này đã được chạy thử: gặp lỗi BR6, dùng procedure phụ đúng quy ước thì còn **0 dòng**, dùng procedure phụ sai thì **cả 3 dòng bị lọt** vào database.

| Loại | Tiền tố | Ai gọi | Transaction |
|---|---|---|---|
| Procedure chính | `sp_` | Người dùng hoặc demo | **Có**: `START TRANSACTION … COMMIT` cùng `EXIT HANDLER` |
| Procedure phụ | `hp_` | Procedure chính của gói khác | **Không**. Gặp lỗi thì `SIGNAL`, để lỗi lan lên procedure chính |

**Mẫu procedure chính:**
```sql
DELIMITER $$
CREATE PROCEDURE sp_vi_du(IN p_actor_id INT UNSIGNED, IN p_project_id INT UNSIGNED)
BEGIN
  DECLARE v_owner INT UNSIGNED;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;          -- giữ nguyên thông báo lỗi gốc cho người gọi
  END;

  START TRANSACTION;
    -- 1. Khóa dòng theo thứ tự ở mục 5
    SELECT user_id INTO v_owner
      FROM project_member
     WHERE project_id = p_project_id AND role = 'owner' AND left_at IS NULL
     FOR UPDATE;

    -- 2. Kiểm tra quyền (BR9)
    IF v_owner IS NULL OR v_owner <> p_actor_id THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BR9: Chỉ owner được thực hiện thao tác này';
    END IF;

    -- 3. Ghi dữ liệu, gọi hp_ của gói khác
  COMMIT;
END$$
DELIMITER ;
```

**Mẫu procedure phụ:**
```sql
DELIMITER $$
CREATE PROCEDURE hp_vi_du(IN p_project_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
BEGIN
  -- KHÔNG có START TRANSACTION / COMMIT / ROLLBACK / EXIT HANDLER
  IF NOT EXISTS (SELECT 1 FROM project WHERE id = p_project_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Dự án không tồn tại';
  END IF;
  -- INSERT / UPDATE ...
END$$
DELIMITER ;
```

**Quy tắc khác:**
- Tham số đầu tiên của mọi `sp_` có ghi dữ liệu là `p_actor_id`. Kiểm tra quyền ở trong procedure, không tin phía gọi.
- Tham số đặt tiền tố `p_`, biến cục bộ đặt tiền tố `v_`, để không trùng tên với cột.
- Thông báo lỗi viết tiếng Việt, **mở đầu bằng mã luật** trong báo cáo: `'BR6: Vị trí đã hết chỗ'`, `'FR08: Owner phải bàn giao trước khi rời dự án'`.
- Truyền danh sách vào procedure dưới dạng chuỗi `'1,3,4'`, đọc bằng `FIND_IN_SET(id, p_list)`.
- Trigger chỉ dùng để chặn (`SIGNAL`) hoặc cập nhật **bảng khác**. MySQL không cho trigger sửa chính bảng vừa kích hoạt nó, trừ `SET NEW.col = ...` trong trigger `BEFORE`.

## 5. Thứ tự khóa dòng (tránh deadlock)

Mọi procedure khóa dòng (`SELECT … FOR UPDATE`) đều phải theo thứ tự:

```
project  →  positions  →  application / project_handover  →  project_member  →  position_assignment / task
```

## 6. Hợp đồng giữa các gói

Các gói gọi lẫn nhau **chỉ qua những procedure và view dưới đây**. Không sửa trực tiếp bảng của gói khác bằng tay (trừ trigger đã ghi rõ trong file logic). Cứ viết theo đúng tên và tham số ở đây là ghép được, không cần chờ gói kia làm xong.

| Gói cung cấp | Tên | Gói dùng |
|---|---|---|
| C | `v_position_slots(position_id, project_id, title, status, slots, filled, remaining_slots)` | A (gợi ý), C |
| C | `hp_close_open_positions(p_project_id)` | B (dự án completed/cancelled) |
| D | `hp_log_status_change(p_project_id, p_actor_id, p_old_status, p_new_status, p_note)` | B |
| D | `hp_end_task_assignments(p_project_id, p_user_id)` | E (rời dự án) |
| D | `v_project_progress(project_id, title, total_tasks, done_tasks, progress_percent, tien_do)` | B (chi tiết dự án), demo |
| E | `v_project_staffing(project_id, title, so_thanh_vien, so_nguoi_dam_nhiem, tong_cho, da_dam_nhiem, con_trong)` | demo (FR10) |
| E | `hp_add_or_restore_member(p_project_id, p_user_id, p_role)` | B (tạo dự án), C (duyệt đơn) |
| E | `hp_assign_position(p_user_id, p_position_id)` | C (duyệt đơn) |
| B | `hp_lock_project_for_owner(p_project_id, p_actor_id, OUT p_status)`: khóa dòng `project` rồi kiểm tra owner (BR9) | C, D, E |
| C | `fn_position_filled(p_position_id)`: công thức duy nhất cho số người đang đảm nhiệm một vị trí | A, C, E (trigger BR6) |

MariaDB không kiểm tra procedure được gọi bên trong có tồn tại hay chưa lúc `CREATE PROCEDURE`, nên các file `6x_logic.sql` nạp theo thứ tự nào cũng được. Lỗi chỉ xuất hiện khi **chạy** procedure.

## 7. Dữ liệu mẫu: ID cố định

| Bảng | Dải ID | Gói |
|---|---|---|
| users | 1 = hệ thống, 2–11 = demo (đã có) | A |
| skill | 1–15 (đã có) | A |
| domain | 1–4 (đã có) | B |
| project | 1–3 | B |
| positions | 1–9 | C |
| application | 1–20 | C |
| task | 1–30 | D |
| Dữ liệu demo cho web (`95_demo_data.sql`) | users 12–24, skill 16–26, domain 5–7, project 4–11, positions 10–28, application 14–44, task 5–33 | chung |
| Dữ liệu trong `tests/` | ≥ 900 (`test_scenarios`, `test_logic` COMMIT dữ liệu thử nên muốn chạy lại phải dựng lại DB) | ai cũng dùng |

Mật khẩu demo của mọi tài khoản: `123456`.

## 8. Git

- Trước khi sửa: `git pull`. Mỗi người **chỉ sửa file của gói mình**. File chung (`00_run_all.sql`, `90_seed.sql`, file này) muốn sửa thì báo nhóm trước.
- Trước khi push: chạy lại `00_run_all.sql` trên máy mình, bảo đảm **không có dòng `ERROR`**.
- Commit message tiếng Việt, mở đầu bằng tên gói: `[C] Thêm sp_accept_application`.
