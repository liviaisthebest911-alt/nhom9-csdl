<?php
require __DIR__ . '/lib.php';
$me = require_login();
// Bảng điều khiển: dự án của tôi (E, D), gợi ý vị trí (A — FR05), đơn của tôi (C — FR06),
// bàn giao gửi tới tôi (E — FR12), thống kê toàn nền tảng (chỉ SELECT trên bảng/view).

$myProjects = q("SELECT m.project_id, p.title, p.status, m.role, m.cac_vi_tri, v.total_tasks, v.done_tasks, v.progress_percent,
                        p.last_activity_at, (SELECT COUNT(*) FROM project_member x WHERE x.project_id = p.id AND x.left_at IS NULL) AS members
                   FROM v_project_members m JOIN project p ON p.id = m.project_id JOIN v_project_progress v ON v.project_id = p.id
                  WHERE m.user_id = ? AND m.left_at IS NULL
                  ORDER BY FIELD(p.status, 'active', 'planning', 'paused', 'completed', 'cancelled'), p.last_activity_at DESC", [$me]);
$myTasks = q("SELECT t.id, t.title, t.status, t.due_date, p.id AS pid, p.title AS ptitle
                FROM task t JOIN task_assignment ta ON ta.task_id = t.id AND ta.user_id = ? AND ta.unassigned_at IS NULL
                JOIN project p ON p.id = t.project_id
               WHERE t.status <> 'done' ORDER BY t.due_date IS NULL, t.due_date, t.id", [$me]);
$suggest  = call_sp('sp_suggest_positions', [$me])[0] ?? [];
$myApps   = call_sp('sp_my_applications', [$me])[0] ?? [];
$handover = q("SELECT h.id, p.title, h.from_user_id, u.full_name AS nguoi_giao, h.note, h.requested_at
                 FROM project_handover h JOIN project p ON p.id = h.project_id JOIN users u ON u.id = h.from_user_id
                WHERE h.to_user_id = ? AND h.status = 'pending'", [$me]);
$toReview = (int) q("SELECT COUNT(*) n FROM application a JOIN positions po ON po.id = a.position_id
                       JOIN project_member pm ON pm.project_id = po.project_id AND pm.user_id = ? AND pm.role = 'owner' AND pm.left_at IS NULL
                      WHERE a.status = 'pending'", [$me])[0]['n'];

$overdue    = count(array_filter($myTasks, fn($t) => $t['due_date'] && $t['due_date'] < date('Y-m-d')));
$pendingApps  = count(array_filter($myApps, fn($a) => $a['status'] === 'pending'));

// Thống kê toàn nền tảng
$byStatus = array_column(q('SELECT status, COUNT(*) n FROM project GROUP BY status'), 'n', 'status');
$demand = q("SELECT s.name, COUNT(DISTINCT r.position_id) AS demand,
                    (SELECT COUNT(*) FROM user_skill us WHERE us.skill_id = s.id AND us.level >= 3) AS supply
               FROM position_skill_requirement r JOIN skill s ON s.id = r.skill_id
               JOIN v_position_slots v ON v.position_id = r.position_id JOIN project p ON p.id = v.project_id
              WHERE v.status = 'open' AND v.remaining_slots > 0 AND p.status IN ('planning', 'active')
              GROUP BY s.id, s.name ORDER BY demand DESC, s.name LIMIT 7");
$perDay = array_column(q("SELECT DATE(applied_at) d, COUNT(*) n FROM application
                           WHERE applied_at >= CURDATE() - INTERVAL 13 DAY GROUP BY DATE(applied_at)"), 'n', 'd');
$days = [];
for ($i = 13; $i >= 0; $i--) { $d = date('Y-m-d', strtotime("-$i day")); $days[] = [date('d/m', strtotime($d)), (int)($perDay[$d] ?? 0)]; }
$platform = q("SELECT (SELECT COUNT(*) FROM users WHERE id > 1) users,
                      (SELECT COUNT(*) FROM v_position_slots WHERE status = 'open' AND remaining_slots > 0) open_pos,
                      (SELECT COUNT(*) FROM application WHERE status = 'pending') pending")[0];

// Hoạt động gần đây trên nền tảng
$feed = q("SELECT * FROM (
    SELECT a.applied_at AS t, 'apply' AS k, u.id AS uid, u.full_name AS who, po.title AS a1, p.title AS a2, p.id AS pid, NULL AS x1, NULL AS x2
      FROM application a JOIN users u ON u.id = a.applicant_id JOIN positions po ON po.id = a.position_id JOIN project p ON p.id = po.project_id
    UNION ALL
    SELECT a.decided_at, a.status, u.id, u.full_name, po.title, p.title, p.id, ap.full_name, NULL
      FROM application a JOIN users u ON u.id = a.processed_by JOIN users ap ON ap.id = a.applicant_id
      JOIN positions po ON po.id = a.position_id JOIN project p ON p.id = po.project_id WHERE a.decided_at IS NOT NULL
    UNION ALL
    SELECT h.changed_at, 'status', u.id, u.full_name, NULL, p.title, p.id, h.old_status, h.new_status
      FROM project_status_history h JOIN users u ON u.id = h.changed_by JOIN project p ON p.id = h.project_id
    UNION ALL
    SELECT t.completed_at, 'done', NULL, NULL, t.title, p.title, p.id, NULL, NULL
      FROM task t JOIN project p ON p.id = t.project_id WHERE t.completed_at IS NOT NULL
    UNION ALL
    SELECT pm.joined_at, 'join', u.id, u.full_name, NULL, p.title, p.id, NULL, NULL
      FROM project_member pm JOIN users u ON u.id = pm.user_id JOIN project p ON p.id = pm.project_id
  ) x WHERE t <= NOW() ORDER BY t DESC LIMIT 9");

$wd = ['Chủ nhật', 'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy'][(int) date('w')];
$nextTask = $myTasks[0] ?? null;

// Các liên kết tóm tắt dùng đúng số liệu của tài khoản đang đăng nhập.
$np = count($myProjects); $nt = count($myTasks);

page_start('Bàn làm việc', 'dashboard'); ?>

<header class="workbench-head">
  <div><h1>Bàn làm việc<span class="heading-dot" aria-hidden="true">.</span></h1>
    <p>Dự án đang chạy. Những việc đang chờ.</p></div>
  <div class="workbench-tools">
    <time datetime="<?= date('Y-m-d') ?>"><?= h($wd) ?><span><?= date('d / m / Y') ?></span></time>
    <button class="btn btn-primary" data-open="dlg-new-project"><?= icon('plus') ?>Tạo dự án</button>
  </div>
</header>

<section class="next-up" aria-labelledby="next-up-heading">
  <div class="next-up-label"><span class="work-pin" aria-hidden="true"></span><h2 id="next-up-heading"><?= $nextTask ? ($nextTask['due_date'] ? 'Việc gần hạn nhất' : 'Việc đang chờ') : 'Một chỗ cho ý tưởng mới' ?></h2></div>
  <div class="next-up-content">
    <?php if ($nextTask): ?>
      <a class="next-up-title" href="project.php?id=<?= (int)$nextTask['pid'] ?>&tab=tasks"><?= h($nextTask['title']) ?></a>
      <p><?= h($nextTask['ptitle']) ?> <span><?= $nextTask['due_date'] ? 'Hạn ' . date('d/m/Y', strtotime($nextTask['due_date'])) : 'Chưa đặt hạn' ?></span></p>
    <?php else: ?>
      <a class="next-up-title" href="positions.php">Tìm một dự án để góp sức</a>
      <p>Bạn chưa có công việc đang chờ. Khám phá những đội nhóm đang tìm người.</p>
    <?php endif; ?>
  </div>
  <a class="next-up-link" href="<?= $nextTask ? 'project.php?id=' . (int)$nextTask['pid'] . '&tab=tasks' : 'positions.php' ?>" aria-label="<?= $nextTask ? 'Xem bảng công việc của dự án' : 'Khám phá vị trí tuyển' ?>"><?= icon('arrow') ?></a>
</section>

<nav class="overview-strip" aria-label="Tóm tắt công việc của bạn">
  <a href="projects.php?view=mine"><span class="overview-icon"><?= icon('folder') ?></span><span><b><?= $np ?></b><small>Dự án tham gia</small></span><?= icon('arrow') ?></a>
  <a href="tasks.php"><span class="overview-icon"><?= icon('tasks') ?></span><span><b><?= $nt ?></b><small>Việc chưa hoàn thành<?= $overdue ? ' · ' . $overdue . ' quá hạn' : '' ?></small></span><?= icon('arrow') ?></a>
  <a href="applications.php<?= $toReview ? '?view=review' : '' ?>"><span class="overview-icon"><?= icon('inbox') ?></span><span><b><?= $toReview ?: $pendingApps ?></b><small><?= $toReview ? 'Đơn cần bạn duyệt' : 'Đơn đang chờ phản hồi' ?></small></span><?= icon('arrow') ?></a>
</nav>

<?php if ($handover): ?>
<div class="callout callout-amber" id="handover">
  <span class="callout-ic"><?= icon('repeat') ?></span>
  <div class="callout-body"><b>Yêu cầu bàn giao quyền owner gửi tới bạn (FR12)</b>
  <?php foreach ($handover as $r): ?>
    <div class="handover-row">
      <span><?= person($r['nguoi_giao'], (int)$r['from_user_id'], h(ago($r['requested_at']))) ?></span>
      <span>muốn giao dự án <b><?= h($r['title']) ?></b><?= $r['note'] ? ' — “' . h($r['note']) . '”' : '' ?></span>
      <span class="row-actions"><?= action_button('respond_handover', ['handover_id' => $r['id'], 'accept' => 1], 'Nhận bàn giao', 'btn-primary', '', '', 'check') ?>
        <?= action_button('respond_handover', ['handover_id' => $r['id'], 'accept' => 0], 'Từ chối', 'btn-ghost', '', 'Từ chối yêu cầu bàn giao này?') ?></span>
    </div>
  <?php endforeach; ?></div>
</div>
<?php endif; ?>

<div class="grid g-dash">
  <div class="stack">
    <section class="card">
      <div class="card-head"><h2><?= icon('folder') ?>Dự án của tôi</h2><a class="link" href="projects.php?view=mine">Xem tất cả</a></div>
      <?php if (!$myProjects): ?>
        <?= empty_state('Bạn chưa tham gia dự án nào', 'Tạo dự án mới hoặc ứng tuyển vào một vị trí phù hợp.', 'folder',
            '<a class="btn btn-outline btn-sm" href="positions.php">Xem vị trí đang tuyển</a>') ?>
      <?php else: ?>
      <div class="proj-list">
        <?php foreach (array_slice($myProjects, 0, 5) as $p): ?>
          <a class="proj-row" href="project.php?id=<?= (int)$p['project_id'] ?>">
            <span class="proj-main"><b><?= h($p['title']) ?></b>
              <span class="meta"><?= badge('project', $p['status']) ?><span><?= h(status_label('role', $p['role'])) ?></span>
                <span><?= icon('users') ?><?= (int)$p['members'] ?></span><span><?= icon('clock') ?><?= h(ago($p['last_activity_at'])) ?></span></span></span>
            <span class="proj-progress"><span class="pp-top"><span><?= (int)$p['done_tasks'] ?>/<?= (int)$p['total_tasks'] ?> việc</span>
              <b><?= $p['progress_percent'] === null ? '—' : (float)$p['progress_percent'] . '%' ?></b></span><?= meter((int)$p['done_tasks'], (int)$p['total_tasks']) ?></span>
          </a>
        <?php endforeach; ?>
      </div>
      <?php endif; ?>
    </section>
    <section class="card">
      <div class="card-head"><h2><?= icon('tasks') ?>Việc của tôi</h2><a class="link" href="tasks.php">Bảng công việc</a></div>
      <?php if (!$myTasks): ?>
        <?= empty_state('Không có việc nào đang chờ bạn', 'Việc được giao trong các dự án sẽ hiện ở đây.', 'check') ?>
      <?php else: ?>
      <ul class="task-mini">
        <?php foreach (array_slice($myTasks, 0, 6) as $t): ?>
          <li><span class="tm-dot st-<?= h($t['status']) ?>"></span>
            <a href="project.php?id=<?= (int)$t['pid'] ?>&tab=tasks"><b><?= h($t['title']) ?></b><small><?= h($t['ptitle']) ?></small></a>
            <?= badge('task', $t['status']) ?><?= due_chip($t['due_date'], $t['status']) ?></li>
        <?php endforeach; ?>
      </ul>
      <?php endif; ?>
    </section>
  </div>

  <section class="card">
    <div class="card-head"><h2><?= icon('target') ?>Gợi ý cho bạn</h2><a class="link" href="positions.php?sort=match">Tất cả</a></div>
    <p class="card-sub">Khám phá cơ hội phù hợp với kỹ năng của bạn.</p>
    <?php if (!$suggest): ?>
      <?= empty_state('Chưa có gợi ý', 'Khai báo kỹ năng trong <a href="profile.php">hồ sơ</a> để nhận gợi ý.', 'target') ?>
    <?php else: ?>
    <ul class="suggest">
      <?php foreach (array_slice($suggest, 0, 5) as $s): $num = is_numeric($s['muc_phu_hop']); $weak = !$num || (float)$s['muc_phu_hop'] <= 0; ?>
        <li><a href="position.php?id=<?= (int)$s['position_id'] ?>"<?= $weak ? ' class="is-weak"' : '' ?>>
          <span class="sg-main"><b><?= h($s['position_title']) ?></b><small><?= h($s['project_title']) ?></small>
            <small class="muted"><?= $num ? (int)$s['so_ky_nang_dat'] . '/' . (int)$s['tong_ky_nang_yeu_cau'] . ' kỹ năng đạt' : 'Chưa có tiêu chí' ?> · còn <?= (int)$s['remaining_slots'] ?> chỗ</small></span>
          <?= score($num ? (float)$s['muc_phu_hop'] : null) ?>
        </a></li>
      <?php endforeach; ?>
    </ul>
    <?php endif; ?>
  </section>
</div>

<div class="platform-head"><h2>Toàn nền tảng</h2>
  <span><?= (int)$platform['users'] ?> người dùng, <?= (int)$platform['open_pos'] ?> vị trí còn chỗ, <?= (int)$platform['pending'] ?> đơn chờ duyệt</span></div>
<div class="platform">
  <section class="card">
    <div class="card-head"><h2>Dự án theo trạng thái</h2></div>
    <?= donut([
        ['Đang hoạt động', (int)($byStatus['active'] ?? 0), 'var(--green)'],
        ['Lên kế hoạch', (int)($byStatus['planning'] ?? 0), 'var(--blue)'],
        ['Tạm dừng', (int)($byStatus['paused'] ?? 0), 'var(--amber)'],
        ['Hoàn thành', (int)($byStatus['completed'] ?? 0), 'var(--ink-dot)'],
        ['Đã hủy', (int)($byStatus['cancelled'] ?? 0), 'var(--red)'],
    ], (string) array_sum($byStatus), 'dự án') ?>
  </section>
  <section class="card">
    <div class="card-head"><h2>Kỹ năng đang được tìm</h2></div>
    <p class="card-sub">Số vị trí còn chỗ cần kỹ năng, kèm số người có mức từ 3 trở lên.</p>
    <?= $demand ? hbars(array_map(fn($r) => [$r['name'], (int)$r['demand'], (int)$r['supply'] . ' người'], $demand)) : empty_state('Chưa có vị trí mở') ?>
  </section>
  <section class="card">
    <div class="card-head"><h2>Đơn ứng tuyển 14 ngày qua</h2></div>
    <p class="card-sub"><?= array_sum(array_column($days, 1)) ?> đơn mới trên toàn nền tảng; cột đậm là hôm nay.</p>
    <?= columns($days) ?>
  </section>
</div>

  <section class="card feed-card">
    <div class="card-head"><h2>Hoạt động gần đây</h2></div>
    <ul class="feed">
      <?php foreach ($feed as $f):
        $pl = '<a href="project.php?id=' . (int)$f['pid'] . '">' . h($f['a2']) . '</a>';
        $who = '<b>' . h($f['who']) . '</b>';
        switch ($f['k']) {
          case 'apply':    $ic = ['send', 'blue'];   $txt = "$who ứng tuyển <b>" . h($f['a1']) . "</b> · $pl"; break;
          case 'accepted': $ic = ['check', 'green']; $txt = "$who nhận <b>" . h($f['x1']) . '</b> vào vị trí <b>' . h($f['a1']) . "</b> · $pl"; break;
          case 'rejected': $ic = ['x', 'red'];       $txt = "$who từ chối đơn của <b>" . h($f['x1']) . '</b> · ' . $pl; break;
          case 'status':   $ic = ['repeat', 'indigo']; $txt = "$who chuyển $pl sang <b>" . h(status_label('project', $f['x2'])) . '</b>'; break;
          case 'done':     $ic = ['tasks', 'green']; $txt = 'Hoàn thành công việc <b>' . h($f['a1']) . "</b> · $pl"; break;
          default:         $ic = ['users', 'violet']; $txt = "$who tham gia $pl";
        } ?>
        <li><span class="notif-ic tone-<?= $ic[1] ?>"><?= icon($ic[0]) ?></span><span><?= $txt ?><small><?= h(ago($f['t'])) ?></small></span></li>
      <?php endforeach; ?>
    </ul>
  </section>

<?php project_create_dialog(); page_end();
