<?php
// =====================================================================
// Thư viện chung của bản web demo (gói B giữ file này).
// Nguyên tắc: web chỉ CALL sp_ để GHI dữ liệu; chỉ SELECT để hiển thị.
// Mọi luật nghiệp vụ nằm trong CSDL, lỗi SIGNAL được hiện nguyên văn.
// Không dùng thư viện ngoài, không cần Internet: icon SVG, biểu đồ SVG/CSS tự vẽ.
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
            exit('<meta charset="utf-8"><link href="style.css" rel="stylesheet"><div class="fatal"><h2>Không kết nối được tới database</h2><p><code>'
               . h($e->getMessage()) . "</code></p><p>Kiểm tra: MySQL đã bật trong XAMPP chưa, đã dựng DB <code>$DB_NAME</code> bằng "
               . '<code>sql/00_run_all.sql</code> chưa, mật khẩu root có khác rỗng không. Xem <b>web/README.md</b>, mục 6.</p></div>');
        }
        // Cho đồng hồ PHP khớp với NOW() của MariaDB (XAMPP thường để PHP ở múi giờ khác),
        // để "x phút trước", "quá hạn" tính đúng.
        $off = (int) $pdo->query('SELECT TIMESTAMPDIFF(MINUTE, UTC_TIMESTAMP(), NOW())')->fetchColumn();
        $off = (int) round($off / 60);
        if ($off >= -12 && $off <= 14) date_default_timezone_set($off === 0 ? 'UTC' : 'Etc/GMT' . ($off > 0 ? '-' : '+') . abs($off));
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

// Trang hiện tại (để form quay lại đúng chỗ sau khi gọi action.php).
function here(): string { return basename($_SERVER['REQUEST_URI'] ?? '') ?: 'index.php'; }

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

// ---------------------------------------------------------------------
// Hiển thị: nhãn trạng thái, avatar, thời gian
// ---------------------------------------------------------------------
// Logo C–L: hai nét chữ ghép lại, xanh mực và cam.
const LOGO = '<svg aria-hidden="true" viewBox="0 0 48 48" fill="none"><path d="M33 10H22C13.2 10 6 17.2 6 26s7.2 16 16 16h11V31H22a5 5 0 0 1 0-10h11V10Z" fill="#233e57"/><path d="M28 6h11v19h8v11H28V6Z" fill="#df754d"/></svg>';

// Bản SVG độc lập cùng hình logo, dùng cho favicon và xuất thiết kế.
const FAVICON = '<link rel="icon" type="image/svg+xml" href="assets/colab-mark.svg">';

const STATUS = [
    'project'  => ['planning' => ['Lên kế hoạch', 'blue'], 'active' => ['Đang hoạt động', 'green'], 'paused' => ['Tạm dừng', 'amber'],
                   'completed' => ['Hoàn thành', 'indigo'], 'cancelled' => ['Đã hủy', 'red']],
    'task'     => ['todo' => ['Cần làm', 'gray'], 'in_progress' => ['Đang làm', 'blue'], 'done' => ['Hoàn thành', 'green']],
    'app'      => ['pending' => ['Chờ duyệt', 'amber'], 'accepted' => ['Đã nhận', 'green'], 'rejected' => ['Từ chối', 'red'], 'withdrawn' => ['Đã rút', 'gray']],
    'handover' => ['pending' => ['Chờ phản hồi', 'amber'], 'accepted' => ['Đã nhận', 'green'], 'rejected' => ['Từ chối', 'red'], 'cancelled' => ['Đã hủy', 'gray']],
    'position' => ['open' => ['Đang tuyển', 'green'], 'closed' => ['Đã đóng', 'gray']],
    'role'     => ['owner' => ['Owner', 'violet'], 'member' => ['Thành viên', 'gray']],
];

function status_label(string $kind, ?string $v): string { return STATUS[$kind][$v][0] ?? (string)$v; }

// Badge trạng thái; title giữ giá trị gốc trong CSDL để giải thích khi thuyết trình.
function badge(string $kind, ?string $v): string {
    [$label, $color] = STATUS[$kind][$v] ?? [(string)$v, 'gray'];
    return '<span class="badge badge-' . $color . '" title="' . h("status = '$v'") . '"><i></i>' . h($label) . '</span>';
}

