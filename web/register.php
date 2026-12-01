<?php
require __DIR__ . '/lib.php';
// FR01: đăng ký. PHP băm mật khẩu (bcrypt) rồi gọi sp_register_user; email trùng -> lỗi do DB báo.
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $pw = $_POST['password'] ?? '';
    if (strlen($pw) < 6) {
        flash('err', 'FR01: Mật khẩu cần ít nhất 6 ký tự');
    } else {
        try {
            $sets = call_sp('sp_register_user', [trim($_POST['email'] ?? ''), password_hash($pw, PASSWORD_BCRYPT), trim($_POST['full_name'] ?? '')]);
            $new = q('SELECT id FROM users WHERE email = ?', [trim($_POST['email'])]);
            session_regenerate_id(true);
            $_SESSION['uid'] = (int)$new[0]['id'];
            flash('ok', 'Đăng ký thành công. Hãy khai báo kỹ năng để nhận gợi ý vị trí.');
            header('Location: profile.php'); exit;
        } catch (PDOException $e) {
            flash('err', sql_error($e));
        }
    }
    header('Location: register.php'); exit;
}
page_start('Đăng ký'); ?>
<div class="col-md-5"><div class="card"><div class="card-body">
  <h4>Đăng ký tài khoản</h4>
  <form method="post">
    <input class="form-control mb-2" name="full_name" placeholder="Họ tên" required>
    <input class="form-control mb-2" name="email" type="email" placeholder="Email" required>
    <input class="form-control mb-2" name="password" type="password" placeholder="Mật khẩu (≥ 6 ký tự)" required>
    <button class="btn btn-primary">Đăng ký</button> <a class="ms-2" href="login.php">Đã có tài khoản</a>
  </form>
</div></div></div>
<?php page_end();
