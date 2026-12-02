<?php
require __DIR__ . '/lib.php';
// FR01: đăng nhập. Không cần procedure: đọc password_hash theo email rồi password_verify (bcrypt).
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $u = q('SELECT id, password_hash FROM users WHERE email = ?', [strtolower(trim($_POST['email'] ?? ''))]);
    if ($u && password_verify($_POST['password'] ?? '', $u[0]['password_hash'])) {
        session_regenerate_id(true);
        $_SESSION['uid'] = (int)$u[0]['id'];
        header('Location: index.php'); exit;
    }
    flash('err', 'FR01: Sai email hoặc mật khẩu');
    header('Location: login.php'); exit;
}
if (uid()) { header('Location: index.php'); exit; }

// Tài khoản demo kèm vai trò trong dữ liệu mẫu, để chọn nhanh khi thuyết trình
$ROLES = [
    2  => 'Owner “Quản lý thư viện” & “Chatbot tuyển sinh”',
    3  => 'Owner “Truyền thông tình nguyện”',
    6  => 'Owner dự án đang đình trệ (FR11)',
    4  => 'Thành viên 2 dự án, dùng thử ứng tuyển',
    5  => 'Đang được mời nhận bàn giao owner (FR12)',
    7  => 'Ứng viên mới, nhiều đơn đang chờ',
    13 => 'Owner “Tìm phòng trọ”, nhiều công việc',
    16 => 'Owner “Học tiếng Anh vùng cao”',
];
$demo = q('SELECT id, email, full_name FROM users WHERE id IN (' . implode(',', array_keys($ROLES)) . ')');
$demo = array_column($demo, null, 'id');
$total = (int) q('SELECT COUNT(*) n FROM users WHERE id > 1')[0]['n'];
auth_start('Đăng nhập'); ?>
<div class="auth-card">
  <h1>Đăng nhập</h1>
  <p class="muted">Chào mừng trở lại. Đăng nhập để xem dự án và công việc của bạn.</p>
  <form method="post" class="form" id="login-form">
    <label>Email<input name="email" type="email" placeholder="ban@demo.vn" required autofocus autocomplete="username"></label>
    <label>Mật khẩu<input name="password" type="password" placeholder="••••••" required autocomplete="current-password"></label>
    <button class="btn btn-primary btn-block">Đăng nhập</button>
  </form>
  <p class="auth-switch">Chưa có tài khoản? <a href="register.php">Đăng ký</a></p>

  <div class="demo-accounts">
    <div class="demo-head"><b>Tài khoản demo</b><span>Bấm để đăng nhập ngay · mật khẩu <code>123456</code></span></div>
    <div class="demo-grid">
      <?php foreach ($ROLES as $id => $role): if (!isset($demo[$id])) continue; $d = $demo[$id]; ?>
        <button type="button" class="demo-acc" data-login="<?= h($d['email']) ?>">
          <?= avatar($d['full_name'], $id, 'sm') ?><span><b><?= h($d['full_name']) ?></b><small><?= h($role) ?></small></span>
        </button>
      <?php endforeach; ?>
    </div>
    <p class="hint">Dữ liệu mẫu có <?= $total ?> người dùng (email dạng <code>ten.ho@demo.vn</code>), cùng mật khẩu.</p>
  </div>
</div>
<?php auth_end();
