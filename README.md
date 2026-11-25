# Nhóm 9 — Hệ thống kết nối nhân sự và quản lý cộng tác dự án đa ngành

Bài tập lớn cuối kỳ học phần **Cơ sở dữ liệu**, Khoa Toán – Cơ – Tin học, Trường ĐH KHTN – ĐHQGHN.

Repo chứa phần **cài đặt cơ sở dữ liệu** trên MariaDB (XAMPP), theo đúng thiết kế trong báo cáo [`docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf`](docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf): 16 bảng đạt BCNF, cùng các ràng buộc mà PK/FK không diễn tả được (mục 6.4 báo cáo), cài bằng `CHECK`, `UNIQUE` trên cột sinh, trigger và stored procedure có transaction. Không làm giao diện.

> 📌 **Đọc [`CONVENTIONS.md`](CONVENTIONS.md) trước khi viết code.** Đặc biệt là mục 4 (procedure chính và procedure phụ) và mục 6 (hợp đồng giữa các gói).

## Thành viên và phân công

| Gói | Nội dung | Bảng | File |
|---|---|---|---|
| **A** | Hồ sơ, kỹ năng cá nhân, gợi ý vị trí | `users`, `skill`, `user_skill` | `10_A_schema`, `61_A_logic` |
| **B** | Dự án, lĩnh vực, tìm kiếm; **ghép file và chạy thử** | `domain`, `skill_domain`, `project`, `project_domain` | `20_B_schema`, `62_B_logic`, `00_run_all` |
| **C** | Vị trí tuyển, chỗ trống, ứng tuyển, **duyệt đơn và kiểm thử đồng thời** | `positions`, `position_skill_requirement`, `application` | `30_C_schema`, `63_C_logic` |
| **D** | Công việc, tiến độ, cảnh báo đình trệ, lịch sử trạng thái | `task`, `task_assignment`, `project_status_history` | `40_D_schema`, `64_D_logic` |
| **E** | Thành viên, đảm nhiệm, rời dự án, bàn giao owner | `project_member`, `position_assignment`, `project_handover` | `50_E_schema`, `65_E_logic` |

Thành viên: 25000260 Hoàng Thảo Linh · 25000263 Thái Thị Gia Linh · 25000264 Trần Đậu Nhật Linh · 25000265 Trần Lê Thảo Linh · 25000280 Vũ Thị Ánh Nguyệt

## Cấu trúc

```
nhom9-csdl/
├── README.md
├── CONVENTIONS.md                 # quy ước chung + hợp đồng giữa các gói
├── docs/
│   └── bao-cao-phan-tich-thiet-ke-CSDL.pdf
├── sql/
│   ├── 00_run_all.sql             # dựng lại toàn bộ DB (XÓA DB cũ)
│   ├── 10_A_schema.sql … 50_E_schema.sql   # 16 bảng — ĐÃ XONG, đã chạy thử
│   ├── 61_A_logic.sql … 65_E_logic.sql     # trigger / procedure / view — từng gói làm (có sẵn danh sách TODO)
│   └── 90_seed.sql                # dữ liệu mẫu (đã có users, skill, domain; còn TODO cho B–E)
└── tests/
    ├── test_schema_constraints.sql   # 12 ràng buộc mức schema — ĐÃ CHẠY ĐÚNG
    └── test_scenarios.sql            # 3 tình huống liên gói — TODO
```

## Cài đặt và chạy (Windows + XAMPP)