// Nhãn phụ cùng kiểu với badge (chấm 6px + chữ), không dùng viên màu.
function pill(string $text, string $color = 'gray'): string { return '<span class="badge badge-' . $color . '"><i></i>' . h($text) . '</span>'; }

function initials(string $name): string {
    $w = preg_split('/\s+/u', trim($name)) ?: [''];
    return mb_strtoupper(mb_substr(end($w), 0, 1));
}

function avatar(?string $name, int $id = 0, string $size = ''): string {
    $name = (string)$name;
    $c = crc32($name) % 8;   // màu theo tên: cùng một người luôn cùng màu ở mọi trang
    return '<span class="avatar av-' . $c . ($size ? " avatar-$size" : '') . '" title="' . h($name) . '">' . h(initials($name)) . '</span>';
}

function person(?string $name, int $id = 0, string $sub = ''): string {
    $link = $id ? '<a href="profile.php?id=' . $id . '">' . h($name) . '</a>' : h($name);
    return '<span class="person">' . avatar($name, $id, 'sm') . '<span><span class="person-name">' . $link . '</span>'
         . ($sub !== '' ? '<span class="person-sub">' . $sub . '</span>' : '') . '</span></span>';
}

function ago(?string $dt): string {
    if (!$dt) return '—';
    $s = time() - strtotime($dt);
    if ($s < 0) return date('d/m/Y', strtotime($dt));
    if ($s < 60) return 'vừa xong';
    if ($s < 3600) return intdiv($s, 60) . ' phút trước';
    if ($s < 86400) return intdiv($s, 3600) . ' giờ trước';
    if ($s < 86400 * 30) return intdiv($s, 86400) . ' ngày trước';
    return date('d/m/Y', strtotime($dt));
}

function fdate(?string $dt): string { return $dt ? date('d/m/Y', strtotime($dt)) : '—'; }

// Nhãn hạn công việc: còn x ngày / hôm nay / quá hạn x ngày
function due_chip(?string $due, string $status): string {
    if (!$due) return '';
    $d = (int) floor((strtotime($due) - strtotime('today')) / 86400);
    if ($status === 'done') return '<span class="due">' . icon('calendar') . fdate($due) . '</span>';
    if ($d < 0)  return '<span class="due due-late">' . icon('alert') . 'Quá hạn ' . (-$d) . ' ngày</span>';
    if ($d === 0) return '<span class="due due-soon">' . icon('clock') . 'Hạn hôm nay</span>';
    if ($d <= 3) return '<span class="due due-soon">' . icon('clock') . "Còn $d ngày</span>";
    return '<span class="due">' . icon('calendar') . fdate($due) . '</span>';
}

function chips(?string $csv, string $sep = ', ', string $cls = 'chip'): string {
    if (!$csv) return '';
    $o = '';
    foreach (explode($sep, $csv) as $c) $o .= '<span class="' . $cls . '">' . h($c) . '</span>';
    return $o;
}

function empty_state(string $title, string $text = '', string $ic = 'inbox', string $action = ''): string {
    return '<div class="empty">' . icon($ic) . '<b>' . h($title) . '</b>' . ($text ? '<p>' . $text . '</p>' : '') . $action . '</div>';
}

