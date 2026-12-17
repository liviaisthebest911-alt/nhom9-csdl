# CoLab — Hệ thống kết nối nhân sự và quản lý cộng tác dự án đa ngành

Bài tập lớn cuối kỳ học phần **Cơ sở dữ liệu** của **Nhóm 9**, Khoa Toán – Cơ – Tin học, Trường ĐH KHTN – ĐHQGHN.

CoLab gồm hai phần:

- **Cơ sở dữ liệu MariaDB** (`sql/`): 16 bảng đạt BCNF, cài theo đúng thiết kế trong báo cáo [`docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf`](docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf). **Mọi luật nghiệp vụ nằm trong CSDL**: `CHECK`, `UNIQUE` trên cột sinh, trigger, stored procedure có transaction.
- **Bản web demo** (`web/`): PHP thuần, chỉ là lớp hiển thị. Web đọc dữ liệu bằng `SELECT` và ghi dữ liệu bằng `CALL sp_...`. Khi một thao tác vi phạm luật, web hiện **nguyên văn** thông báo của CSDL, ví dụ `BR6: Vị trí đã hết chỗ`.

> **Chạy nhanh** (MySQL của XAMPP đã bật và **chưa có** database `nhom9_csdl`), từ thư mục gốc repo:
>
> | | Ubuntu | Windows (cmd) |
> |---|---|---|
> | Dựng DB lần đầu | `sudo /opt/lampp/manager-linux-x64.run   /opt/lampp/bin/mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"` | `C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"` |
> | Chạy web | `/opt/lampp/bin/php -S localhost:8000 -t web` | `C:\xampp\php\php.exe -S localhost:8000 -t web` |
>
> Mở <http://localhost:8000> và đăng nhập `thaolinh.tran@demo.vn` / `123456`. Nếu database **đã có**, đừng chạy lệnh dựng DB: đọc [mục 5](#5-database) trước.

## Mục lục

