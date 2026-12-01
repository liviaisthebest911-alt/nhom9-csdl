# Nhóm 9 — Hệ thống kết nối nhân sự và quản lý cộng tác dự án đa ngành

Bài tập lớn cuối kỳ học phần **Cơ sở dữ liệu**, Khoa Toán – Cơ – Tin học, Trường ĐH KHTN – ĐHQGHN.

Repo chứa phần **cài đặt cơ sở dữ liệu** trên MariaDB (XAMPP), theo đúng thiết kế trong báo cáo [`docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf`](docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf): 16 bảng đạt BCNF, cùng các ràng buộc mà PK/FK không diễn tả được (mục 6.4 báo cáo), cài bằng `CHECK`, `UNIQUE` trên cột sinh, trigger và stored procedure có transaction. Kèm một **bản web rút gọn** (thư mục `web/`) chỉ để demo luồng nghiệp vụ; mọi luật vẫn nằm trong CSDL.

> 📌 **Đọc [`CONVENTIONS.md`](CONVENTIONS.md) trước khi viết code.** Đặc biệt là mục 4 (procedure chính và procedure phụ) và mục 6 (hợp đồng giữa các gói).

## Thành viên và phân công

| Gói | Nội dung | Bảng | File |
|---|---|---|---|
| **A** | Hồ sơ, kỹ năng cá nhân, gợi ý vị trí | `users`, `skill`, `user_skill` | `10_A_schema`, `61_A_logic` |
| **B** | Dự án, lĩnh vực, tìm kiếm; **ghép file và chạy thử** | `domain`, `skill_domain`, `project`, `project_domain` | `20_B_schema`, `62_B_logic`, `00_run_all` |
| **C** | Vị trí tuyển, chỗ trống, ứng tuyển, **duyệt đơn và kiểm thử đồng thời** | `positions`, `position_skill_requirement`, `application` | `30_C_schema`, `63_C_logic` |
| **D** | Công việc, tiến độ, cảnh báo đình trệ, lịch sử trạng thái | `task`, `task_assignment`, `project_status_history` | `40_D_schema`, `64_D_logic` |
| **E** | Thành viên, đảm nhiệm, rời dự án, bàn giao owner | `project_member`, `position_assignment`, `project_handover` | `50_E_schema`, `65_E_logic` |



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
│   ├── 61_A_logic.sql … 65_E_logic.sql     # trigger / procedure / view của từng gói — ĐÃ XONG
│   └── 90_seed.sql                # dữ liệu mẫu đủ 16 bảng, nhất quán giữa các gói
├── web/                           # bản web rút gọn để demo (PHP thuần, không cần cài thêm)
│   ├── lib.php                    # kết nối DB, gọi procedure, giao diện chung
│   ├── action.php                 # mọi thao tác ghi: bảng act -> sp_ (chia theo gói A–E)
│   ├── login.php, register.php, index.php, profile.php
│   ├── projects.php, project.php, position.php
│   ├── style.css
│   └── README.md                  # hướng dẫn chạy web trên Windows + XAMPP
└── tests/
    ├── test_schema_constraints.sql   # 12 ràng buộc mức schema (12 dòng ERROR là đúng)
    ├── test_scenarios.sql            # 3 tình huống liên gói, tự chấm PASS/FAIL (49 kiểm tra)
    ├── test_logic.sql                # logic từng gói A–E, tự chấm PASS/FAIL (107 kiểm tra)
    ├── test_concurrent_accept.bat    # duyệt đồng thời thật bằng 2 phiên (Windows)
    ├── demo_flow.sql                 # luồng demo chạy một lần
    └── demo_phpmyadmin.sql           # kịch bản demo từng khối trên phpMyAdmin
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

6. Chạy kiểm thử logic. Hai file này **COMMIT dữ liệu thử** (ID ≥ 900), nên chạy ngay sau bước 4 và theo đúng thứ tự; muốn chạy lại thì dựng lại DB:
   ```bat
   C:\xampp\mysql\bin\mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_scenarios.sql"
   C:\xampp\mysql\bin\mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_logic.sql"
   ```
   Kết quả đúng: dòng cuối mỗi file là `FAIL = 0`.

7. (Tùy chọn) Kiểm thử duyệt đồng thời thật: dựng lại DB rồi chạy `tests\test_concurrent_accept.bat`. Đúng **một** lượt duyệt thành công, lượt còn lại báo `BR6`.

8. (Tùy chọn) Xem dữ liệu trong phpMyAdmin: <http://localhost/phpmyadmin> → database `nhom9_csdl`.

Mẹo: thêm `C:\xampp\mysql\bin` vào biến môi trường `PATH` để gõ `mysql` thay cho cả đường dẫn dài.

## Chạy bản web demo

