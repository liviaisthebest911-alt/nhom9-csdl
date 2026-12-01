<?php
// =====================================================================
// Thư viện chung của bản web demo (gói B giữ file này).
// Nguyên tắc: web chỉ CALL sp_ để GHI dữ liệu; chỉ SELECT để hiển thị.
// Mọi luật nghiệp vụ nằm trong CSDL, lỗi SIGNAL được hiện nguyên văn.
// =====================================================================

// Kết nối: mặc định của XAMPP (root, không mật khẩu). Đổi bằng biến môi trường nếu cần.
$DB_HOST = getenv('DB_HOST') ?: '127.0.0.1';
$DB_PORT = getenv('DB_PORT') ?: '3306';
$DB_NAME = getenv('DB_NAME') ?: 'nhom9_csdl';
$DB_USER = getenv('DB_USER') ?: 'root';
$DB_PASS = getenv('DB_PASS') ?: '';

session_start();

function db(): PDO {
    static $pdo = null;
    global $DB_HOST, $DB_PORT, $DB_NAME, $DB_USER, $DB_PASS;
    if ($pdo === null) {
        try {
            $pdo = new PDO("mysql:host=$DB_HOST;port=$DB_PORT;dbname=$DB_NAME;charset=utf8mb4",
                           $DB_USER, $DB_PASS,
                           [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]);
        } catch (PDOException $e) {
            // Không nối được DB: báo rõ ràng thay vì trang lỗi PHP (xem web/README.md mục 6)
            http_response_code(500);
            exit('<meta charset="utf-8"><h2>Không kết nối được tới database</h2><p>' . h($e->getMessage())
               . "</p><p>Kiểm tra: MySQL đã bật trong XAMPP chưa, đã dựng DB <code>$DB_NAME</code> bằng sql/00_run_all.sql chưa, "
               . 'mật khẩu root có khác rỗng không. Xem <b>web/README.md</b>, mục 6.</p>');
        }
    }
    return $pdo;
}

// SELECT chỉ đọc, luôn dùng tham số ?.
function q(string $sql, array $params = []): array {
    $st = db()->prepare($sql);
    $st->execute($params);
    return $st->fetchAll();
}

// Gọi stored procedure, trả về MẢNG các result set (procedure có thể trả nhiều bảng).
function call_sp(string $name, array $params = []): array {
    if (!preg_match('/^sp_[a-z_]+$/', $name)) throw new InvalidArgumentException('Tên procedure không hợp lệ');
    $ph = implode(',', array_fill(0, count($params), '?'));
    $st = db()->prepare("CALL $name($ph)");
    $st->execute(array_values($params));
    $sets = [];
    do {
        if ($st->columnCount() > 0) $sets[] = $st->fetchAll();
    } while ($st->nextRowset());
    $st->closeCursor();
    return $sets;
}

// Lấy câu thông báo của SIGNAL (vd "BR6: Vị trí đã hết chỗ") từ lỗi PDO.
function sql_error(PDOException $e): string {
    return $e->errorInfo[2] ?? $e->getMessage();
}

function h($s): string { return htmlspecialchars((string)($s ?? ''), ENT_QUOTES, 'UTF-8'); }

function flash(string $type, string $msg): void { $_SESSION['flash'][] = [$type, $msg]; }

function uid(): ?int { return $_SESSION['uid'] ?? null; }

function require_login(): int {
    if (!uid()) { header('Location: login.php'); exit; }
    return uid();
}

function back(string $fallback = 'index.php'): void {
    $to = $_POST['back'] ?? $fallback;
    if (!preg_match('/^[a-z_]+\.php(\?[\w=&%-]*)?$/', $to)) $to = $fallback;   // chỉ chuyển trong trang mình
    header("Location: $to"); exit;
}

// Người dùng hiện tại có phải owner đang hoạt động của dự án không (chỉ để ẩn/hiện nút;
// quyền thật vẫn do procedure kiểm tra — BR9).
function is_owner(int $project_id): bool {
    return (bool) q("SELECT 1 FROM project_member WHERE project_id=? AND user_id=? AND role='owner' AND left_at IS NULL",
                    [$project_id, uid()]);
}
function is_member(int $project_id): bool {
    return (bool) q("SELECT 1 FROM project_member WHERE project_id=? AND user_id=? AND left_at IS NULL",
                    [$project_id, uid()]);
}

// Bảng HTML đơn giản từ một result set.
function table(array $rows, ?array $cols = null, ?callable $extra = null, string $extraTitle = ''): string {
    if (!$rows) return '<p class="text-muted fst-italic">Không có dữ liệu.</p>';
    $cols = $cols ?? array_combine(array_keys($rows[0]), array_keys($rows[0]));
    $out = '<div class="table-responsive"><table class="table table-sm table-hover align-middle"><thead><tr>';
    foreach ($cols as $label) $out .= '<th>' . h($label) . '</th>';
    if ($extra) $out .= '<th>' . h($extraTitle) . '</th>';
    $out .= '</tr></thead><tbody>';
    foreach ($rows as $r) {
        $out .= '<tr>';
        foreach (array_keys($cols) as $k) $out .= '<td>' . h($r[$k] ?? '') . '</td>';
        if ($extra) $out .= '<td>' . $extra($r) . '</td>';
        $out .= '</tr>';
    }
    return $out . '</tbody></table></div>';
}

// Nút POST một thao tác (gửi tới action.php).
function action_button(string $act, array $fields, string $label, string $cls = 'btn-outline-primary', string $back = ''): string {
    $out = '<form method="post" action="action.php" class="d-inline">';
    $out .= '<input type="hidden" name="act" value="' . h($act) . '">';
    $out .= '<input type="hidden" name="back" value="' . h($back ?: ($_SERVER['REQUEST_URI'] ? basename($_SERVER['REQUEST_URI']) : 'index.php')) . '">';
    foreach ($fields as $k => $v) $out .= '<input type="hidden" name="' . h($k) . '" value="' . h($v) . '">';
    return $out . '<button class="btn btn-sm ' . h($cls) . '">' . h($label) . '</button></form>';
}

function hidden_common(string $act): string {
    $back = basename($_SERVER['REQUEST_URI'] ?? 'index.php');
    return '<input type="hidden" name="act" value="' . h($act) . '"><input type="hidden" name="back" value="' . h($back) . '">';
}

function page_start(string $title): void {
    $me = uid() ? q('SELECT full_name FROM users WHERE id=?', [uid()]) : [];
    ?><!doctype html>
<html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= h($title) ?> · Nhóm 9</title>
<link href="style.css" rel="stylesheet">
</head><body>
<nav class="navbar"><div class="container">
  <a class="navbar-brand" href="index.php">Kết nối dự án · Nhóm 9</a>
  <?php if ($me): ?>
  <div class="navbar-nav me-auto">
    <a class="nav-link" href="index.php">Trang chủ</a>
    <a class="nav-link" href="projects.php">Dự án</a>
    <a class="nav-link" href="profile.php">Hồ sơ của tôi</a>
  </div>
  <span class="navbar-text me-3">Xin chào, <b><?= h($me[0]['full_name']) ?></b> (id <?= uid() ?>)</span>
  <a class="btn btn-sm btn-outline-light" href="logout.php">Đăng xuất</a>
  <?php endif; ?>
</div></nav>
<div class="container">
<?php foreach ($_SESSION['flash'] ?? [] as [$t, $m]): ?>
  <div class="alert alert-<?= $t === 'ok' ? 'success' : 'danger' ?>"><?= h($m) ?></div>
<?php endforeach; unset($_SESSION['flash']);
}

function page_end(): void { echo '</div></body></html>'; }