// ---------------------------------------------------------------------
// Icon SVG nội tuyến (nét 2px, 24×24)
// ---------------------------------------------------------------------
function icon(string $n, string $cls = ''): string {
    static $P = [
        'dashboard' => '<rect x="3" y="3" width="7" height="9" rx="1.5"/><rect x="14" y="3" width="7" height="5" rx="1.5"/><rect x="14" y="12" width="7" height="9" rx="1.5"/><rect x="3" y="16" width="7" height="5" rx="1.5"/>',
        'folder'    => '<path d="M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.7-.9l-.8-1.2A2 2 0 0 0 7.9 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
        'briefcase' => '<rect x="2" y="7" width="20" height="14" rx="2"/><path d="M16 21V5a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v16"/>',
        'inbox'     => '<path d="M22 12h-6l-2 3h-4l-2-3H2"/><path d="M5.5 5.1 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.5-6.9A2 2 0 0 0 16.8 4H7.2a2 2 0 0 0-1.7 1.1Z"/>',
        'tasks'     => '<path d="m9 11 3 3L22 4"/><path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/>',
        'user'      => '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
        'users'     => '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.9M16 3.1a4 4 0 0 1 0 7.8"/>',
        'search'    => '<circle cx="11" cy="11" r="7"/><path d="m21 21-4.3-4.3"/>',
        'bell'      => '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a2 2 0 0 0 3.4 0"/>',
        'logout'    => '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><path d="m16 17 5-5-5-5M21 12H9"/>',
        'plus'      => '<path d="M12 5v14M5 12h14"/>',
        'menu'      => '<path d="M4 6h16M4 12h16M4 18h16"/>',
        'x'         => '<path d="M18 6 6 18M6 6l12 12"/>',
        'clock'     => '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
        'alert'     => '<path d="m21.7 18-8-14a2 2 0 0 0-3.4 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.7-3Z"/><path d="M12 9v4M12 17h.01"/>',
        'link'      => '<path d="M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7"/><path d="M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7"/>',
        'edit'      => '<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"/>',
        'trash'     => '<path d="M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
        'back'      => '<path d="m12 19-7-7 7-7M19 12H5"/>',
        'arrow'     => '<path d="M5 12h14M12 5l7 7-7 7"/>',
        'calendar'  => '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
        'sparkles'  => '<path d="m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3Z"/>',
        'check'     => '<path d="M20 6 9 17l-5-5"/>',
        'activity'  => '<path d="M22 12h-4l-3 9L9 3l-3 9H2"/>',
        'code'      => '<path d="m16 18 6-6-6-6M8 6l-6 6 6 6"/>',
        'shield'    => '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10Z"/>',
        'repeat'    => '<path d="m17 2 4 4-4 4"/><path d="M3 11v-1a4 4 0 0 1 4-4h14"/><path d="m7 22-4-4 4-4"/><path d="M21 13v1a4 4 0 0 1-4 4H3"/>',
        'target'    => '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1"/>',
        'send'      => '<path d="m22 2-7 20-4-9-9-4Z"/><path d="M22 2 11 13"/>',
        'layers'    => '<path d="m12 2 10 5-10 5L2 7Z"/><path d="m2 17 10 5 10-5"/><path d="m2 12 10 5 10-5"/>',
        'external'  => '<path d="M15 3h6v6M10 14 21 3M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/>',
        'database'  => '<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14c0 1.7 4 3 9 3s9-1.3 9-3V5"/><path d="M3 12c0 1.7 4 3 9 3s9-1.3 9-3"/>',
        'chart'     => '<path d="M3 3v18h18"/><path d="M7 16v-4M12 16V8M17 16v-7"/>',
        'filter'    => '<path d="M22 3H2l8 9.5V19l4 2v-8.5Z"/>',
        'log'       => '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8Z"/><path d="M14 2v6h6M16 13H8M16 17H8M10 9H8"/>',
        'pause'     => '<rect x="6" y="4" width="4" height="16" rx="1"/><rect x="14" y="4" width="4" height="16" rx="1"/>',
    ];
    return '<svg class="ic ' . $cls . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'
         . ($P[$n] ?? '') . '</svg>';
}

// ---------------------------------------------------------------------
// Biểu đồ (SVG / CSS, không cần thư viện)
// ---------------------------------------------------------------------
// Điểm / tiến độ: số % (mono) + thanh mảnh. $pct = null nghĩa là chưa có dữ liệu.
// Mức 0% bị làm mờ, ≥ 50% đậm, 100% dùng màu nhấn — để mắt dừng ở chỗ phù hợp cao.
function score(?float $pct, string $size = '', string $label = '', string $title = ''): string {
    $p = $pct === null ? 0 : max(0, min(100, $pct));
    $txt = $pct === null ? '—' : rtrim(rtrim(number_format($p, 1, '.', ''), '0'), '.') . '%';
    $tone = $pct === null ? 'na' : ($p <= 0 ? 'zero' : ($p >= 100 ? 'full' : ($p >= 50 ? 'high' : 'mid')));
    return '<span class="score score-' . $tone . ($size ? " $size" : '') . '"' . ($title ? ' title="' . h($title) . '"' : '') . '><b>' . $txt . '</b>'
         . ($label ? '<small>' . h($label) . '</small>' : '') . '<i><span style="width:' . $p . '%"></span></i></span>';
}

