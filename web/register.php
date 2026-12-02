<?php
require __DIR__ . '/lib.php';
// FR01: đăng ký. PHP băm mật khẩu (bcrypt) rồi gọi sp_register_user; email trùng -> lỗi do DB báo.
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $pw = $_POST['password'] ?? '';
    if (strlen($pw) < 6) {
        flash('err', 'FR01: Mật khẩu cần ít nhất 6 ký tự');
    } else {
        try {
            call_sp('sp_register_user', [trim($_POST['email'] ?? ''), password_hash($pw, PASSWORD_BCRYPT), trim($_POST['full_name'] ?? '')]);
            $new = q('SELECT id FROM users WHERE email = ?', [strtolower(trim($_POST['email']))]);
            session_regenerate_id(true);
            $_SESSION['uid'] = (int)$new[0]['id'];
            flash('ok', 'Đăng ký thành công. Hãy khai báo kỹ năng để nhận gợi ý vị trí phù hợp.');
            header('Location: profile.php'); exit;
        } catch (PDOException $e) {
            flash('err', sql_error($e));
        }
    }
    header('Location: register.php'); exit;
}
auth_start('Đăng ký'); ?>
<div class="auth-card">
  <h1>Tạo tài khoản</h1>
  <p class="muted">Đăng ký để khai báo kỹ năng, nhận gợi ý vị trí và tham gia dự án.</p>
  <form method="post" class="form">
    <label>Họ tên<input name="full_name" required maxlength="150" placeholder="Nguyễn Văn A" autocomplete="name"></label>
    <label>Email<input name="email" type="email" required placeholder="ban@demo.vn" autocomplete="email"></label>
    <label>Mật khẩu<input name="password" type="password" required placeholder="Ít nhất 6 ký tự" autocomplete="new-password"></label>
    <button class="btn btn-primary btn-block">Đăng ký</button>
  </form>
  <p class="hint"><?= icon('shield') ?> Mật khẩu được băm bcrypt trước khi lưu; CSDL từ chối chuỗi không phải bcrypt (FR01). Email trùng do CSDL chặn.</p>
  <p class="auth-switch">Đã có tài khoản? <a href="login.php">Đăng nhập</a></p>
</div>
<?php auth_end();
