<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR05: tìm dự án theo từ khóa, lĩnh vực, kỹ năng (sp_search_projects); FR03: tạo dự án
$domains = q('SELECT id, name FROM domain ORDER BY id');
$skills  = q('SELECT id, name FROM skill ORDER BY name');
$view = ($_GET['view'] ?? '') === 'mine' ? 'mine' : 'all';
$kw = trim($_GET['kw'] ?? ''); $dom = $_GET['domain'] ?? ''; $sk = $_GET['skill'] ?? ''; $st = $_GET['status'] ?? '';

$progress = array_column(q('SELECT project_id, total_tasks, done_tasks, progress_percent FROM v_project_progress'), null, 'project_id');
$memberCount = array_column(q('SELECT project_id, COUNT(*) n FROM project_member WHERE left_at IS NULL GROUP BY project_id'), 'n', 'project_id');
$myRole = array_column(q('SELECT project_id, role FROM project_member WHERE user_id = ? AND left_at IS NULL', [$me]), 'role', 'project_id');

if ($view === 'mine') {
    $rows = q("SELECT p.id, p.title, p.description, p.status, p.last_activity_at,
                      (SELECT GROUP_CONCAT(d.name ORDER BY d.name SEPARATOR ', ') FROM project_domain pd JOIN domain d ON d.id = pd.domain_id WHERE pd.project_id = p.id) AS domains,
                      (SELECT u.full_name FROM project_member o JOIN users u ON u.id = o.user_id WHERE o.project_id = p.id AND o.role = 'owner' AND o.left_at IS NULL) AS owner_name,
                      (SELECT COUNT(*) FROM positions po WHERE po.project_id = p.id AND po.status = 'open') AS open_positions,
                      m.role, m.left_at
                 FROM project_member m JOIN project p ON p.id = m.project_id
                WHERE m.user_id = ? ORDER BY m.left_at IS NOT NULL, p.last_activity_at DESC", [$me]);
} else {
    $rows = call_sp('sp_search_projects', [$kw ?: null, $dom ?: null, $sk ?: null, 100, 0])[0] ?? [];
}
$total = count($rows);
if ($st !== '') $rows = array_values(array_filter($rows, fn($r) => $r['status'] === $st));
$filtered = $kw !== '' || $dom !== '' || $sk !== '' || $st !== '';

page_start('Dự án', 'projects');
echo '<section class="work-page projects-page">';
page_head('Dự án', $view === 'mine' ? 'Các dự án bạn đang hoặc đã từng tham gia.' : 'Tìm một đội nhóm. Góp thêm một thế mạnh.',
    '<button class="btn btn-primary" data-open="dlg-new-project">' . icon('plus') . 'Tạo dự án</button>'); ?>

<div class="toolbar page-tabs">
  <div class="seg">
    <a href="projects.php" class="<?= $view === 'all' ? 'on' : '' ?>">Khám phá</a>
    <a href="projects.php?view=mine" class="<?= $view === 'mine' ? 'on' : '' ?>">Dự án của tôi <em><?= count($myRole) ?></em></a>
  </div>
</div>

<form class="filters browse-filters" method="get">
  <?php if ($view === 'mine'): ?><input type="hidden" name="view" value="mine"><?php endif; ?>
  <?php if ($view === 'all'): ?>
  <label class="f-grow"><span><?= icon('search') ?></span><input name="kw" aria-label="Tìm dự án theo tên hoặc mô tả" value="<?= h($kw) ?>" placeholder="Từ khóa trong tên hoặc mô tả…"></label>
  <select name="domain" aria-label="Lĩnh vực"><option value="">Mọi lĩnh vực</option><?= opts($domains, 'id', 'name', $dom) ?></select>
  <select name="skill" aria-label="Kỹ năng cần"><option value="">Mọi kỹ năng cần</option><?= opts($skills, 'id', 'name', $sk) ?></select>
  <?php endif; ?>
  <select name="status" aria-label="Trạng thái"><option value="">Mọi trạng thái</option>
    <?php foreach (STATUS['project'] as $k => [$label]): ?><option value="<?= $k ?>" <?= $st === $k ? 'selected' : '' ?>><?= h($label) ?></option><?php endforeach; ?></select>
  <button class="btn btn-primary"><?= icon('filter') ?>Lọc</button>
  <?php if ($filtered): ?><a class="btn btn-ghost" href="projects.php<?= $view === 'mine' ? '?view=mine' : '' ?>">Xóa lọc</a><?php endif; ?>
</form>

<p class="result-count"><?= count($rows) ?> dự án<?= $filtered ? " (lọc từ $total)" : '' ?><?= $kw !== '' ? ' cho “' . h($kw) . '”' : '' ?></p>

<?php if (!$rows): ?>
  <div class="card"><?= empty_state('Không tìm thấy dự án phù hợp', 'Thử từ khóa khác hoặc bỏ bớt bộ lọc.', 'search') ?></div>
<?php else: ?>
<div class="cards project-catalog">
  <?php foreach ($rows as $p): $pg = $progress[$p['id']] ?? ['total_tasks' => 0, 'done_tasks' => 0, 'progress_percent' => null];
        $role = $p['role'] ?? ($myRole[$p['id']] ?? null); $left = !empty($p['left_at']); ?>
    <a class="pcard<?= $left ? ' is-dim' : '' ?>" href="project.php?id=<?= (int)$p['id'] ?>">
      <div class="pcard-top"><?= badge('project', $p['status']) ?>
        <?php if ($left): ?><?= pill('Đã rời', 'gray') ?><?php elseif ($role): ?><?= badge('role', $role) ?><?php endif; ?></div>
      <h3><?= h($p['title']) ?></h3>
      <p class="clamp"><?= h($p['description']) ?></p>
      <div class="chips"><?= chips($p['domains']) ?></div>
      <div class="pcard-progress"><span>Tiến độ <strong><?= (int)$pg['done_tasks'] ?>/<?= (int)$pg['total_tasks'] ?></strong> việc</span>
        <b><?= $pg['progress_percent'] === null ? 'Chưa có công việc' : (float)$pg['progress_percent'] . '%' ?></b></div>
      <?= meter((int)$pg['done_tasks'], (int)$pg['total_tasks']) ?>
      <div class="pcard-foot">
        <span class="person"><?= avatar($p['owner_name'], 0, 'xs') ?><span><?= h($p['owner_name']) ?></span></span>
        <span class="meta"><span title="Thành viên"><?= icon('users') ?><?= (int)($memberCount[$p['id']] ?? 0) ?></span>
          <span title="Vị trí đang mở" class="<?= $p['open_positions'] ? 'text-green' : '' ?>"><?= icon('briefcase') ?><?= (int)$p['open_positions'] ?> đang tuyển</span></span>
      </div>
    </a>
  <?php endforeach; ?>
</div>
<?php endif; ?>

<?php project_create_dialog(); echo '</section>'; page_end();