// Biểu đồ vòng nhiều phần: $segs = [[nhãn, giá trị, màu CSS], ...]
function donut(array $segs, string $centerTop, string $centerSub): string {
    $total = array_sum(array_column($segs, 1)) ?: 1;
    $off = 25; $c = '';
    foreach ($segs as [$label, $v, $color]) {
        if ($v <= 0) continue;
        $pct = 100 * $v / $total;
        $c .= '<circle cx="21" cy="21" r="15.9155" fill="none" stroke="' . $color . '" stroke-dasharray="'
            . round($pct, 3) . ' ' . round(100 - $pct, 3) . '" stroke-dashoffset="' . round($off, 3) . '"><title>' . h($label) . ": $v</title></circle>";
        $off -= $pct;
    }
    $legend = '';
    foreach ($segs as [$label, $v, $color])
        $legend .= '<li><i style="background:' . $color . '"></i>' . h($label) . '<b>' . (int)$v . '</b></li>';
    return '<div class="donut"><div class="donut-fig"><svg viewBox="0 0 42 42"><circle cx="21" cy="21" r="15.9155" fill="none" stroke="var(--gray-100)" stroke-width="3.2"/>'
         . $c . '</svg><span><b>' . h($centerTop) . '</b><small>' . h($centerSub) . '</small></span></div><ul class="legend">' . $legend . '</ul></div>';
}

// Thanh ngang: $rows = [[nhãn, giá trị, ghi chú], ...]
function hbars(array $rows, string $color = 'var(--primary)'): string {
    $max = max(array_column($rows, 1) ?: [1]) ?: 1;
    $o = '<ul class="hbars">';
    foreach ($rows as $r)
        $o .= '<li><span class="hb-label">' . h($r[0]) . '</span><span class="hb-track"><span style="width:' . round(100 * $r[1] / $max, 1)
            . '%;background:' . $color . '"></span></span><span class="hb-val">' . (int)$r[1] . (isset($r[2]) ? '<small>' . h($r[2]) . '</small>' : '') . '</span></li>';
    return $o . '</ul>';
}

// Cột đứng theo ngày: $rows = [[nhãn, giá trị], ...]
function columns(array $rows): string {
    $max = max(array_column($rows, 1) ?: [1]) ?: 1;
    $o = '<div class="cols">';
    foreach ($rows as [$label, $v])
        $o .= '<div class="col-bar" title="' . h($label) . ": $v đơn\"><span class=\"cb-val\">" . ($v ?: '') . '</span><span class="cb" style="height:'
            . max(2, round(100 * $v / $max)) . '%"></span><span class="cb-label">' . h($label) . '</span></div>';
    return $o . '</div>';
}

function meter(int $value, int $total, string $cls = ''): string {
    $p = $total > 0 ? min(100, round(100 * $value / $total)) : 0;
    return '<div class="meter ' . $cls . '"><span style="width:' . $p . '%"></span></div>';
}

// Mức kỹ năng 1–5 dạng chấm; $need = mức yêu cầu tối thiểu (đánh dấu).
function level_dots(int $level, int $need = 0): string {
    $o = '<span class="dots" title="Mức ' . $level . '/5' . ($need ? ", cần ≥ $need" : '') . '">';
    for ($i = 1; $i <= 5; $i++)
        $o .= '<i class="' . ($i <= $level ? 'on' : '') . ($need && $i === $need ? ' need' : '') . '"></i>';
    return $o . '</span>';
}

// ---------------------------------------------------------------------
// Form và nút
// ---------------------------------------------------------------------
// Bảng HTML đơn giản từ một result set.
function table(array $rows, ?array $cols = null, ?callable $extra = null, string $extraTitle = ''): string {
    if (!$rows) return empty_state('Không có dữ liệu');
    $cols = $cols ?? array_combine(array_keys($rows[0]), array_keys($rows[0]));
    $out = '<div class="table-wrap"><table class="table"><thead><tr>';
    foreach ($cols as $label) $out .= '<th>' . h($label) . '</th>';
    if ($extra) $out .= '<th>' . h($extraTitle) . '</th>';
    $out .= '</tr></thead><tbody>';
    foreach ($rows as $r) {
        $out .= '<tr>';
        foreach (array_keys($cols) as $k) $out .= '<td>' . h($r[$k] ?? '') . '</td>';
        if ($extra) $out .= '<td class="nowrap">' . $extra($r) . '</td>';
        $out .= '</tr>';
    }
    return $out . '</tbody></table></div>';
}