Bản web chỉ là lớp hiển thị: mọi thao tác ghi đều `CALL sp_...` (xem bảng trong `web/action.php`), không `INSERT/UPDATE` thẳng vào bảng. Khi vi phạm luật, trang hiện **nguyên văn** thông báo của procedure (vd `BR6: Vị trí đã hết chỗ`).

1. Bật MySQL trong XAMPP và dựng DB như bước 4 ở trên.
2. Từ thư mục gốc repo:
   ```bat
   C:\xampp\php\php.exe -S localhost:8000 -t web
   ```
3. Mở <http://localhost:8000>, đăng nhập bằng một tài khoản demo (trang đăng nhập có liệt kê), mật khẩu `123456`.

Hướng dẫn chi tiết cho Windows, kể cả xử lý lỗi thường gặp: [`web/README.md`](web/README.md).

Mặc định kết nối `root` không mật khẩu tới `nhom9_csdl` trên `127.0.0.1:3306` (cấu hình XAMPP). Khác thì đặt biến môi trường `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASS`, `DB_NAME` trước khi chạy lệnh trên. Không cần Internet: CSS viết sẵn trong `web/style.css`.

**Kịch bản demo gợi ý** (mở 2 trình duyệt hoặc 1 cửa sổ ẩn danh để đăng nhập 2 người):

| Bước | Ai | Làm gì | Luật thấy được |
|---|---|---|---|
| 1 | Người mới | Đăng ký → Hồ sơ: thêm kỹ năng (thử mức 6) | FR01, BR8 |
| 2 | `an.nguyen@demo.vn` | Dự án → Tạo dự án (thử bỏ trống lĩnh vực) → tab Vị trí: tạo vị trí 1 chỗ, thêm kỹ năng yêu cầu | BR4, FR03, FR04 |
| 3 | Người mới | Trang chủ: thấy gợi ý → Xem / ứng tuyển, nộp 2 lần | FR05, FR06 |
| 4 | `cuong.le@demo.vn` | Ứng tuyển cùng vị trí | |
| 5 | `an.nguyen` | tab Duyệt đơn: chấp nhận người mới, rồi chấp nhận Cường | BR6 (hết chỗ) |
| 6 | `an.nguyen` | tab Công việc: tạo việc, giao cho Cường (chưa là thành viên), giao cho người mới | BR7 |
| 7 | Người mới | Đổi việc sang `done` → tab Tổng quan thấy tiến độ 100% | FR09, FR10 |
| 8 | `an.nguyen` | tab Thành viên: bấm rời dự án, rồi gửi yêu cầu bàn giao cho người mới | FR08, FR12 |
| 9 | Người mới | Trang chủ: Nhận bàn giao → thành owner; `an.nguyen` giờ rời được | FR12, BR2 |

Dự án *Phân tích dữ liệu khảo sát sinh viên* (id 3) trong seed hiện cảnh báo đình trệ ở tab Tổng quan (FR11). Duyệt đồng thời thật vẫn demo bằng `tests/test_concurrent_accept.bat`.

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
| **Ít nhất** một owner, ít nhất một lĩnh vực (BR2, BR4) | Procedure tạo dự án / bàn giao / rời dự án + trigger `trg_project_member_bu/_bd`, `trg_*_domain_bd` | ✅ |
| BR7: thành viên, vị trí, task cùng dự án | Trigger `BEFORE INSERT/UPDATE` | ✅ |
| BR6, BR13: không vượt `slots` khi duyệt đồng thời | `SELECT … FOR UPDATE` trong `sp_accept_application` + trigger | ✅ |
| BR9: quyền owner | Kiểm tra `p_actor_id` trong `sp_` | ✅ |
| Đổi trạng thái kèm ghi lịch sử và đóng vị trí, cùng một giao dịch | `sp_change_project_status` | ✅ |
| `progress_percent`, `remaining_slots` (thuộc tính suy diễn) | View `v_project_progress`, `v_position_slots`, `v_project_staffing` | ✅ |

**Vì sao không dùng partial unique index?** MariaDB/MySQL không hỗ trợ `CREATE UNIQUE INDEX … WHERE …`. Nhóm thay bằng một cột sinh có giá trị `1` khi dòng cần kiểm tra duy nhất và `NULL` trong mọi trường hợp còn lại. Chỉ mục `UNIQUE` bỏ qua các giá trị `NULL`, nên kết quả tương đương partial index.

## Luồng demo

Tạo tài khoản và khai báo kỹ năng (A) → tạo dự án và mở vị trí (B, C) → xem gợi ý và nộp đơn (A, C) → duyệt đơn, kèm demo duyệt đồng thời (C, E) → giao và hoàn thành task, xem tiến độ (D) → bàn giao owner (E).
