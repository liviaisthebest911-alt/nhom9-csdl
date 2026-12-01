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
2. Dựng lại database `nhom9_csdl` (lệnh này **xóa** DB cũ và nạp lại dữ liệu mẫu):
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

Mật khẩu của mọi tài khoản demo là `123456`. Trang đăng nhập có liệt kê đủ 10 tài khoản; hay dùng nhất:

| Email | Vai trò trong dữ liệu mẫu |
|---|---|
| `an.nguyen@demo.vn` | Owner dự án 1 "Hệ thống quản lý thư viện" |
| `binh.tran@demo.vn` | Owner dự án 2 "Chiến dịch truyền thông tình nguyện" |
| `em.hoang@demo.vn` | Owner dự án 3 "Phân tích dữ liệu khảo sát sinh viên" (đang có cảnh báo đình trệ) |
| `cuong.le@demo.vn` | Thành viên, dùng để thử ứng tuyển |

Muốn thao tác hai người cùng lúc (một người nộp đơn, một người duyệt) thì mở thêm **một cửa sổ ẩn danh** (`Ctrl + Shift + N`) và đăng nhập tài khoản thứ hai ở đó.

Kịch bản demo 9 bước nằm ở mục **"Chạy bản web demo"** trong [README chính](../README.md).

## 5. Demo lại từ đầu

Dữ liệu tạo trên web được lưu thật vào DB. Muốn về lại dữ liệu mẫu ban đầu: tắt web (`Ctrl + C`), chạy lại lệnh ở bước 2, rồi chạy lại lệnh ở bước 3.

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