1. Cài [XAMPP](https://www.apachefriends.org/), mở **XAMPP Control Panel** và bấm **Start** ở dòng **MySQL**.

2. Kiểm tra phiên bản, cần MariaDB **≥ 10.4**:
   ```bat
   C:\xampp\mysql\bin\mysql -u root -e "SELECT VERSION();"
   ```

3. Clone repo và vào thư mục gốc. **Mọi lệnh bên dưới đều chạy từ thư mục gốc repo**:
   ```bat
   git clone <URL-repo>
   cd nhom9-csdl
   ```

4. Dựng database (xóa và tạo lại `nhom9_csdl`):
   ```bat
   C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
   ```
   Dòng cuối phải in `OK: nhom9_csdl da duoc dung lai`. Nếu có dòng `ERROR`, lệnh sẽ dừng ngay tại file và dòng bị lỗi.

   > ⚠️ Nếu bỏ `--abort-source-on-error`, `source` **vẫn chạy tiếp sau khi gặp lỗi** và vẫn in dòng OK ở cuối. Lúc đó phải tự kéo lên tìm `ERROR`.

5. Chạy kiểm thử ràng buộc. Ở đây dùng `--force` vì các câu lệnh được **cố ý** làm sai:
   ```bat
   C:\xampp\mysql\bin\mysql -u root nhom9_csdl --force --default-character-set=utf8mb4 -e "source tests/test_schema_constraints.sql"
   ```
   Kết quả đúng: 12 dòng `ERROR`, mỗi dòng nằm ngay dưới một câu `[PHẢI LỖI]`.

6. (Tùy chọn) Xem dữ liệu trong phpMyAdmin: <http://localhost/phpmyadmin> → database `nhom9_csdl`.

Mẹo: thêm `C:\xampp\mysql\bin` vào biến môi trường `PATH` để gõ `mysql` thay cho cả đường dẫn dài.

## Quy trình làm việc với Git

```bat
git pull                                   :: 1. luôn lấy bản mới nhất trước khi sửa
:: 2. sửa file của gói mình, ví dụ sql/63_C_logic.sql
C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
                                           :: 3. chạy lại, không được có ERROR
git add sql/63_C_logic.sql
git commit -m "[C] Thêm sp_accept_application"
git push
```

## Ánh xạ ràng buộc trong báo cáo sang cài đặt

| Luật (báo cáo) | Cài bằng | Trạng thái |
|---|---|---|
| BR5, BR8, BR10, BR14, miền giá trị trạng thái, trạng thái ↔ mốc thời gian | `CHECK` | ✅ |
| Một đơn pending / người / vị trí (FR06) | Cột sinh `pending_flag` + `UNIQUE` | ✅ |
| Một yêu cầu bàn giao pending / dự án (FR12) | Cột sinh `pending_flag` + `UNIQUE` | ✅ |
| **Tối đa** một owner hoạt động (BR2) | Cột sinh `active_owner_flag` + `UNIQUE` | ✅ |
| BR12: không xóa cứng dữ liệu đang được tham chiếu | FK mặc định `RESTRICT` | ✅ |
| **Ít nhất** một owner, ít nhất một lĩnh vực (BR2, BR4) | Procedure tạo dự án / bàn giao / rời dự án + trigger chặn xóa | ⏳ B, E |
| BR7: thành viên, vị trí, task cùng dự án | Trigger `BEFORE INSERT/UPDATE` | ⏳ D, E |
| BR6, BR13: không vượt `slots` khi duyệt đồng thời | `SELECT … FOR UPDATE` trong `sp_accept_application` + trigger | ⏳ C, E |
| BR9: quyền owner | Kiểm tra `p_actor_id` trong `sp_` | ⏳ tất cả |
| Đổi trạng thái kèm ghi lịch sử và đóng vị trí, cùng một giao dịch | `sp_change_project_status` | ⏳ B, C, D |
| `progress_percent`, `remaining_slots` (thuộc tính suy diễn) | View | ⏳ C, D |

**Vì sao không dùng partial unique index?** MariaDB/MySQL không hỗ trợ `CREATE UNIQUE INDEX … WHERE …`. Nhóm thay bằng một cột sinh có giá trị `1` khi dòng cần kiểm tra duy nhất và `NULL` trong mọi trường hợp còn lại. Chỉ mục `UNIQUE` bỏ qua các giá trị `NULL`, nên kết quả tương đương partial index.

## Luồng demo

Tạo tài khoản và khai báo kỹ năng (A) → tạo dự án và mở vị trí (B, C) → xem gợi ý và nộp đơn (A, C) → duyệt đơn, kèm demo duyệt đồng thời (C, E) → giao và hoàn thành task, xem tiến độ (D) → bàn giao owner (E).