// Nút POST một thao tác (gửi tới action.php). $confirm: hỏi lại trước khi gửi.
function action_button(string $act, array $fields, string $label, string $cls = 'btn-outline', string $back = '', string $confirm = '', string $ic = ''): string {
    $out = '<form method="post" action="action.php" class="inline"' . ($confirm ? ' data-confirm="' . h($confirm) . '"' : '') . '>';
    $out .= '<input type="hidden" name="act" value="' . h($act) . '">';
    $out .= '<input type="hidden" name="back" value="' . h($back ?: here()) . '">';
    foreach ($fields as $k => $v) $out .= '<input type="hidden" name="' . h($k) . '" value="' . h($v) . '">';
    $aria = $label === '' ? ' aria-label="' . h($confirm ?: $act) . '" title="' . h($confirm ?: $act) . '"' : '';   // nút chỉ có icon
    return $out . '<button class="btn btn-sm ' . h($cls) . '"' . $aria . '>' . ($ic ? icon($ic) : '') . h($label) . '</button></form>';
}

function hidden_common(string $act, string $back = ''): string {
    return '<input type="hidden" name="act" value="' . h($act) . '"><input type="hidden" name="back" value="' . h($back ?: here()) . '">';
}

function opts(array $rows, string $v, string $l, $selected = null): string {
    $o = '';
    foreach ($rows as $r)
        $o .= '<option value="' . h($r[$v]) . '"' . ((string)$selected === (string)$r[$v] ? ' selected' : '') . '>' . h($r[$l]) . '</option>';
    return $o;
}

function dialog_start(string $id, string $title, string $sub = ''): void {
    echo '<dialog id="' . h($id) . '" class="modal"><div class="modal-head"><div><h3>' . h($title) . '</h3>'
       . ($sub ? '<p>' . $sub . '</p>' : '') . '</div><button type="button" class="icon-btn" data-close aria-label="Đóng">' . icon('x') . '</button></div><div class="modal-body">';
}
function dialog_end(): void { echo '</div></dialog>'; }

// Hộp thoại tạo dự án (dùng ở trang chủ và trang Dự án). Mở bằng nút data-open hoặc #new-project trên URL.
function project_create_dialog(): void {
    $domains = q('SELECT id, name FROM domain ORDER BY id');
    dialog_start('dlg-new-project', 'Tạo dự án mới', 'FR03 · Bạn sẽ là owner đầu tiên. CSDL bắt buộc ít nhất một lĩnh vực (BR4).'); ?>
    <form method="post" action="action.php" class="form"><?= hidden_common('create_project', 'projects.php') ?>
      <label>Tên dự án<input name="title" required maxlength="200" placeholder="VD: Ứng dụng đặt lịch phòng lab"></label>
      <label>Mô tả<textarea name="description" rows="4" placeholder="Mục tiêu, tình hình hiện tại, nhu cầu hỗ trợ"></textarea></label>
      <label>Kho mã <span class="opt">không bắt buộc</span><input name="repository_url" placeholder="https://github.com/..."></label>
      <fieldset><legend>Lĩnh vực</legend><div class="check-grid">
        <?php foreach ($domains as $d): ?>
          <label class="check"><input type="checkbox" name="domain_ids[]" value="<?= (int)$d['id'] ?>"><span><?= h($d['name']) ?></span></label>
        <?php endforeach; ?></div>
        <small class="hint">Thử bỏ trống để thấy CSDL chặn với mã <b>BR4</b>.</small></fieldset>
      <div class="form-actions"><button type="button" class="btn btn-ghost" data-close>Hủy</button><button class="btn btn-primary"><?= icon('plus') ?>Tạo dự án</button></div>
    </form>
    <?php dialog_end();
}

