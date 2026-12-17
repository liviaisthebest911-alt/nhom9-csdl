# Bản web demo — hướng dẫn chạy trên Windows (XAMPP)

Bản web rút gọn để demo luồng nghiệp vụ của đồ án. Web chỉ là lớp hiển thị: mọi thao tác ghi đều gọi `sp_...` trong CSDL (xem bảng trong `action.php`), khi vi phạm luật trang hiện **nguyên văn** thông báo của procedure, ví dụ `BR6: Vị trí đã hết chỗ`.

Không cần cài thêm gì ngoài XAMPP, không cần Internet.

## 1. Chuẩn bị (làm một lần)

1. Cài [XAMPP](https://www.apachefriends.org/) vào thư mục mặc định `C:\xampp`. Bản XAMPP nào có PHP 8 trở lên đều được.
2. Lấy code mới nhất. Mở **Command Prompt** (cmd) rồi gõ:
   ```bat
   cd đường\dẫn\tới\nhom9-csdl
   git pull
   ```
   Chưa có repo thì `git clone <URL-repo>` rồi `cd nhom9-csdl`.

> Mọi lệnh bên dưới đều chạy **từ thư mục gốc repo** (thư mục chứa `sql\`, `web\`), không phải từ trong `web\`.

## 2. Bật MySQL và dựng database

1. Mở **XAMPP Control Panel**, bấm **Start** ở dòng **MySQL** (không cần bật Apache).
2. Kiểm tra máy đã có database `nhom9_csdl` chưa:
   ```bat
   C:\xampp\mysql\bin\mysql -u root -e "SHOW DATABASES LIKE 'nhom9_csdl';"
   ```
   **Nếu đã có thì bỏ qua lệnh dựng DB dưới đây**, hoặc sao lưu trước theo [README chính, mục 5.4](../README.md#54-sao-lưu-và-khôi-phục).
3. Chưa có thì dựng database `nhom9_csdl` (lệnh này **xóa** DB cũ nếu có và nạp lại dữ liệu mẫu):
   ```bat
   C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
   ```
   Dòng cuối phải là `OK: nhom9_csdl da duoc dung lai`.

## 3. Chạy web

```bat
C:\xampp\php\php.exe -S localhost:8000 -t web
```

Thấy dòng `Development Server (http://localhost:8000) started` là được. **Giữ nguyên cửa sổ cmd này** trong lúc dùng web; muốn tắt thì bấm `Ctrl + C`.

Mở trình duyệt vào **<http://localhost:8000>**.

## 4. Đăng nhập

Mật khẩu của mọi tài khoản demo là `123456`. Trang đăng nhập có **8 tài khoản bấm-là-vào** (bấm thẻ là đăng nhập luôn), kèm vai trò của từng người trong dữ liệu mẫu:

| Email | Vai trò trong dữ liệu mẫu |
|---|---|
| `thaolinh.tran@demo.vn` | Owner dự án 1 "Hệ thống quản lý thư viện" (có 2 đơn chờ duyệt) và dự án "Chatbot hỗ trợ tuyển sinh" |
| `thaolinh.hoang@demo.vn` | Owner dự án 2 "Chiến dịch truyền thông tình nguyện" |
| `nhatlinh.tran@demo.vn` | Owner dự án 3 "Phân tích dữ liệu khảo sát sinh viên" (đang có cảnh báo đình trệ) |
| `nguyet.vu@demo.vn` | Thành viên 2 dự án, dùng để thử ứng tuyển |
| `gialinh.thai@demo.vn` | Đang được mời nhận bàn giao owner dự án 2 |
| `binh.le@demo.vn` | Bình, ứng viên mới có nhiều đơn đang chờ |
| `kien.phan@demo.vn` | Owner "Ứng dụng tìm phòng trọ sinh viên" — bảng công việc nhiều việc nhất, có việc quá hạn |
| `oanh.mai@demo.vn` | Owner "Nền tảng học tiếng Anh cho học sinh vùng cao" |

An có thể đăng nhập bằng `an.tran@demo.vn`. Để cập nhật An và Bình trên database demo đã có, chọn `nhom9_csdl` trong phpMyAdmin rồi nhập [`sql/96_rename_demo_users.sql`](../sql/96_rename_demo_users.sql).

Dữ liệu demo (`sql/95_demo_data.sql`) có 24 người dùng, 11 dự án ở đủ 5 trạng thái, 28 vị trí, 44 đơn ứng tuyển trải đều 3 tháng gần đây và 33 công việc, nên biểu đồ và bảng đều có số liệu ngay khi mở.

Muốn thao tác hai người cùng lúc (một người nộp đơn, một người duyệt) thì mở thêm **một cửa sổ ẩn danh** (`Ctrl + Shift + N`) và đăng nhập tài khoản thứ hai ở đó.

Kịch bản demo 9 bước và bảng các màn hình nằm ở mục **"Chạy bản web demo"** trong [README chính](../README.md).

**Mẹo khi thuyết trình:** mọi thao tác ghi là một `CALL sp_...`; khi CSDL chặn, góc phải dưới hiện khung đỏ *CSDL đã chặn thao tác* kèm mã luật (`BR6`, `FR08`…). Rê chuột lên huy hiệu trạng thái để thấy giá trị gốc trong CSDL (vd `status = 'in_progress'`). Phím `/` nhảy tới ô tìm kiếm.

## 5. Demo lại từ đầu

Dữ liệu tạo trên web được lưu thật vào DB. Muốn về lại dữ liệu mẫu ban đầu: tắt web (`Ctrl + C`), **sao lưu DB hiện tại** theo [README chính, mục 5.4](../README.md#54-sao-lưu-và-khôi-phục), chạy lại lệnh dựng DB ở mục 2, rồi chạy lại lệnh ở mục 3. Lệnh dựng DB **xóa toàn bộ dữ liệu đang có**, xem [README chính, mục 5.5](../README.md#55-import-lại-khi-đã-có-database).

## 6. Lỗi thường gặp

| Hiện tượng | Cách sửa |
|---|---|
| `'C:\xampp\php\php.exe' is not recognized` | XAMPP không nằm ở `C:\xampp`. Tìm đúng thư mục cài rồi thay đường dẫn trong lệnh. |
| Trang báo `could not find driver` | Mở `C:\xampp\php\php.ini`, tìm dòng `;extension=pdo_mysql`, xóa dấu `;` ở đầu, lưu lại rồi chạy lại bước 3. |
| Trang "Không kết nối được tới database" kèm `[2002] ... actively refused` | MySQL chưa bật. Bấm **Start** ở dòng MySQL trong XAMPP Control Panel. |
| `Unknown database 'nhom9_csdl'` | Chưa dựng DB. Làm bước 2. |
| `Access denied for user 'root'` | Máy bạn đã đặt mật khẩu cho `root`. Xem mục 7. |
| `Failed to listen on localhost:8000` | Cổng 8000 đang bận. Đổi sang cổng khác, ví dụ `-S localhost:8080`, rồi mở `http://localhost:8080`. |
| MySQL trong XAMPP chạy ở cổng khác 3306 | Xem mục 7, đặt `DB_PORT`. |
| Chữ tiếng Việt bị lỗi font | Dựng lại DB đúng lệnh ở bước 2 (phải có `--default-character-set=utf8mb4`). |
| Bấm nút xong trang hiện khung đỏ `BRx: ...` / `FRxx: ...` | Đây **không phải lỗi web**: CSDL đang chặn đúng luật. Đọc mã luật để biết vì sao. |

## 7. Đổi thông tin kết nối (chỉ khi cần)

Mặc định web nối tới `root`, mật khẩu rỗng, database `nhom9_csdl`, `127.0.0.1:3306` (đúng cấu hình gốc của XAMPP). Khác thì đặt biến môi trường **trong cùng cửa sổ** trước khi chạy bước 3:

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

Các biến dùng được: `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASS`.

## 8. Cách khác: chạy bằng Apache của XAMPP

Nếu thích dùng Apache thay cho lệnh `php -S`:

1. Bật thêm **Apache** trong XAMPP Control Panel.
2. Chép cả thư mục `web` vào `C:\xampp\htdocs\` và đổi tên thành `nhom9`.
3. Mở <http://localhost/nhom9>.

Cách này không đọc biến môi trường ở mục 7; nếu cần đổi kết nối thì sửa giá trị mặc định ở đầu file `lib.php` trong bản đã chép. Mỗi lần sửa code trong repo phải chép lại, nên khi đang phát triển nên dùng cách ở bước 3.

## 9. Chạy trên XAMPP cho Linux

XAMPP cho Linux cài ở `/opt/lampp`. Bật MySQL bằng `sudo /opt/lampp/lampp startmysql`, rồi từ thư mục gốc repo:

```bash
/opt/lampp/bin/mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"
/opt/lampp/bin/php -S localhost:8000 -t web
```

Biến môi trường ở mục 7 dùng như trên Windows, ví dụ `DB_PORT=3307 /opt/lampp/bin/php -S localhost:8000 -t web`.

