<?php
require __DIR__ . '/lib.php';
// FR01: đăng nhập. Không cần procedure: đọc password_hash theo email rồi password_verify (bcrypt).
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $u = q('SELECT id, password_hash FROM users WHERE email = ?', [trim($_POST['email'] ?? '')]);
    if ($u && password_verify($_POST['password'] ?? '', $u[0]['password_hash'])) {
        session_regenerate_id(true);
        $_SESSION['uid'] = (int)$u[0]['id'];
        header('Location: index.php'); exit;
    }
    flash('err', 'FR01: Sai email hoặc mật khẩu');
    header('Location: login.php'); exit;
}
$demo = q('SELECT id, email, full_name FROM users WHERE id BETWEEN 2 AND 11 ORDER BY id');
page_start('Đăng nhập'); ?>
<div class="row g-4">
  <div class="col-md-5"><div class="card"><div class="card-body">
    <h4>Đăng nhập</h4>
    <form method="post">
      <input class="form-control mb-2" name="email" type="email" placeholder="Email" required>
      <input class="form-control mb-2" name="password" type="password" placeholder="Mật khẩu" required>
      <button class="btn btn-primary">Đăng nhập</button>
      <a class="ms-2" href="register.php">Chưa có tài khoản? Đăng ký</a>
    </form>
  </div></div></div>
  <div class="col-md-7"><div class="card"><div class="card-body">
    <h5>Tài khoản demo (mật khẩu <code>123456</code>)</h5>
    <?= table($demo, ['id' => 'ID', 'email' => 'Email', 'full_name' => 'Họ tên']) ?>
  </div></div></div>
</div>
<?php page_end();
