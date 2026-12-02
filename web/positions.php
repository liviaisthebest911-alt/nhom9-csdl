<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR05: tìm vị trí theo từ khóa, lĩnh vực, kỹ năng, chỉ vị trí còn chỗ (sp_search_positions)
// kèm mức phù hợp của tôi (sp_suggest_positions).
$domains = q('SELECT id, name FROM domain ORDER BY id');
$skills  = q('SELECT id, name FROM skill ORDER BY name');
$kw = trim($_GET['kw'] ?? ''); $dom = $_GET['domain'] ?? ''; $sk = $_GET['skill'] ?? '';
$avail = isset($_GET['f']) ? (int) !empty($_GET['avail']) : 1;   // mặc định chỉ vị trí còn chỗ
$sort = $_GET['sort'] ?? '';

$rows = call_sp('sp_search_positions', [$kw ?: null, $dom ?: null, $sk ?: null, $avail, 100, 0])[0] ?? [];
$match = array_column(call_sp('sp_suggest_positions', [$me])[0] ?? [], null, 'position_id');
$pending  = array_flip(array_column(q("SELECT position_id FROM application WHERE applicant_id = ? AND status = 'pending'", [$me]), 'position_id'));
$assigned = array_flip(array_column(q('SELECT position_id FROM position_assignment WHERE user_id = ? AND ended_at IS NULL', [$me]), 'position_id'));
$score = fn($r) => isset($match[$r['position_id']]) && is_numeric($match[$r['position_id']]['muc_phu_hop']) ? (float)$match[$r['position_id']]['muc_phu_hop'] : -1;
if ($sort === 'match') usort($rows, fn($a, $b) => $score($b) <=> $score($a));

page_start('Vị trí tuyển', 'positions');
page_head('Vị trí đang tuyển', 'Tìm vị trí phù hợp với kỹ năng của bạn. Mức phù hợp = số kỹ năng bạn đạt / số kỹ năng vị trí yêu cầu.'); ?>

<form class="filters card" method="get"><input type="hidden" name="f" value="1">
  <label class="f-grow"><span><?= icon('search') ?></span><input name="kw" value="<?= h($kw) ?>" placeholder="VD: thiết kế, backend, dữ liệu…"></label>
  <select name="domain" aria-label="Lĩnh vực"><option value="">Mọi lĩnh vực</option><?= opts($domains, 'id', 'name', $dom) ?></select>
  <select name="skill" aria-label="Kỹ năng"><option value="">Mọi kỹ năng</option><?= opts($skills, 'id', 'name', $sk) ?></select>
  <select name="sort" aria-label="Sắp xếp"><option value="">Liên quan nhất</option><option value="match" <?= $sort === 'match' ? 'selected' : '' ?>>Phù hợp với tôi nhất</option></select>
  <label class="switch"><input type="checkbox" name="avail" value="1" <?= $avail ? 'checked' : '' ?>><span></span>Chỉ còn chỗ</label>
  <button class="btn btn-dark"><?= icon('filter') ?>Lọc</button>
</form>

<p class="result-count"><?= count($rows) ?> vị trí<?= $kw !== '' ? ' cho “' . h($kw) . '”' : '' ?><?= $avail ? ' · đang mở, còn chỗ, dự án đang nhận đơn' : '' ?></p>

<?php if (!$rows): ?>
  <div class="card"><?= empty_state('Không có vị trí phù hợp bộ lọc', 'Thử bỏ “Chỉ còn chỗ” hoặc đổi từ khóa.', 'briefcase') ?></div>
<?php else: ?>
<div class="cards">
  <?php foreach ($rows as $r): $m = $match[$r['position_id']] ?? null; $id = (int)$r['position_id']; ?>
    <article class="pcard">
      <div class="pcard-top">
        <?= pill($r['tinh_trang'], $r['tinh_trang'] === 'Đang mở tuyển' ? 'green' : ($r['tinh_trang'] === 'Đủ người' ? 'indigo' : 'gray')) ?>
        <?php if (isset($assigned[$id])): ?><?= pill('Bạn đang đảm nhiệm', 'violet') ?>
        <?php elseif (isset($pending[$id])): ?><?= pill('Đã ứng tuyển', 'amber') ?><?php endif; ?>
      </div>
      <div class="pos-head">
        <div><h3><a href="position.php?id=<?= $id ?>" class="stretch"><?= h($r['position_title']) ?></a></h3>
          <p class="muted"><?= icon('folder') ?><?= h($r['project_title']) ?> · <?= h(status_label('project', $r['project_status'])) ?></p></div>
        <?= $m && is_numeric($m['muc_phu_hop']) ? score((float)$m['muc_phu_hop'], '', 'phù hợp') : score(null, '', 'phù hợp', 'Chưa có tiêu chí hoặc vị trí không nhận đơn') ?>
      </div>
      <div class="chips"><?= $r['ky_nang_yeu_cau'] ? chips($r['ky_nang_yeu_cau']) : '<span class="chip chip-dashed">Chưa có tiêu chí kỹ năng</span>' ?></div>
      <div class="pcard-progress"><span><?= (int)$r['filled'] ?>/<?= (int)$r['slots'] ?> người</span><b>còn <?= (int)$r['remaining_slots'] ?> chỗ</b></div>
      <?= meter((int)$r['filled'], (int)$r['slots'], 'meter-green') ?>
      <div class="pcard-foot"><span class="muted"><?= $m && is_numeric($m['muc_phu_hop']) ? 'Bạn đạt ' . (int)$m['so_ky_nang_dat'] . '/' . (int)$m['tong_ky_nang_yeu_cau'] . ' kỹ năng' : '&nbsp;' ?></span>
        <span class="link">Xem chi tiết <?= icon('arrow') ?></span></div>
    </article>
  <?php endforeach; ?>
</div>
<?php endif; ?>
<?php page_end();