// ---------------------------------------------------------------------
// Thông báo (chuông): đọc từ CSDL mỗi lần tải trang
// ---------------------------------------------------------------------
function notifications(int $me): array {
    $n = [];
    foreach (q("SELECT h.id, p.title, u.full_name, h.requested_at FROM project_handover h
                  JOIN project p ON p.id = h.project_id JOIN users u ON u.id = h.from_user_id
                 WHERE h.to_user_id = ? AND h.status = 'pending'", [$me]) as $r)
        $n[] = ['repeat', 'amber', '<b>' . h($r['full_name']) . '</b> muốn bàn giao quyền owner dự án <b>' . h($r['title']) . '</b>', 'index.php#handover', $r['requested_at']];
    foreach (q("SELECT p.id, p.title, COUNT(*) AS n, MAX(a.applied_at) AS t
                  FROM application a JOIN positions po ON po.id = a.position_id JOIN project p ON p.id = po.project_id
                  JOIN project_member pm ON pm.project_id = p.id AND pm.user_id = ? AND pm.role = 'owner' AND pm.left_at IS NULL
                 WHERE a.status = 'pending' GROUP BY p.id, p.title", [$me]) as $r)
        $n[] = ['inbox', 'blue', '<b>' . (int)$r['n'] . ' đơn</b> chờ bạn duyệt ở <b>' . h($r['title']) . '</b>', 'project.php?id=' . (int)$r['id'] . '&tab=applications', $r['t']];
    foreach (q("SELECT a.status, po.id, po.title AS pos, p.title, a.decided_at FROM application a
                  JOIN positions po ON po.id = a.position_id JOIN project p ON p.id = po.project_id
                 WHERE a.applicant_id = ? AND a.status IN ('accepted','rejected') AND a.decided_at >= NOW() - INTERVAL 14 DAY", [$me]) as $r)
        $n[] = $r['status'] === 'accepted'
            ? ['check', 'green', 'Đơn vào <b>' . h($r['pos']) . '</b> (' . h($r['title']) . ') đã được <b>chấp nhận</b>', 'position.php?id=' . (int)$r['id'], $r['decided_at']]
            : ['x', 'red', 'Đơn vào <b>' . h($r['pos']) . '</b> (' . h($r['title']) . ') bị từ chối', 'applications.php', $r['decided_at']];
    foreach (q("SELECT t.title, t.due_date, p.id FROM task t
                  JOIN task_assignment ta ON ta.task_id = t.id AND ta.user_id = ? AND ta.unassigned_at IS NULL
                  JOIN project p ON p.id = t.project_id
                 WHERE t.status <> 'done' AND t.due_date IS NOT NULL AND t.due_date <= CURDATE() + INTERVAL 3 DAY", [$me]) as $r) {
        $late = $r['due_date'] < date('Y-m-d');
        $n[] = ['clock', $late ? 'red' : 'amber', 'Công việc <b>' . h($r['title']) . '</b> ' . ($late ? 'đã quá hạn' : 'sắp đến hạn') . ' (' . fdate($r['due_date']) . ')',
                'project.php?id=' . (int)$r['id'] . '&tab=tasks', $r['due_date'] . ' 00:00:00'];
    }
    foreach (q("SELECT p.id, p.title, p.last_activity_at FROM project p
                  JOIN project_member pm ON pm.project_id = p.id AND pm.user_id = ? AND pm.role = 'owner' AND pm.left_at IS NULL
                 WHERE p.status = 'active' AND p.last_activity_at < NOW() - INTERVAL 14 DAY", [$me]) as $r)
        $n[] = ['pause', 'amber', 'Dự án <b>' . h($r['title']) . '</b> không có hoạt động từ ' . fdate($r['last_activity_at']) . ' (FR11)', 'project.php?id=' . (int)$r['id'], $r['last_activity_at']];
    usort($n, fn($a, $b) => strcmp($b[4], $a[4]));
    return $n;
}

// ---------------------------------------------------------------------
// Khung trang
// ---------------------------------------------------------------------
function render_flash(): void {
    $list = $_SESSION['flash'] ?? [];
    unset($_SESSION['flash']);
    if (!$list) return;
    echo '<div class="toasts" role="status" aria-live="polite">';
    foreach ($list as [$t, $m]) {
        $ok = $t === 'ok';
        $code = '';
        if (!$ok && preg_match('/^((?:BR|FR)\d+):\s*(.*)$/su', $m, $mm)) { $code = $mm[1]; $m = $mm[2]; }
        echo '<div class="toast ' . ($ok ? 'toast-ok' : 'toast-err') . '">' . icon($ok ? 'check' : 'shield')
           . '<div><b>' . ($ok ? 'Thành công' : ($code ? 'CSDL đã chặn thao tác' : 'Không thực hiện được')) . '</b>'
           . '<p>' . ($code ? '<span class="rule">' . h($code) . '</span>' : '') . h($m) . '</p></div>'
           . '<button class="toast-x" aria-label="Đóng">' . icon('x') . "</button></div>\n";
    }
    echo '</div>';
}

function page_start(string $title, string $nav = ''): void {
    $me = uid();
    $u = $me ? (q('SELECT full_name, email FROM users WHERE id=?', [$me])[0] ?? null) : null;
    if ($me && !$u) { $_SESSION = []; header('Location: login.php'); exit; }   // DB vừa dựng lại, phiên cũ không còn
    $notes = notifications($me);
    $pendingReview = (int)(q("SELECT COUNT(*) n FROM application a JOIN positions po ON po.id = a.position_id
                              JOIN project_member pm ON pm.project_id = po.project_id AND pm.user_id = ? AND pm.role = 'owner' AND pm.left_at IS NULL
                             WHERE a.status = 'pending'", [$me])[0]['n'] ?? 0);
    $NAV = [
        'dashboard'    => ['index.php', 'dashboard', 'Bàn làm việc', 0],
        'projects'     => ['projects.php', 'folder', 'Dự án', 0],
        'positions'    => ['positions.php', 'briefcase', 'Vị trí tuyển', 0],
        'applications' => ['applications.php', 'inbox', 'Đơn ứng tuyển', $pendingReview],
        'tasks'        => ['tasks.php', 'tasks', 'Công việc của tôi', 0],
        'profile'      => ['profile.php', 'user', 'Hồ sơ & kỹ năng', 0],
    ];
    ?><!doctype html>
<html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= h($title) ?> · CoLab Nhóm 9</title>
<?= FAVICON ?>
<link href="style.css" rel="stylesheet">
<script src="app.js" defer></script>
</head><body>
<a class="skip-link" href="#main-content">Đến nội dung chính</a>
<div class="app">
  <aside class="sidebar" id="sidebar">
    <a class="brand" href="index.php"><span class="logo"><?= LOGO ?></span>
      <span><b>CoLab</b><small>Không gian cộng tác</small></span></a>
    <nav class="nav" aria-label="Điều hướng chính">
      <span class="nav-label">Không gian làm việc</span>
      <?php foreach ($NAV as $k => [$href, $ic, $label, $count]): ?>
        <a href="<?= $href ?>" class="nav-item<?= $k === $nav ? ' active' : '' ?>"<?= $k === $nav ? ' aria-current="page"' : '' ?>><?= icon($ic) ?><span><?= h($label) ?></span><?= $count ? '<em>' . $count . '</em>' : '' ?></a>
      <?php endforeach; ?>
    </nav>
    <details class="db-note"><summary><?= icon('database') ?>Luật nằm trong CSDL</summary>
      <p>Mọi thao tác ghi đều <code>CALL sp_…</code> trên MariaDB. Lỗi hiện nguyên mã luật BR/FR.</p></details>
    <div class="me">
      <?= avatar($u['full_name'], $me) ?>
      <div class="me-info"><b><?= h($u['full_name']) ?></b><small><?= h($u['email']) ?></small></div>
      <a class="icon-btn" href="logout.php" title="Đăng xuất" aria-label="Đăng xuất"><?= icon('logout') ?></a>
    </div>
  </aside>
  <div class="scrim" data-toggle-sidebar></div>
  <div class="main">
    <header class="topbar">
      <button class="icon-btn only-mobile" data-toggle-sidebar aria-label="Mở menu"><?= icon('menu') ?></button>
      <form class="search" action="projects.php" role="search"><?= icon('search') ?><input name="kw" placeholder="Tìm dự án theo tên, mô tả…" aria-label="Tìm dự án"><kbd>/</kbd></form>
      <div class="topbar-right">
        <details class="dropdown notif">
          <summary class="icon-btn" aria-label="Thông báo"><?= icon('bell') ?><?= $notes ? '<span class="dot">' . count($notes) . '</span>' : '' ?></summary>
          <div class="menu menu-notif">
            <div class="menu-head"><b>Thông báo</b><span><?= count($notes) ?> mục</span></div>
            <?php if (!$notes): ?><div class="menu-empty"><?= icon('check') ?>Bạn đã xem hết thông báo.</div><?php endif; ?>
            <?php foreach (array_slice($notes, 0, 12) as [$ic, $color, $html, $link, $t]): ?>
              <a class="notif-item" href="<?= h($link) ?>"><span class="notif-ic tone-<?= $color ?>"><?= icon($ic) ?></span><span><?= $html ?><small><?= h(ago($t)) ?></small></span></a>
            <?php endforeach; ?>
          </div>
        </details>
        <details class="dropdown">
          <summary class="user-chip"><?= avatar($u['full_name'], $me, 'sm') ?><span class="hide-sm"><?= h($u['full_name']) ?></span></summary>
          <div class="menu">
            <a href="profile.php"><?= icon('user') ?>Hồ sơ của tôi</a>
            <a href="applications.php"><?= icon('inbox') ?>Đơn ứng tuyển</a>
            <a href="logout.php"><?= icon('logout') ?>Đăng xuất</a>
          </div>
        </details>
      </div>
    </header>
    <main class="content" id="main-content">
<?php render_flash();
}

function page_head(string $title, string $sub = '', string $actions = '', string $crumb = ''): void {
    echo '<div class="page-head"><div>' . ($crumb ? '<div class="crumb">' . $crumb . '</div>' : '') . '<h1>' . h($title) . '</h1>'
       . ($sub ? '<p>' . $sub . '</p>' : '') . '</div>' . ($actions ? '<div class="page-actions">' . $actions . '</div>' : '') . '</div>';
}

function page_end(): void {
    echo '<footer class="foot">CoLab — bài tập lớn Cơ sở dữ liệu của Nhóm 9. Mọi luật nghiệp vụ chạy trong MariaDB.</footer></main></div></div></body></html>';
}

// Khung cho trang đăng nhập / đăng ký (chưa có phiên).
function auth_start(string $title): void { ?><!doctype html>
<html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= h($title) ?> · CoLab Nhóm 9</title><?= FAVICON ?><link href="style.css" rel="stylesheet"><script src="app.js" defer></script></head>
<body class="auth-body"><div class="auth">
  <section class="auth-hero">
    <a class="brand" href="login.php"><span class="logo"><?= LOGO ?></span><span><b>CoLab</b><small>Không gian cộng tác</small></span></a>
    <div class="hero-copy">
      <h2>Ý tưởng của bạn.<br>Đồng đội của chúng ta.</h2>
      <p>Kết nối những kỹ năng khác nhau để cùng làm nên một dự án. Tìm đồng đội, chia sẻ công việc và tiến về phía trước.</p>
      <div class="collab-art" role="img" aria-label="Minh họa các thành viên thiết kế, lập trình và dữ liệu cùng kết nối trong một dự án">
        <svg class="collab-lines" viewBox="0 0 480 240" aria-hidden="true"><path d="M95 55C95 120 240 65 240 120S390 140 390 190M370 45C300 45 310 120 240 120S95 150 95 200" fill="none" stroke="currentColor" stroke-width="2" stroke-dasharray="6 6"/></svg>
        <span class="collab-person person-design"><span class="collab-symbol"><?= icon('edit') ?></span>Thiết kế</span>
        <span class="collab-person person-code"><span class="collab-symbol"><?= icon('code') ?></span>Lập trình</span>
        <span class="collab-center"><?= LOGO ?><b>Cùng một mục tiêu</b><small>Mỗi người một thế mạnh</small></span>
        <span class="collab-person person-data"><span class="collab-symbol"><?= icon('chart') ?></span>Dữ liệu</span>
        <span class="collab-done"><?= icon('check') ?>Cùng nhau hoàn thành</span>
      </div>
      <ul class="hero-list">
        <li><?= icon('target') ?>Tìm vị trí phù hợp với kỹ năng</li>
        <li><?= icon('tasks') ?>Theo dõi công việc cùng đội nhóm</li>
      </ul>
    </div>
    <div class="hero-foot"><?= icon('users') ?>CoLab · Dự án học phần Cơ sở dữ liệu · Nhóm 9</div>
  </section>
  <section class="auth-panel">
<?php render_flash();
}
function auth_end(): void { echo '</section></div></body></html>'; }