1. [Giới thiệu dự án](#1-giới-thiệu-dự-án)
2. [Yêu cầu môi trường](#2-yêu-cầu-môi-trường)
3. [Hướng dẫn chạy trên Ubuntu](#3-hướng-dẫn-chạy-trên-ubuntu)
4. [Hướng dẫn chạy trên Windows](#4-hướng-dẫn-chạy-trên-windows)
5. [Database](#5-database)
6. [Hướng dẫn sử dụng](#6-hướng-dẫn-sử-dụng)
7. [Troubleshooting](#7-troubleshooting)
8. [Dành cho thành viên nhóm](#8-dành-cho-thành-viên-nhóm)

---

## 1. Giới thiệu dự án

### 1.1. Mục tiêu

Sinh viên ở nhiều ngành khác nhau (công nghệ, thiết kế, truyền thông, dữ liệu…) cần tìm người phù hợp để cùng làm dự án. CoLab giúp:

- **người có dự án**: đăng dự án, mở các vị trí cần người kèm kỹ năng yêu cầu, duyệt đơn, giao việc và theo dõi tiến độ;
- **người muốn tham gia**: khai báo kỹ năng, nhận gợi ý vị trí theo mức độ phù hợp, nộp đơn ứng tuyển.

Trọng tâm của đồ án là **thiết kế và cài đặt CSDL**: mọi ràng buộc mà khóa chính/khóa ngoại không diễn tả được (mục 6.4 báo cáo) đều được cài ngay trong MariaDB, kể cả khi hai người duyệt đơn cùng lúc.

### 1.2. Chức năng chính

| Nhóm chức năng | Nội dung |
|---|---|
| Tài khoản, hồ sơ | Đăng ký, đăng nhập, sửa hồ sơ; khai báo kỹ năng mức 1–5; xem hồ sơ người khác |
| Dự án, lĩnh vực | Tạo/sửa dự án, gắn một hoặc nhiều lĩnh vực; tìm dự án theo từ khóa, lĩnh vực, kỹ năng, trạng thái; đổi trạng thái dự án và lưu lịch sử |
| Vị trí tuyển, ứng tuyển | Mở vị trí kèm số chỗ và kỹ năng yêu cầu; gợi ý vị trí theo % phù hợp; so kỹ năng của tôi với yêu cầu; nộp/rút đơn; duyệt/từ chối đơn, không bao giờ vượt số chỗ |
| Công việc, tiến độ | Tạo việc, giao/bỏ giao cho thành viên, bảng Kanban, % tiến độ dự án, cảnh báo dự án đình trệ, việc quá hạn/sắp hạn |
| Thành viên, owner | Danh sách thành viên, kết thúc đảm nhiệm vị trí, rời dự án, gửi/nhận/hủy yêu cầu bàn giao quyền owner |
| Thông báo | Chuông thông báo: đơn chờ duyệt, kết quả đơn, bàn giao, việc quá hạn, dự án đình trệ |

### 1.3. Công nghệ sử dụng

| Thành phần | Công nghệ | Ghi chú |
|---|---|---|
| CSDL | MariaDB (đi kèm XAMPP) | Trigger, stored procedure, view, cột sinh `STORED`, `CHECK` |
| Ứng dụng web | PHP thuần + PDO (`pdo_mysql`) | Không framework, không Composer |
| Giao diện | HTML, CSS, JavaScript tự viết | Không thư viện ngoài, không CDN. Icon và biểu đồ là SVG tự vẽ; font Be Vietnam Pro và JetBrains Mono (giấy phép OFL) có sẵn trong `web/fonts/`. **Chạy được khi không có Internet.** |
| Máy chủ khi chạy local | PHP built-in server (`php -S`) của XAMPP | Không cần cấu hình Apache cho web |
| Quản trị CSDL (tùy chọn) | phpMyAdmin đi kèm XAMPP | Xem dữ liệu, import SQL |

### 1.4. Cấu trúc thư mục

```
nhom9-csdl/
├── README.md                      # tài liệu này
├── CONVENTIONS.md                 # quy ước code SQL và hợp đồng giữa các gói (bắt buộc đọc trước khi sửa SQL)
├── CLAUDE.md                      # tóm tắt kiến trúc cho trợ lý AI
├── docs/
│   └── bao-cao-phan-tich-thiet-ke-CSDL.pdf   # báo cáo phân tích thiết kế
├── sql/
│   ├── 00_run_all.sql             # dựng lại TOÀN BỘ DB: XÓA nhom9_csdl cũ rồi nạp các file dưới
│   ├── 10_A_schema.sql … 50_E_schema.sql     # tạo 16 bảng, theo thứ tự khóa ngoại A → E
│   ├── 61_A_logic.sql … 65_E_logic.sql       # trigger, procedure, function, view của từng gói
│   ├── 90_seed.sql                # dữ liệu mẫu chung (tests/ dựa vào dữ liệu này)
│   └── 95_demo_data.sql           # dữ liệu demo bổ sung cho web
├── tests/
│   ├── test_schema_constraints.sql   # 12 ràng buộc mức bảng (12 dòng ERROR là đúng)
│   ├── test_scenarios.sql            # 3 tình huống liên gói, tự chấm PASS/FAIL (49 kiểm tra)
│   ├── test_logic.sql                # logic từng gói A–E, tự chấm PASS/FAIL (107 kiểm tra)
│   ├── test_concurrent_accept.bat    # duyệt đơn đồng thời thật bằng 2 phiên (chỉ Windows)
│   ├── demo_flow.sql                 # luồng demo chạy một lần bằng MySQL CLI
│   └── demo_phpmyadmin.sql           # kịch bản demo từng khối trên phpMyAdmin
└── web/                           # bản web demo
    ├── lib.php                    # kết nối DB, gọi procedure, khung trang, icon, biểu đồ, thông báo
    ├── action.php                 # MỌI thao tác ghi: bảng ánh xạ act → sp_...
    ├── login.php, register.php, logout.php
    ├── index.php                  # Tổng quan
    ├── projects.php, project.php  # danh sách dự án; không gian dự án 5 tab
    ├── positions.php, position.php# danh sách vị trí tuyển; chi tiết vị trí
    ├── applications.php, tasks.php, profile.php
    ├── style.css, css/, app.js    # giao diện
    ├── fonts/                     # font đóng gói sẵn
    └── README.md                  # hướng dẫn riêng cho web (Windows + XAMPP)
```

### 1.5. Phân công theo gói

| Gói | Nội dung | Bảng | File |
|---|---|---|---|
| **A** | Hồ sơ, kỹ năng cá nhân, gợi ý vị trí | `users`, `skill`, `user_skill` | `10_A_schema`, `61_A_logic` |
| **B** | Dự án, lĩnh vực, tìm kiếm; ghép file và chạy thử | `domain`, `skill_domain`, `project`, `project_domain` | `20_B_schema`, `62_B_logic`, `00_run_all`, `web/lib.php` |
| **C** | Vị trí tuyển, chỗ trống, ứng tuyển, duyệt đơn và kiểm thử đồng thời | `positions`, `position_skill_requirement`, `application` | `30_C_schema`, `63_C_logic` |
| **D** | Công việc, tiến độ, cảnh báo đình trệ, lịch sử trạng thái | `task`, `task_assignment`, `project_status_history` | `40_D_schema`, `64_D_logic` |
| **E** | Thành viên, đảm nhiệm, rời dự án, bàn giao owner | `project_member`, `position_assignment`, `project_handover` | `50_E_schema`, `65_E_logic` |

---

## 2. Yêu cầu môi trường

| Thành phần | Yêu cầu tối thiểu | Đã chạy thử với | Căn cứ |
|---|---|---|---|
| MariaDB | **≥ 10.4** | 10.4.32 (đi kèm XAMPP) | `CONVENTIONS.md` mục 1: không dùng tính năng chỉ có từ 10.5 trở lên |
| PHP | **≥ 7.4** | 8.2.12 (đi kèm XAMPP) | Code web dùng arrow function `fn() =>` (có từ PHP 7.4) |
| Extension PHP | `pdo_mysql`, `mbstring`, `session` | Bật sẵn trong XAMPP | `lib.php` kết nối bằng PDO; dùng `mb_substr`, `mb_strtolower`, `mb_strtoupper` |
| XAMPP | Bản có PHP ≥ 7.4 và MariaDB ≥ 10.4 | Bản có PHP 8.2.12 | Mọi bản XAMPP 8.x đều đạt |
| Git | Bản bất kỳ | | Để clone repo |
| Trình duyệt | Chrome, Edge hoặc Firefox bản mới | | |

> **MySQL thay cho MariaDB:** nhóm chỉ phát triển và kiểm thử trên MariaDB. XAMPP Control Panel ghi là "MySQL" nhưng thực chất chạy MariaDB, nên dùng XAMPP là đúng yêu cầu. Nhóm **chưa kiểm thử** trên MySQL Server của Oracle.

### 2.1. Cài XAMPP trên Ubuntu

1. Tải bộ cài **XAMPP for Linux** (file `xampp-linux-x64-<phiên bản>-installer.run`) tại <https://www.apachefriends.org/>.
2. Cấp quyền chạy và cài (XAMPP luôn cài vào `/opt/lampp`):
   ```bash
   cd ~/Downloads
   chmod +x xampp-linux-x64-*-installer.run
   sudo ./xampp-linux-x64-*-installer.run
   ```
3. Kiểm tra phiên bản:
   ```bash
   /opt/lampp/bin/php -v
   /opt/lampp/bin/mysql --version
   ```

> Trên Ubuntu, luôn gọi đúng chương trình của XAMPP bằng **đường dẫn đầy đủ** `/opt/lampp/bin/mysql` và `/opt/lampp/bin/php`. Lệnh `mysql` hay `php` trần có thể là bản khác do Ubuntu cài (hoặc không tồn tại) và sẽ không nối được tới MySQL của XAMPP.

### 2.2. Cài XAMPP trên Windows

1. Tải bộ cài **XAMPP for Windows** tại <https://www.apachefriends.org/> và cài vào thư mục mặc định **`C:\xampp`**. Khi chọn thành phần, cần có ít nhất **Apache, MySQL, PHP, phpMyAdmin**.
2. Nếu Windows hỏi quyền mạng (Windows Defender Firewall) cho Apache/MySQL, chọn **Allow access**, mạng **Private** là đủ.
3. Cài [Git for Windows](https://git-scm.com/download/win) nếu máy chưa có.
4. Kiểm tra phiên bản trong **Command Prompt** (cmd):
   ```bat
   C:\xampp\php\php.exe -v
   C:\xampp\mysql\bin\mysql --version
   ```

> Nếu cài XAMPP vào thư mục khác `C:\xampp`, thay `C:\xampp` trong mọi lệnh của README bằng đúng thư mục đã cài.

---

## 3. Hướng dẫn chạy trên Ubuntu

> Mọi lệnh dưới đây chạy trong **Terminal**, và **từ thư mục gốc repo** (thư mục chứa `sql/` và `web/`), vì `00_run_all.sql` nạp các file con bằng đường dẫn tương đối `sql/...`.

### 3.1. Clone repository

```bash
git clone https://github.com/liviaisthebest911-alt/nhom9-csdl.git
cd nhom9-csdl
```

Đã có repo thì chỉ cần `cd` vào thư mục repo rồi chạy `git pull` để lấy bản mới nhất.

### 3.2. Khởi động XAMPP

```bash
sudo /opt/lampp/lampp start
```

Kết quả đúng có các dòng `XAMPP: Starting Apache...ok.` và `XAMPP: Starting MySQL...ok.`

- Chỉ cần MySQL (không dùng phpMyAdmin): `sudo /opt/lampp/lampp startmysql`
- Dừng XAMPP: `sudo /opt/lampp/lampp stop`
- Bảng điều khiển đồ họa: `sudo /opt/lampp/manager-linux-x64.run`

### 3.3. Kiểm tra Apache và MySQL

```bash
sudo /opt/lampp/lampp status
/opt/lampp/bin/mysql -u root -e "SELECT VERSION();"
```

- Lệnh `status` phải báo Apache và MySQL đang chạy (`is running`).
- Lệnh thứ hai phải in ra phiên bản dạng `10.4.xx-MariaDB`.
- Apache chạy đúng thì <http://localhost> mở được trang chào của XAMPP, và phpMyAdmin nằm ở <http://localhost/phpmyadmin>.

### 3.4. Tạo hoặc import database

**Bước 1: kiểm tra database đã tồn tại chưa.**

```bash
/opt/lampp/bin/mysql -u root -e "SHOW DATABASES LIKE 'nhom9_csdl';"
```

| Kết quả | Làm gì |
|---|---|
| Không in ra gì | Chưa có DB. Làm bước 2. |
| In ra `nhom9_csdl` | **Đã có DB. Dừng lại, không chạy bước 2.** Đọc [mục 5.4](#54-sao-lưu-và-khôi-phục) và [mục 5.5](#55-import-lại-khi-đã-có-database) trước. |

**Bước 2 (chỉ khi chưa có DB): import lần đầu.**

```bash
/opt/lampp/bin/mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
```

Dòng cuối phải là `OK: nhom9_csdl da duoc dung lai`. Cách kiểm tra lại kết quả: xem [mục 5.3](#53-import-lần-đầu).

### 3.5. Cấu hình kết nối database

Web đọc cấu hình từ **biến môi trường**. Biến nào không đặt thì dùng giá trị mặc định ở đầu `web/lib.php`, đúng với cấu hình gốc của XAMPP:

| Biến | Mặc định | Ý nghĩa |
|---|---|---|
| `DB_HOST` | `127.0.0.1` | Máy chủ MySQL |
| `DB_PORT` | `3306` | Cổng MySQL |
| `DB_NAME` | `nhom9_csdl` | Tên database |
| `DB_USER` | `root` | Tài khoản MySQL |
| `DB_PASS` | *(rỗng)* | Mật khẩu |

XAMPP để nguyên cấu hình gốc thì **không cần đặt gì**. Khi cần đổi, ghi biến ngay trước lệnh chạy web (chỉ có tác dụng cho lệnh đó):

```bash
DB_PASS='matkhaucuaban' DB_PORT=3307 /opt/lampp/bin/php -S localhost:8000 -t web
```

Không cần sửa file cấu hình nào và không có file `.env`.

### 3.6. Chạy ứng dụng bằng PHP của XAMPP

```bash
/opt/lampp/bin/php -S localhost:8000 -t web
```

Thấy dòng `PHP 8.x.x Development Server (http://localhost:8000) started` là được. **Giữ nguyên cửa sổ Terminal này** trong lúc dùng web. Muốn tắt thì bấm `Ctrl + C`.

### 3.7. Truy cập website và lỗi thường gặp

Mở trình duyệt vào **<http://localhost:8000>** và đăng nhập (xem [mục 6.1](#61-đăng-nhập-và-đăng-ký)).

| Hiện tượng | Cách xử lý |
|---|---|
| `XAMPP: Another MySQL daemon is already running.` | MySQL/MariaDB của Ubuntu đang chiếm cổng 3306. Xem dịch vụ nào đang chiếm: `sudo ss -ltnp \| grep 3306`. Tạm dừng nó: `sudo systemctl stop mysql` (hoặc `mariadb`) rồi khởi động lại XAMPP. |
| `XAMPP: Another web server is already running.` | Apache của Ubuntu đang chiếm cổng 80. Tạm dừng: `sudo systemctl stop apache2`. Lỗi này chỉ ảnh hưởng phpMyAdmin; web demo chạy bằng `php -S` vẫn dùng được. |
| `ERROR 2002 (HY000): Can't connect to local server through socket '/run/mysqld/mysqld.sock'` | Đang dùng nhầm lệnh `mysql` của Ubuntu. Dùng `/opt/lampp/bin/mysql`. |
| `mysql: command not found` / `php: command not found` | Như trên: gọi bằng đường dẫn đầy đủ `/opt/lampp/bin/...`. |
| `Failed to listen on localhost:8000 (reason: Address already in use)` | Cổng 8000 đang bận. Đổi cổng: `/opt/lampp/bin/php -S localhost:8080 -t web` rồi mở <http://localhost:8080>. |

Các lỗi khác xem [mục 7](#7-troubleshooting).

---

## 4. Hướng dẫn chạy trên Windows

> Lệnh dưới đây viết cho **Command Prompt (cmd)**. Chỗ nào PowerShell khác cmd thì có ghi riêng. Luôn chạy **từ thư mục gốc repo** (thư mục chứa `sql\` và `web\`), không chạy từ trong `web\`.

### 4.1. Clone repository

```bat
cd %USERPROFILE%\Documents
git clone https://github.com/liviaisthebest911-alt/nhom9-csdl.git
cd nhom9-csdl
```

Đã có repo thì chỉ cần `cd` vào thư mục repo rồi chạy `git pull`.

### 4.2. Mở XAMPP Control Panel

Mở **XAMPP Control Panel** từ Start Menu (hoặc chạy `C:\xampp\xampp-control.exe`).

### 4.3. Khởi động Apache và MySQL

1. Bấm **Start** ở dòng **MySQL**. Khi chạy đúng, chữ "MySQL" chuyển nền xanh và cột **Port(s)** hiện `3306`.
2. Bấm **Start** ở dòng **Apache** nếu muốn dùng phpMyAdmin. Web demo chạy bằng `php -S` nên **không cần** Apache.
3. Kiểm tra MySQL trong cmd:
   ```bat
   C:\xampp\mysql\bin\mysql -u root -e "SELECT VERSION();"
   ```
   Phải in ra phiên bản dạng `10.4.xx-MariaDB`. Nếu bật Apache thì <http://localhost/phpmyadmin> mở được phpMyAdmin.

> Ghi nhớ cổng ở cột **Port(s)** của MySQL. Nếu khác `3306`, làm thêm [mục 5.6](#56-mysql-chạy-ở-cổng-khác-3306).

### 4.4. Cấu hình database

**Bước 1: kiểm tra database đã tồn tại chưa.** Làm một trong hai cách:

- **MySQL CLI:**
  ```bat
  C:\xampp\mysql\bin\mysql -u root -e "SHOW DATABASES LIKE 'nhom9_csdl';"
  ```
- **phpMyAdmin:** mở <http://localhost/phpmyadmin>, nhìn cột bên trái xem có `nhom9_csdl` không.

Nếu **đã có** `nhom9_csdl`, **dừng lại**: đọc [mục 5.4](#54-sao-lưu-và-khôi-phục) và [mục 5.5](#55-import-lại-khi-đã-có-database) trước.

**Bước 2 (chỉ khi chưa có DB): import lần đầu.** Chọn **một** trong hai cách:

- **Cách A, MySQL CLI (khuyên dùng):** một lệnh nạp đủ mọi file:
  ```bat
  C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
  ```
  Dòng cuối phải là `OK: nhom9_csdl da duoc dung lai`.
- **Cách B, phpMyAdmin:** tạo DB rồi import lần lượt 12 file, các bước ở [mục 5.3](#53-import-lần-đầu).

### 4.5. Cấu hình biến DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASS

Ý nghĩa và giá trị mặc định của các biến giống [mục 3.5](#35-cấu-hình-kết-nối-database). XAMPP để nguyên cấu hình gốc thì **không cần đặt gì**.

Khi cần đổi (ví dụ root có mật khẩu, hoặc MySQL chạy cổng 3307), đặt biến **trong cùng cửa sổ** rồi mới chạy web. Biến chỉ có tác dụng trong cửa sổ đó:

- **cmd:**
  ```bat
  set DB_PASS=matkhaucuaban
  set DB_PORT=3307
  C:\xampp\php\php.exe -S localhost:8000 -t web
  ```
- **PowerShell:**
  ```powershell
  $env:DB_PASS = "matkhaucuaban"
  $env:DB_PORT = "3307"
  C:\xampp\php\php.exe -S localhost:8000 -t web
  ```

### 4.6. Chạy ứng dụng bằng PHP CLI của XAMPP

```bat
C:\xampp\php\php.exe -S localhost:8000 -t web
```

Thấy dòng `Development Server (http://localhost:8000) started` là được. **Giữ nguyên cửa sổ này** trong lúc dùng web. Muốn tắt thì bấm `Ctrl + C`.

**Cách khác, chạy bằng Apache của XAMPP:** chép thư mục `web` vào `C:\xampp\htdocs\` và đổi tên thành `nhom9`, rồi mở <http://localhost/nhom9>. Cách này **không đọc biến môi trường** ở mục 4.5, và mỗi lần sửa code phải chép lại. Vì vậy khi phát triển nên dùng `php -S`. Chi tiết xem [`web/README.md`](web/README.md) mục 8.

### 4.7. Truy cập website và lỗi thường gặp

Mở trình duyệt vào **<http://localhost:8000>** và đăng nhập (xem [mục 6.1](#61-đăng-nhập-và-đăng-ký)).

| Hiện tượng | Cách xử lý |
|---|---|
| `'C:\xampp\php\php.exe' is not recognized…` | XAMPP không nằm ở `C:\xampp`. Tìm đúng thư mục cài rồi thay đường dẫn trong lệnh. |
| MySQL bấm Start rồi tắt ngay; log của Control Panel báo cổng 3306 đang bị dùng | Có một MySQL khác (thường là MySQL Server cài riêng) đang chiếm cổng. Tìm tiến trình đó: `netstat -ano \| findstr :3306`, rồi dừng dịch vụ đó trong `services.msc`. Hoặc để XAMPP chạy cổng khác và làm theo [mục 5.6](#56-mysql-chạy-ở-cổng-khác-3306). |
| Apache không Start được, log báo cổng 80/443 đang bận | Chỉ ảnh hưởng phpMyAdmin; web demo chạy bằng `php -S` vẫn dùng được. Tìm tiến trình đang chiếm cổng: `netstat -ano \| findstr :80`. |
| `Error: MySQL shutdown unexpectedly` | Bấm nút **Logs** để xem nguyên nhân. **Không xóa** thư mục `C:\xampp\mysql\data` khi chưa sao lưu: đó là nơi chứa toàn bộ database. |
| `Failed to listen on localhost:8000` | Cổng 8000 đang bận. Dùng `-S localhost:8080` rồi mở <http://localhost:8080>. |

Các lỗi khác xem [mục 7](#7-troubleshooting). Hướng dẫn riêng cho web trên Windows: [`web/README.md`](web/README.md).

> **Mẹo:** thêm `C:\xampp\mysql\bin` và `C:\xampp\php` vào biến môi trường `PATH` để gõ `mysql`, `php` thay cho đường dẫn dài. Nút **Shell** trong XAMPP Control Panel cũng mở sẵn một cửa sổ lệnh như vậy.

---

## 5. Database

### 5.1. Tổng quan

| Thuộc tính | Giá trị |
|---|---|
| Tên database | `nhom9_csdl` |
| Bảng mã | `utf8mb4`, collation `utf8mb4_unicode_ci` |
| Bảng | 16 bảng, đạt BCNF |
| View | 4: `v_position_slots`, `v_project_progress`, `v_project_staffing`, `v_project_members` |
| Procedure / function | 51 procedure (41 `sp_*` dùng trực tiếp, 10 `hp_*` dùng nội bộ giữa các gói) và 1 function (`fn_position_filled`) |
| Trigger | 12 |

**Các bảng chính**

| Bảng | Gói | Nội dung |
|---|---|---|
| `users` | A | Người dùng: email, mật khẩu đã băm (bcrypt), họ tên, giới thiệu |
| `skill` | A | Danh mục kỹ năng |
| `user_skill` | A | Kỹ năng của từng người, mức 1–5 |
| `domain` | B | Danh mục lĩnh vực |
| `skill_domain` | B | Kỹ năng thuộc lĩnh vực nào |
| `project` | B | Dự án và trạng thái (`planning`, `active`, `paused`, `completed`, `cancelled`) |
| `project_domain` | B | Lĩnh vực của dự án (ít nhất một) |
| `positions` | C | Vị trí cần tuyển: số chỗ (`slots`), mở/đóng |
| `position_skill_requirement` | C | Kỹ năng và mức tối thiểu mà vị trí yêu cầu |
| `application` | C | Đơn ứng tuyển và trạng thái |
| `task` | D | Công việc của dự án, hạn chót, trạng thái |
| `task_assignment` | D | Ai được giao việc nào |
| `project_status_history` | D | Lịch sử đổi trạng thái dự án |
| `project_member` | E | Thành viên dự án, vai trò owner/member |
| `position_assignment` | E | Ai đang đảm nhiệm vị trí nào |
| `project_handover` | E | Yêu cầu bàn giao quyền owner |

Dữ liệu sau khi import lần đầu (`90_seed.sql` + `95_demo_data.sql`): 24 tài khoản (gồm tài khoản hệ thống `system@nhom9.local`), 11 dự án ở đủ 5 trạng thái, 28 vị trí, 44 đơn ứng tuyển, 33 công việc.

> **`sql/00_run_all.sql` có câu `DROP DATABASE IF EXISTS nhom9_csdl`.** Chạy file này khi đã có `nhom9_csdl` thì **toàn bộ dữ liệu hiện có bị xóa**. Vì vậy README chỉ dùng nó cho lần import đầu tiên (khi chưa có DB), hoặc sau khi đã sao lưu ([mục 5.5](#55-import-lại-khi-đã-có-database)).

### 5.2. Kiểm tra database đã tồn tại

| | Lệnh |
|---|---|
| Ubuntu | `/opt/lampp/bin/mysql -u root -e "SHOW DATABASES LIKE 'nhom9_csdl';"` |
| Windows | `C:\xampp\mysql\bin\mysql -u root -e "SHOW DATABASES LIKE 'nhom9_csdl';"` |
| phpMyAdmin | Nhìn cột bên trái của <http://localhost/phpmyadmin> |

Không in ra gì nghĩa là chưa có DB. Muốn biết DB đang có bao nhiêu dữ liệu (để quyết định có cần sao lưu không), xem số dòng của các bảng chính (Ubuntu thay `C:\xampp\mysql\bin\mysql` bằng `/opt/lampp/bin/mysql`):

```bat
C:\xampp\mysql\bin\mysql -u root nhom9_csdl -e "SELECT (SELECT COUNT(*) FROM users) AS users, (SELECT COUNT(*) FROM project) AS projects, (SELECT COUNT(*) FROM application) AS applications;"
```

Ngay sau khi import lần đầu, kết quả là `24 | 11 | 44`. Số lớn hơn nghĩa là đã có dữ liệu được thêm từ web hoặc từ file test.

### 5.3. Import lần đầu

**Chỉ làm khi [mục 5.2](#52-kiểm-tra-database-đã-tồn-tại) cho thấy chưa có `nhom9_csdl`.**

**Cách A, MySQL CLI (khuyên dùng, cả Ubuntu và Windows):** chạy từ thư mục gốc repo.

| | Lệnh |
|---|---|
| Ubuntu | `/opt/lampp/bin/mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"` |
| Windows | `C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"` |

- Dòng cuối phải là `OK: nhom9_csdl da duoc dung lai`.
- **Bắt buộc giữ `--default-character-set=utf8mb4`**, nếu thiếu thì tiếng Việt bị lỗi font.
- **Bắt buộc giữ `--abort-source-on-error`**, để lệnh dừng ngay tại file/dòng lỗi. Nếu thiếu, `source` vẫn chạy tiếp sau lỗi và **vẫn in dòng OK** ở cuối.

**Cách B, phpMyAdmin:** phpMyAdmin **không chạy được** `00_run_all.sql`, vì file này dùng lệnh `SOURCE` của MySQL CLI. Thay vào đó, tạo DB rồi import từng file:

1. Mở <http://localhost/phpmyadmin> → tab **Databases** (Cơ sở dữ liệu).
2. Ô tên database nhập `nhom9_csdl`, ô collation chọn **`utf8mb4_unicode_ci`** → **Create**.
3. Bấm vào `nhom9_csdl` ở cột trái → tab **Import** → **Choose File** → chọn file → bấm **Import** (Thực hiện) ở cuối trang.
4. Lặp lại bước 3 lần lượt cho **12 file theo đúng thứ tự** sau, mỗi file phải báo thành công rồi mới sang file tiếp:

   | # | File | # | File |
   |---|---|---|---|
   | 1 | `sql/10_A_schema.sql` | 7 | `sql/62_B_logic.sql` |
   | 2 | `sql/20_B_schema.sql` | 8 | `sql/63_C_logic.sql` |
   | 3 | `sql/30_C_schema.sql` | 9 | `sql/64_D_logic.sql` |
   | 4 | `sql/40_D_schema.sql` | 10 | `sql/65_E_logic.sql` |
   | 5 | `sql/50_E_schema.sql` | 11 | `sql/90_seed.sql` |
   | 6 | `sql/61_A_logic.sql` | 12 | `sql/95_demo_data.sql` |

   Nếu một file báo lỗi, đừng import tiếp file sau. Đọc thông báo lỗi và xem [mục 7](#7-troubleshooting).

**Kiểm tra sau khi import** (áp dụng cho cả hai cách). Chạy câu sau trong tab **SQL** của phpMyAdmin, hoặc qua CLI như mục 5.2:

```sql
SELECT
  (SELECT COUNT(*) FROM information_schema.TABLES   WHERE TABLE_SCHEMA = 'nhom9_csdl' AND TABLE_TYPE = 'BASE TABLE') AS so_bang,
  (SELECT COUNT(*) FROM information_schema.VIEWS    WHERE TABLE_SCHEMA = 'nhom9_csdl') AS so_view,
  (SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'nhom9_csdl') AS so_procedure_function,
  (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = 'nhom9_csdl') AS so_trigger,
  (SELECT COUNT(*) FROM nhom9_csdl.users) AS so_user;
```

Kết quả đúng: `16 | 4 | 52 | 12 | 24`.

### 5.4. Sao lưu và khôi phục

**Luôn sao lưu trước khi import lại, chạy file test, hoặc làm bất cứ việc gì có thể làm mất dữ liệu.** Thư mục `backup/` đã nằm trong `.gitignore` nên file sao lưu không bị commit nhầm.

**Sao lưu** (từ thư mục gốc repo):

- **Ubuntu:**
  ```bash
  mkdir -p backup
  /opt/lampp/bin/mysqldump -u root --default-character-set=utf8mb4 --routines --triggers --single-transaction --result-file=backup/nhom9_csdl_$(date +%Y%m%d_%H%M).sql nhom9_csdl
  ls -lh backup/
  ```
- **Windows** (cmd hoặc PowerShell; đổi tên file mỗi lần để không ghi đè bản cũ):
  ```bat
  mkdir backup
  C:\xampp\mysql\bin\mysqldump -u root --default-character-set=utf8mb4 --routines --triggers --single-transaction --result-file=backup\nhom9_csdl_ngay_thang.sql nhom9_csdl
  dir backup
  ```

Giải thích: `--routines` và `--triggers` để sao lưu **cả procedure, function, trigger** (thiếu thì bản sao lưu mất toàn bộ logic nghiệp vụ). `--result-file` ghi đúng bảng mã; **trên PowerShell đừng dùng `>` thay cho `--result-file`**, vì `>` của PowerShell 5 ghi file UTF-16 và làm hỏng bản sao lưu. File sao lưu hợp lệ có dung lượng vài trăm KB và chứa các dòng `CREATE ... PROCEDURE`.

**Khôi phục vào một database mới**, không đụng tới `nhom9_csdl` đang dùng. Câu `CREATE DATABASE` sẽ báo lỗi nếu tên đã tồn tại, nên không thể ghi đè nhầm:

- **Ubuntu:**
  ```bash
  /opt/lampp/bin/mysql -u root -e "CREATE DATABASE nhom9_csdl_khoiphuc CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
  /opt/lampp/bin/mysql -u root nhom9_csdl_khoiphuc --default-character-set=utf8mb4 -e "source backup/<ten-file>.sql"
  DB_NAME=nhom9_csdl_khoiphuc /opt/lampp/bin/php -S localhost:8000 -t web
  ```
- **Windows (cmd):**
  ```bat
  C:\xampp\mysql\bin\mysql -u root -e "CREATE DATABASE nhom9_csdl_khoiphuc CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
  C:\xampp\mysql\bin\mysql -u root nhom9_csdl_khoiphuc --default-character-set=utf8mb4 -e "source backup/<ten-file>.sql"
  set DB_NAME=nhom9_csdl_khoiphuc
  C:\xampp\php\php.exe -S localhost:8000 -t web
  ```

Dòng cuối của mỗi khối chạy web trên bản khôi phục, để kiểm tra bản sao lưu dùng được.

### 5.5. Import lại khi đã có database

Chạy lại `00_run_all.sql` sẽ **xóa** `nhom9_csdl` hiện tại và nạp lại dữ liệu mẫu từ đầu. **Mọi dữ liệu tạo thêm từ web hoặc từ file test đều mất.**

- **Đang có dữ liệu cần giữ:** **không import lại.** Cứ tiếp tục dùng DB hiện có. Nếu cần dữ liệu mẫu sạch để thử, khôi phục một bản sao lưu cũ vào DB mới như [mục 5.4](#54-sao-lưu-và-khôi-phục).
- **Chỉ có dữ liệu thử, cần dữ liệu mẫu sạch** (ví dụ trước buổi demo, hoặc trước khi chạy lại test): làm **đủ** các bước sau:
  1. Sao lưu theo [mục 5.4](#54-sao-lưu-và-khôi-phục) và kiểm tra file sao lưu không rỗng.
  2. Báo cho người đang dùng chung DB (nếu có), và dừng web đang chạy (`Ctrl + C`).
  3. Chạy đúng lệnh ở [mục 5.3](#53-import-lần-đầu), cách A.

> Đừng dùng phpMyAdmin để xóa hay import đè lên `nhom9_csdl` đang có dữ liệu. Đừng xóa thư mục data của MySQL (`/opt/lampp/var/mysql` trên Ubuntu, `C:\xampp\mysql\data` trên Windows).

### 5.6. MySQL chạy ở cổng khác 3306

**Xem cổng MySQL đang dùng:**

- **Ubuntu:** `grep ^port /opt/lampp/etc/my.cnf` hoặc `sudo ss -ltnp | grep mysqld`
- **Windows:** cột **Port(s)** ở dòng MySQL trong XAMPP Control Panel

Giả sử cổng là `3307`:

| Việc | Ubuntu | Windows |
|---|---|---|
| Lệnh MySQL CLI | Thêm `-h 127.0.0.1 -P 3307`, ví dụ `/opt/lampp/bin/mysql -u root -h 127.0.0.1 -P 3307 -e "SELECT VERSION();"` | Thêm `-h 127.0.0.1 -P 3307`, ví dụ `C:\xampp\mysql\bin\mysql -u root -h 127.0.0.1 -P 3307 -e "SELECT VERSION();"` |
| Chạy web | `DB_PORT=3307 /opt/lampp/bin/php -S localhost:8000 -t web` | `set DB_PORT=3307` rồi `C:\xampp\php\php.exe -S localhost:8000 -t web` (PowerShell: `$env:DB_PORT = "3307"`) |

### 5.7. Chạy kiểm thử CSDL

> **Các file test GHI dữ liệu vào `nhom9_csdl`**: `test_scenarios.sql` và `test_logic.sql` COMMIT dữ liệu thử (ID ≥ 900, email `*@test.vn`). Chỉ chạy test trên **DB vừa import lần đầu**, chạy `test_scenarios.sql` trước rồi mới tới `test_logic.sql`. Muốn chạy lại thì phải import lại DB ([mục 5.5](#55-import-lại-khi-đã-có-database), nhớ sao lưu trước).

Lệnh cho Windows; trên Ubuntu thay `C:\xampp\mysql\bin\mysql` bằng `/opt/lampp/bin/mysql`. Lệnh đầu dùng `--force` vì các câu lệnh trong file được **cố ý** làm sai; hai lệnh sau chạy tình huống liên gói rồi logic từng gói:

```bat
C:\xampp\mysql\bin\mysql -u root nhom9_csdl --force --default-character-set=utf8mb4 -e "source tests/test_schema_constraints.sql"
C:\xampp\mysql\bin\mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_scenarios.sql"
C:\xampp\mysql\bin\mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_logic.sql"
```

| File | Kết quả đúng |
|---|---|
| `test_schema_constraints.sql` | Đúng 12 dòng `ERROR`, mỗi dòng nằm ngay dưới một câu `[PHẢI LỖI]` |
| `test_scenarios.sql` | Dòng cuối: `Tổng: 49 kiểm tra — PASS = 49, FAIL = 0` |
| `test_logic.sql` | Dòng cuối: `Tổng: 107 kiểm tra — PASS = 107, FAIL = 0` |
| `test_concurrent_accept.bat` (**chỉ Windows**, đọc đầu file trước khi chạy) | Đúng **một** lượt duyệt thành công, lượt còn lại báo `BR6` |

---

## 6. Hướng dẫn sử dụng

### 6.1. Đăng nhập và đăng ký

Mở <http://localhost:8000>. Trang đăng nhập có sẵn **8 tài khoản demo**: bấm vào thẻ là đăng nhập luôn. Mật khẩu của các tài khoản demo đều là **`123456`** (được đặt trong `sql/90_seed.sql` và `sql/95_demo_data.sql`).

| Email | Vai trò trong dữ liệu mẫu |
|---|---|
| `thaolinh.tran@demo.vn` | Owner “Hệ thống quản lý thư viện” (có đơn chờ duyệt) và “Chatbot hỗ trợ tuyển sinh” |
| `thaolinh.hoang@demo.vn` | Owner “Chiến dịch truyền thông tình nguyện” |
| `nhatlinh.tran@demo.vn` | Owner “Phân tích dữ liệu khảo sát sinh viên”, dự án đang bị cảnh báo đình trệ (FR11) |
| `nguyet.vu@demo.vn` | Thành viên 2 dự án, dùng để thử ứng tuyển |
| `gialinh.thai@demo.vn` | Đang được mời nhận bàn giao owner (FR12) |
| `binh.le@demo.vn` | Bình, ứng viên mới có nhiều đơn đang chờ |
| `kien.phan@demo.vn` | Owner “Ứng dụng tìm phòng trọ sinh viên”, nhiều công việc, có việc quá hạn |
| `oanh.mai@demo.vn` | Owner “Nền tảng học tiếng Anh cho học sinh vùng cao” |

Các tài khoản khác trong dữ liệu mẫu có email dạng `ten.ho@demo.vn` và cùng mật khẩu. Tài khoản `system@nhom9.local` là tài khoản hệ thống dùng cho thay đổi tự động, không dùng để demo.

**Đăng ký tài khoản mới:** bấm **Đăng ký** ở trang đăng nhập, nhập email, họ tên và mật khẩu từ 6 ký tự trở lên. Email trùng sẽ bị CSDL từ chối.

Muốn thao tác hai người cùng lúc (một người nộp đơn, một người duyệt), mở thêm một **cửa sổ ẩn danh** (`Ctrl + Shift + N`) và đăng nhập tài khoản thứ hai ở đó.

### 6.2. Các màn hình chính

| Màn hình | Nội dung | Procedure / view dùng |
|---|---|---|
| Tổng quan | Chỉ số KPI, dự án của tôi kèm tiến độ, gợi ý vị trí theo % phù hợp, biểu đồ, việc sắp đến hạn, hoạt động gần đây, yêu cầu bàn giao gửi tới tôi | `sp_suggest_positions`, `sp_my_applications`, `v_project_progress`, `v_position_slots` |
| Chuông thông báo | Bàn giao chờ tôi, đơn chờ tôi duyệt, đơn của tôi vừa được nhận/từ chối, việc quá hạn/sắp hạn, dự án tôi quản lý đang đình trệ | `SELECT` trên bảng |
| Dự án | Khám phá (từ khóa, lĩnh vực, kỹ năng, trạng thái) hoặc “Dự án của tôi”; tạo dự án | `sp_search_projects`, `sp_create_project` |
| Không gian dự án | 5 tab: Tổng quan (tiến độ, nhân sự, lịch sử trạng thái, sửa và đổi trạng thái dự án) · Vị trí · Duyệt đơn · Công việc dạng Kanban · Thành viên và bàn giao | `sp_project_detail`, `sp_update_project`, `sp_change_project_status`, `sp_list_position_applications`, `sp_project_tasks`, `sp_project_handovers`, … |
| Vị trí tuyển | Bảng vị trí kèm % phù hợp, lọc “chỉ còn chỗ”, sắp theo mức phù hợp | `sp_search_positions`, `sp_suggest_positions` |
| Chi tiết vị trí | So từng kỹ năng yêu cầu với mức của tôi, nộp/rút đơn; owner sửa vị trí, đổi số chỗ, mở/đóng, thêm/bỏ kỹ năng yêu cầu | `sp_position_skill_gap`, `sp_apply`, `sp_update_position`, … |
| Đơn ứng tuyển | Đơn của tôi và hộp “Chờ tôi duyệt” gom mọi dự án tôi làm owner | `sp_my_applications`, `sp_accept_application`, `sp_reject_application` |
| Công việc của tôi | Kanban mọi việc được giao, lọc theo dự án, đổi trạng thái tại chỗ | `sp_update_task_status` |
| Hồ sơ | Kỹ năng dạng thanh mức 1–5, thêm/đổi mức/xóa; xem hồ sơ người khác | `sp_view_profile`, `sp_set_user_skill`, `sp_remove_user_skill`, `sp_update_profile` |

Khi CSDL chặn một thao tác, góc màn hình hiện khung đỏ **CSDL đã chặn thao tác** kèm mã luật (`BR6`, `FR08`…) và nguyên văn thông báo của procedure. **Đây là luật nghiệp vụ hoạt động đúng, không phải lỗi web.** Mẹo: rê chuột lên huy hiệu trạng thái để thấy giá trị gốc trong CSDL; phím `/` nhảy tới ô tìm kiếm.

### 6.3. Kịch bản demo

Cần 2 cửa sổ trình duyệt (một cửa sổ thường, một cửa sổ ẩn danh). Dùng dữ liệu vừa import lần đầu để kết quả đúng như bảng.

| Bước | Ai | Làm gì | Luật thấy được |
|---|---|---|---|
| 1 | Người mới | Đăng ký → Hồ sơ: thêm kỹ năng Java (thử mức 6, rồi mức 4) | FR01, BR8 |
| 2 | `thaolinh.tran@demo.vn` | Tổng quan → **Tạo dự án** (thử bỏ trống lĩnh vực) → tab Vị trí tuyển → **Tạo vị trí** 1 chỗ (thử 0 chỗ) → thêm kỹ năng Java ≥ 3 | BR4, BR5, FR03, FR04 |
| 3 | Người mới | Vị trí tuyển (sắp “phù hợp với tôi nhất”) → mở vị trí → Nộp đơn, rồi nộp lần 2 | FR05, FR06 |
| 4 | `nguyet.vu@demo.vn` | Ứng tuyển cùng vị trí | |
| 5 | `thaolinh.tran@demo.vn` | Chuông thông báo hoặc tab **Duyệt đơn**: nhận người mới, rồi nhận Ánh Nguyệt | BR6 (hết chỗ) |
| 6 | `thaolinh.tran@demo.vn` | Tab **Công việc**: tạo việc → “Giao / sửa”: giao cho Ánh Nguyệt (chưa là thành viên), rồi giao cho người mới | BR7 |
| 7 | Người mới | Công việc của tôi: đổi sang **Hoàn thành** → tab Tổng quan của dự án thấy 100% | FR09, FR10 |
| 8 | `thaolinh.tran@demo.vn` | Tab **Thành viên**: thử Rời dự án, rồi gửi yêu cầu bàn giao cho người mới | FR08, FR12 |
| 9 | Người mới | Tổng quan: **Nhận bàn giao** → thành owner; lúc này `thaolinh.tran` rời được | FR12, BR2 |

Thêm khi thuyết trình: dự án *Phân tích dữ liệu khảo sát sinh viên* (owner `nhatlinh.tran@demo.vn`) hiện cảnh báo đình trệ (FR11); `nguyet.vu@demo.vn` thử đổi trạng thái việc của người khác thì bị chặn (BR9); owner đổi dự án sang **Hoàn thành** thì mọi vị trí đang mở tự đóng trong cùng giao dịch.

Dữ liệu tạo trên web được **lưu thật** vào DB. Muốn về lại dữ liệu mẫu ban đầu, xem [mục 5.5](#55-import-lại-khi-đã-có-database) (sao lưu trước).

### 6.4. Demo bằng SQL (không cần web)

- `tests/demo_flow.sql`: chạy cả luồng demo một lần bằng MySQL CLI (xem cách chạy ở đầu file). File này **COMMIT dữ liệu**, nên chạy trên DB vừa import lần đầu.
- `tests/demo_phpmyadmin.sql`: kịch bản dán từng khối vào tab **SQL** của phpMyAdmin, kèm lời thuyết trình. Các khối `[LỖI CỐ Ý]` báo lỗi đỏ `#1644`; đó là kết quả mong muốn.

---

## 7. Troubleshooting

Khi web không kết nối được DB, trang hiện **“Không kết nối được tới database”** kèm thông báo lỗi gốc trong khung `<code>`. Tra thông báo đó trong các bảng dưới.

### 7.1. Kết nối database

| Thông báo | Nguyên nhân | Cách xử lý |
|---|---|---|
| `SQLSTATE[HY000] [2002] Connection refused` (Ubuntu) / `[2002] ... actively refused` (Windows) | MySQL chưa chạy, hoặc chạy ở cổng khác | Bật MySQL ([3.2](#32-khởi-động-xampp) / [4.3](#43-khởi-động-apache-và-mysql)); kiểm tra cổng theo [mục 5.6](#56-mysql-chạy-ở-cổng-khác-3306) |
| `SQLSTATE[HY000] [1049] Unknown database 'nhom9_csdl'` | Chưa import DB, hoặc `DB_NAME` sai | Kiểm tra theo [mục 5.2](#52-kiểm-tra-database-đã-tồn-tại), rồi import lần đầu ([mục 5.3](#53-import-lần-đầu)) |
| `SQLSTATE[HY000] [1045] Access denied for user 'root'@'localhost' (using password: NO)` | Tài khoản `root` của máy này đã có mật khẩu | Đặt `DB_PASS` ([3.5](#35-cấu-hình-kết-nối-database) / [4.5](#45-cấu-hình-biến-db_host-db_port-db_name-db_user-db_pass)) |
| `... [1045] Access denied ... (using password: YES)` | `DB_PASS` hoặc `DB_USER` sai | Kiểm tra lại giá trị; thử đăng nhập bằng CLI: `mysql -u root -p` |
| `could not find driver` | PHP đang dùng chưa bật `pdo_mysql` | Dùng PHP của XAMPP (`/opt/lampp/bin/php`, `C:\xampp\php\php.exe`). Nếu vẫn lỗi trên Windows: mở `C:\xampp\php\php.ini`, bỏ dấu `;` ở đầu dòng `;extension=pdo_mysql`, lưu lại rồi chạy lại web. |

### 7.2. MySQL CLI và import

| Hiện tượng | Cách xử lý |
|---|---|
| `ERROR 2002 (HY000): Can't connect to MySQL server ...` | MySQL chưa bật, hoặc sai cổng ([mục 5.6](#56-mysql-chạy-ở-cổng-khác-3306)). Trên Ubuntu kiểm tra thêm là đang dùng `/opt/lampp/bin/mysql`. |
| `Failed to open file 'sql/00_run_all.sql', error: 2` | Không đứng ở thư mục gốc repo. `cd` về thư mục chứa `sql/` rồi chạy lại. |
| Import báo `ERROR ... already exists` | DB đã có sẵn bảng, tức là DB **đã tồn tại**. Dừng lại và đọc [mục 5.5](#55-import-lại-khi-đã-có-database). |
| Tiếng Việt hiện thành `Ã¡`, `???` | Thiếu `--default-character-set=utf8mb4` khi import, hoặc tạo DB bằng phpMyAdmin mà không chọn `utf8mb4_unicode_ci`. Sửa lệnh/collation, rồi import lại theo [mục 5.5](#55-import-lại-khi-đã-có-database) (sao lưu trước). |
| phpMyAdmin báo lỗi ở `SOURCE sql/...` | Đang import `00_run_all.sql`, phpMyAdmin không hỗ trợ file này. Import 12 file con theo [mục 5.3](#53-import-lần-đầu), cách B. |
| `test_scenarios.sql` / `test_logic.sql` có `FAIL` khác 0 | Thường do DB không còn sạch (đã chạy test hoặc thao tác web trước đó). Xem [mục 5.7](#57-chạy-kiểm-thử-csdl). |

### 7.3. PHP và cổng

| Hiện tượng | Cách xử lý |
|---|---|
| `Failed to listen on localhost:8000 (reason: Address already in use)` | Cổng 8000 đang bận (có thể do một cửa sổ `php -S` khác chưa tắt). Tắt cửa sổ đó, hoặc dùng cổng khác: `-S localhost:8080`. |
| Trình duyệt báo không kết nối được `localhost:8000` | Cửa sổ chạy `php -S` đã bị đóng hoặc chạy sai cổng. Chạy lại lệnh ở [3.6](#36-chạy-ứng-dụng-bằng-php-của-xampp) / [4.6](#46-chạy-ứng-dụng-bằng-php-cli-của-xampp). |
| `Directory web does not exist.` khi chạy `php -S` | Đang đứng trong thư mục `web/`. `cd` về thư mục gốc repo rồi chạy lại. |
| Trình duyệt báo `404 Not Found` ở trang chủ | Thiếu `-t web` trong lệnh. Chạy lại đúng lệnh `php -S localhost:8000 -t web`. |
| Cổng 3306 hoặc 80 bị chiếm | Ubuntu: xem bảng ở [3.7](#37-truy-cập-website-và-lỗi-thường-gặp). Windows: xem bảng ở [4.7](#47-truy-cập-website-và-lỗi-thường-gặp). |

### 7.4. Quyền truy cập

| Hiện tượng | Cách xử lý |
|---|---|
| Ubuntu: `You need to be root to perform this action.` | Lệnh bật/tắt XAMPP phải có `sudo`: `sudo /opt/lampp/lampp start`. |
| Ubuntu: `Permission denied` khi chạy bộ cài `.run` | Chưa cấp quyền chạy: `chmod +x xampp-linux-x64-*-installer.run`. |
| phpMyAdmin báo `Access forbidden` | phpMyAdmin của XAMPP chỉ cho truy cập từ chính máy đó. Mở bằng <http://localhost/phpmyadmin> trên máy đang chạy XAMPP. |
| Windows: XAMPP Control Panel không Start được dịch vụ, báo thiếu quyền | Đóng Control Panel, chuột phải → **Run as administrator**. |
| Đăng nhập báo `FR01` · Sai email hoặc mật khẩu | Tài khoản demo dùng mật khẩu `123456`. Nếu vẫn sai, DB có thể không phải bản import từ repo này: kiểm tra theo [mục 5.2](#52-kiểm-tra-database-đã-tồn-tại). |
| Thao tác bị chặn với thông báo `BR9: ...` | Không phải lỗi quyền hệ thống: đó là luật “chỉ owner được làm”. Đăng nhập đúng tài khoản owner của dự án. |

---

## 8. Dành cho thành viên nhóm

### 8.1. Quy ước bắt buộc

- **Đọc [`CONVENTIONS.md`](CONVENTIONS.md) trước khi sửa SQL**, đặc biệt mục 4 (procedure chính `sp_*` và procedure phụ `hp_*`) và mục 6 (hợp đồng giữa các gói).
- Chỉ sửa file của gói mình. Các file dùng chung (`00_run_all.sql`, `90_seed.sql`, `CONVENTIONS.md`) cần cả nhóm thống nhất.
- Web **không bao giờ** `INSERT/UPDATE` trực tiếp. Muốn thêm thao tác ghi thì thêm một dòng vào bảng `$ACTIONS` trong `web/action.php`, trỏ tới một `sp_...`.
- Thông báo lỗi trong CSDL bắt đầu bằng mã luật trong báo cáo, ví dụ `'BR6: Vị trí đã hết chỗ'`.

### 8.2. Quy trình Git

Trước khi push, dựng lại DB **trên máy mình** và không được có dòng `ERROR` (nhớ sao lưu nếu DB local có dữ liệu cần giữ, [mục 5.4](#54-sao-lưu-và-khôi-phục)). Commit message viết tiếng Việt, mở đầu bằng tên gói.

```bash
git pull                                          # 1. luôn lấy bản mới nhất trước khi sửa
# 2. sửa file của gói mình, ví dụ sql/63_C_logic.sql
# 3. dựng lại DB local theo mục 5.5 và chạy test theo mục 5.7
git add sql/63_C_logic.sql
git commit -m "[C] Thêm sp_accept_application"
git push
```

File `.bat` phải giữ kiểu xuống dòng CRLF (đã cấu hình trong `.gitattributes`).

### 8.3. Ánh xạ ràng buộc trong báo cáo sang cài đặt

| Luật (báo cáo) | Cài bằng |
|---|---|
| BR5, BR8, BR10, BR14, miền giá trị trạng thái, trạng thái ↔ mốc thời gian | `CHECK` |
| Một đơn pending / người / vị trí (FR06) | Cột sinh `pending_flag` + `UNIQUE` |
| Một yêu cầu bàn giao pending / dự án (FR12) | Cột sinh `pending_flag` + `UNIQUE` |
| **Tối đa** một owner hoạt động (BR2) | Cột sinh `active_owner_flag` + `UNIQUE` |
| BR12: không xóa cứng dữ liệu đang được tham chiếu | FK mặc định `RESTRICT` |
| **Ít nhất** một owner, ít nhất một lĩnh vực (BR2, BR4) | Procedure tạo dự án / bàn giao / rời dự án + trigger `trg_project_member_bu/_bd`, `trg_*_domain_bd` |
| BR7: thành viên, vị trí, task cùng dự án | Trigger `BEFORE INSERT/UPDATE` |
| BR6, BR13: không vượt `slots` khi duyệt đồng thời | `SELECT … FOR UPDATE` trong `sp_accept_application` + trigger |
| BR9: quyền owner | Kiểm tra `p_actor_id` trong `sp_` |
| Đổi trạng thái kèm ghi lịch sử và đóng vị trí, cùng một giao dịch | `sp_change_project_status` |
| `progress_percent`, `remaining_slots` (thuộc tính suy diễn) | View `v_project_progress`, `v_position_slots`, `v_project_staffing` |

**Vì sao không dùng partial unique index?** MariaDB/MySQL không hỗ trợ `CREATE UNIQUE INDEX … WHERE …`. Nhóm thay bằng một cột sinh có giá trị `1` khi dòng cần kiểm tra duy nhất và `NULL` trong mọi trường hợp còn lại. Chỉ mục `UNIQUE` bỏ qua các giá trị `NULL`, nên kết quả tương đương partial index.

### 8.4. Luồng demo theo gói

Tạo tài khoản và khai báo kỹ năng (A) → tạo dự án và mở vị trí (B, C) → xem gợi ý và nộp đơn (A, C) → duyệt đơn, kèm demo duyệt đồng thời (C, E) → giao và hoàn thành việc, xem tiến độ (D) → bàn giao owner (E).
