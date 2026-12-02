<?php
require __DIR__ . '/lib.php';
$me = require_login();
// Trang chi tiết dự án, chia tab theo gói:
//   overview (B, D: FR03, FR10, FR11) · positions (C: FR04) · applications (C: FR07)
//   tasks (D: FR09) · members (E: FR08, FR12)
$id = (int)($_GET['id'] ?? 0);
$sets = call_sp('sp_project_detail', [$id]);
if (empty($sets[0])) { http_response_code(404); page_start('Không tìm thấy', 'projects'); echo '<div class="card">' . empty_state('Không có dự án này', '<a href="projects.php">Quay lại danh sách dự án</a>', 'folder') . '</div>'; page_end(); exit; }
$p = $sets[0][0];
$positions = $sets[1] ?? [];
$owner  = is_owner($id);
$member = is_member($id);
$activeMembers = q("SELECT user_id, full_name FROM v_project_members WHERE project_id=? AND left_at IS NULL ORDER BY full_name", [$id]);
$ownerRow = q("SELECT user_id FROM project_member WHERE project_id=? AND role='owner' AND left_at IS NULL", [$id])[0] ?? ['user_id' => 0];
$domains = q('SELECT d.id, d.name, (pd.project_id IS NOT NULL) AS on_ FROM domain d LEFT JOIN project_domain pd ON pd.domain_id = d.id AND pd.project_id = ? ORDER BY d.id', [$id]);
$pendingApps = (int) q("SELECT COUNT(*) n FROM application a JOIN positions po ON po.id = a.position_id WHERE po.project_id = ? AND a.status = 'pending'", [$id])[0]['n'];

$tab = $_GET['tab'] ?? 'overview';
$TABS = ['overview' => ['Tổng quan', 'dashboard', 0], 'positions' => ['Vị trí tuyển', 'briefcase', count($positions)],
         'applications' => ['Duyệt đơn', 'inbox', $pendingApps], 'tasks' => ['Công việc', 'tasks', (int)$p['total_tasks']],
         'members' => ['Thành viên', 'users', count($activeMembers)]];
if (!$owner) unset($TABS['applications']);
if (!isset($TABS[$tab])) $tab = 'overview';
$url = "project.php?id=$id";

page_start($p['title'], 'projects'); ?>

<section class="hero card">
  <div class="hero-main">
    <div class="crumb"><a href="projects.php">Dự án</a><span>/</span><span><?= h($p['title']) ?></span></div>
    <div class="hero-badges"><?= badge('project', $p['status']) ?>
      <?php if ($owner): ?><?= pill('Bạn là owner', 'violet') ?><?php elseif ($member): ?><?= pill('Bạn là thành viên', 'green') ?><?php endif; ?></div>
    <h1><?= h($p['title']) ?></h1>
    <div class="chips"><?= chips($p['linh_vuc']) ?></div>
    <div class="hero-meta">
      <?= person($p['owner_hien_tai'], (int)$ownerRow['user_id'], 'Owner hiện tại') ?>
      <span><?= icon('user') ?>Tạo bởi <b><?= h($p['nguoi_tao']) ?></b></span>
      <span><?= icon('calendar') ?><?= h(fdate($p['created_at'])) ?></span>
      <span><?= icon('activity') ?>Hoạt động <?= h(ago($p['last_activity_at'])) ?></span>
      <?php if ($p['repository_url']): ?><a href="<?= h($p['repository_url']) ?>" target="_blank" rel="noopener"><?= icon('code') ?>Kho mã <?= icon('external') ?></a><?php endif; ?>
    </div>
  </div>
  <div class="hero-side"><?= score($p['total_tasks'] ? 100 * $p['done_tasks'] / $p['total_tasks'] : null, 'lg', 'tiến độ') ?>
    <small><?= (int)$p['done_tasks'] ?>/<?= (int)$p['total_tasks'] ?> công việc xong</small></div>
</section>

<nav class="tabs">
<?php foreach ($TABS as $k => [$label, $ic, $n]): ?>
  <a class="<?= $k === $tab ? 'on' : '' ?>" href="<?= $url ?>&tab=<?= $k ?>"><?= icon($ic) ?><?= h($label) ?><?= $n ? '<em' . ($k === 'applications' ? ' class="hot"' : '') . ">$n</em>" : '' ?></a>
<?php endforeach; ?>
</nav>

<?php if ($tab === 'overview'):
  // ---------------- Gói B + D + E: thông tin, tiến độ, nhân sự, trạng thái, đình trệ ----------------
  $staff = q('SELECT * FROM v_project_staffing WHERE project_id=?', [$id])[0];
  $stale = array_filter(call_sp('sp_stale_projects', [14])[0] ?? [], fn($r) => (int)$r['project_id'] === $id);
  $hist  = call_sp('sp_project_status_history', [$id])[0] ?? [];
  $tstat = array_column(q('SELECT status, COUNT(*) n FROM task WHERE project_id = ? GROUP BY status', [$id]), 'n', 'status');
  $late  = (int) q("SELECT COUNT(*) n FROM task WHERE project_id = ? AND status <> 'done' AND due_date < CURDATE()", [$id])[0]['n']; ?>
  <?php if ($stale): $s = array_values($stale)[0]; ?>
    <div class="callout callout-amber"><span class="callout-ic"><?= icon('pause') ?></span><div class="callout-body">
      <b>Cảnh báo đình trệ (FR11)</b> Dự án đang <i>active</i> nhưng không có hoạt động trong <b><?= (int)$s['days_inactive'] ?> ngày</b>
      (từ <?= h(fdate($s['last_activity_at'])) ?>, ngưỡng 14 ngày). <?= $owner ? 'Hãy tạo / cập nhật công việc hoặc đổi trạng thái dự án.' : 'Owner nên xem lại dự án.' ?></div></div>
  <?php endif; ?>
  <div class="grid g-3">
    <div class="span-2 stack">
      <section class="card">
        <div class="card-head"><h2><?= icon('log') ?>Giới thiệu</h2><?php if ($owner): ?><button class="btn btn-sm btn-outline" data-open="dlg-edit-project"><?= icon('edit') ?>Sửa</button><?php endif; ?></div>
        <p class="prose"><?= nl2br(h($p['description'])) ?: '<span class="muted">Chưa có mô tả.</span>' ?></p>
      </section>
      <section class="card">
        <div class="card-head"><h2><?= icon('repeat') ?>Lịch sử trạng thái</h2><span class="dbref">project_status_history</span></div>
        <?php if (!$hist): ?><?= empty_state('Chưa đổi trạng thái lần nào', 'Dự án mới tạo ở trạng thái <b>Lên kế hoạch</b>.', 'repeat') ?>
        <?php else: ?>
        <ol class="timeline">
          <?php foreach (array_reverse($hist) as $hrow): ?>
            <li><span class="tl-dot"></span><div><div class="tl-line"><?= badge('project', $hrow['old_status']) ?><?= icon('arrow') ?><?= badge('project', $hrow['new_status']) ?></div>
              <small><b><?= h($hrow['changed_by_name']) ?></b> · <?= h(ago($hrow['changed_at'])) ?><?= $hrow['note'] ? ' · “' . h($hrow['note']) . '”' : '' ?></small></div></li>
          <?php endforeach; ?>
        </ol>
        <?php endif; ?>
      </section>
    </div>
    <div class="stack">
      <section class="card">
        <div class="card-head"><h2><?= icon('chart') ?>Tiến độ (FR10)</h2><b><?= h($p['tien_do']) ?></b></div>
        <?= hbars([['Cần làm', (int)($tstat['todo'] ?? 0)], ['Đang làm', (int)($tstat['in_progress'] ?? 0)], ['Hoàn thành', (int)($tstat['done'] ?? 0)]]) ?>
        <?php if ($late): ?><p class="text-red small"><?= icon('alert') ?> <?= $late ?> công việc quá hạn</p><?php endif; ?>
      </section>
      <section class="card">
        <div class="card-head"><h2><?= icon('users') ?>Nhân sự</h2><span class="dbref">v_project_staffing</span></div>
        <div class="mini-stats"><div><b><?= (int)$staff['so_thanh_vien'] ?></b><span>thành viên</span></div>
          <div><b><?= (int)$staff['so_nguoi_dam_nhiem'] ?></b><span>đang đảm nhiệm</span></div>
          <div><b><?= (int)$staff['con_trong'] ?></b><span>chỗ trống</span></div></div>
        <div class="pcard-progress"><span>Chỗ đã có người</span><b><?= (int)$staff['da_dam_nhiem'] ?>/<?= (int)$staff['tong_cho'] ?></b></div>
        <?= meter((int)$staff['da_dam_nhiem'], (int)$staff['tong_cho'], 'meter-green') ?>
      </section>
      <?php if ($owner): ?>
      <section class="card">
        <div class="card-head"><h2><?= icon('shield') ?>Đổi trạng thái</h2><span class="muted">Owner · FR03</span></div>
        <form method="post" action="action.php" class="form"><?= hidden_common('change_status') ?>
          <input type="hidden" name="project_id" value="<?= $id ?>">
          <div class="status-pick">
            <?php foreach (STATUS['project'] as $k => [$label, $color]): ?>
              <label class="sp sp-<?= $color ?>"><input type="radio" name="new_status" value="<?= $k ?>" <?= $k === $p['status'] ? 'checked' : '' ?>><span><?= h($label) ?></span></label>
            <?php endforeach; ?></div>
          <input name="note" placeholder="Ghi chú (không bắt buộc)" aria-label="Ghi chú">
          <button class="btn btn-dark btn-block">Cập nhật trạng thái</button>
          <small class="hint">Hoàn thành / Đã hủy sẽ tự đóng mọi vị trí đang mở và ghi lịch sử — cùng một giao dịch.</small>
        </form>
      </section>
      <?php elseif (!$member): ?>
      <section class="card card-accent"><div class="card-head"><h2><?= icon('target') ?>Muốn tham gia?</h2></div>
        <p class="muted">Dự án có <?= count(array_filter($positions, fn($x) => $x['status'] === 'open' && $x['remaining_slots'] > 0)) ?> vị trí còn chỗ.</p>
        <a class="btn btn-primary btn-block" href="<?= $url ?>&tab=positions">Xem vị trí tuyển</a></section>
      <?php endif; ?>
    </div>
  </div>

<?php elseif ($tab === 'positions'):
  // ---------------- Gói C: vị trí tuyển (FR04) ----------------
  $reqMap = [];
  foreach (q("SELECT r.position_id, s.name, r.min_level FROM position_skill_requirement r JOIN skill s ON s.id = r.skill_id
               JOIN positions po ON po.id = r.position_id WHERE po.project_id = ? ORDER BY s.name", [$id]) as $r)
      $reqMap[$r['position_id']][] = $r['name'] . ' ≥ ' . $r['min_level']; ?>
  <div class="toolbar"><p class="muted"><?= count($positions) ?> vị trí · chỗ trống tính từ <code>v_position_slots</code></p>
    <?php if ($owner): ?><button class="btn btn-primary" data-open="dlg-new-position"><?= icon('plus') ?>Tạo vị trí</button><?php endif; ?></div>
  <?php if (!$positions): ?>
    <div class="card"><?= empty_state('Dự án chưa có vị trí nào', $owner ? 'Tạo vị trí để bắt đầu tuyển người.' : '', 'briefcase') ?></div>
  <?php else: ?>
  <div class="cards">
    <?php foreach ($positions as $po): $pidp = (int)$po['position_id']; ?>
      <article class="pcard">
        <div class="pcard-top"><?= badge('position', $po['status']) ?><?= $po['tinh_trang'] !== 'Đang mở tuyển' ? pill($po['tinh_trang'], $po['tinh_trang'] === 'Đủ người' ? 'indigo' : 'gray') : '' ?></div>
        <h3><a href="position.php?id=<?= $pidp ?>"><?= h($po['title']) ?></a></h3>
        <div class="chips"><?= isset($reqMap[$pidp]) ? chips(implode(', ', $reqMap[$pidp])) : '<span class="chip chip-dashed">Chưa có tiêu chí</span>' ?></div>
        <div class="pcard-progress"><span><?= (int)$po['filled'] ?>/<?= (int)$po['slots'] ?> người</span><b>còn <?= (int)$po['remaining_slots'] ?> chỗ</b></div>
        <?= meter((int)$po['filled'], (int)$po['slots'], 'meter-green') ?>
        <div class="pcard-foot">
          <a class="btn btn-sm btn-outline" href="position.php?id=<?= $pidp ?>"><?= $owner ? icon('edit') . 'Quản lý' : 'Xem / ứng tuyển' ?></a>
          <?php if ($owner): ?><?= $po['status'] === 'open'
              ? action_button('close_position', ['position_id' => $pidp], 'Đóng tuyển', 'btn-ghost', '', 'Đóng tuyển vị trí này?')
              : action_button('open_position', ['position_id' => $pidp], 'Mở tuyển', 'btn-ghost') ?><?php endif; ?>
        </div>
      </article>
    <?php endforeach; ?>
  </div>
  <?php endif; ?>

<?php elseif ($tab === 'applications'):
  // ---------------- Gói C: duyệt đơn (FR07), chỉ owner ----------------
  $st = $_GET['st'] ?? 'pending';
  if (!isset(STATUS['app'][$st]) && $st !== 'all') $st = 'pending';
  $counts = array_column(q('SELECT a.status, COUNT(*) n FROM application a JOIN positions po ON po.id = a.position_id WHERE po.project_id = ? GROUP BY a.status', [$id]), 'n', 'status'); ?>
  <div class="toolbar"><div class="seg">
    <?php foreach (['pending' => 'Chờ duyệt', 'accepted' => 'Đã nhận', 'rejected' => 'Từ chối', 'withdrawn' => 'Đã rút', 'all' => 'Tất cả'] as $k => $label): ?>
      <a class="<?= $st === $k ? 'on' : '' ?>" href="<?= $url ?>&tab=applications&st=<?= $k ?>"><?= h($label) ?> <em><?= $k === 'all' ? array_sum($counts) : (int)($counts[$k] ?? 0) ?></em></a>
    <?php endforeach; ?></div>
    <p class="muted small">Duyệt đơn khóa dòng vị trí (<code>FOR UPDATE</code>) nên hai owner bấm cùng lúc cũng không vượt chỗ (BR6).</p></div>
  <?php $any = false;
  foreach ($positions as $po):
    try { $apps = call_sp('sp_list_position_applications', [$me, $po['position_id'], $st === 'all' ? null : $st])[0] ?? []; }
    catch (PDOException $e) { $apps = []; echo '<div class="callout callout-red">' . h(sql_error($e)) . '</div>'; }
    if (!$apps) continue; $any = true; ?>
    <section class="card">
      <div class="card-head"><h2><a href="position.php?id=<?= (int)$po['position_id'] ?>"><?= h($po['title']) ?></a></h2>
        <span class="muted">còn <b><?= (int)$po['remaining_slots'] ?></b>/<?= (int)$po['slots'] ?> chỗ · <?= h($po['tinh_trang']) ?></span></div>
      <div class="apps">
      <?php foreach ($apps as $a): $tot = (int)$a['tong_ky_nang_yeu_cau']; $ok = (int)$a['so_ky_nang_dat']; ?>
        <div class="app-row">
          <div class="app-who"><?= person($a['full_name'], (int)$a['applicant_id'], h($a['email'])) ?>
            <small class="muted">Nộp <?= h(ago($a['applied_at'])) ?></small></div>
          <div class="app-body">
            <?php if ($a['message']): ?><p class="quote">“<?= h($a['message']) ?>”</p><?php endif; ?>
            <div class="chips small"><?= $a['ky_nang_tu_khai'] ? chips($a['ky_nang_tu_khai']) : '<span class="muted">Chưa khai kỹ năng</span>' ?></div>
          </div>
          <div class="app-match"><?php if ($tot): ?><span><b><?= $ok ?>/<?= $tot ?></b> kỹ năng đạt</span><?= meter($ok, $tot, $ok === $tot ? 'meter-green' : '') ?>
            <?php else: ?><span class="muted">Chưa có tiêu chí</span><?php endif; ?></div>
          <div class="app-act"><?= badge('app', $a['status']) ?>
            <?php if ($a['status'] === 'pending'): ?>
              <?= action_button('accept', ['application_id' => $a['application_id']], 'Nhận', 'btn-primary', '', '', 'check') ?>
              <?= action_button('reject', ['application_id' => $a['application_id']], 'Từ chối', 'btn-ghost', '', 'Từ chối đơn của ' . $a['full_name'] . '?') ?>
            <?php endif; ?></div>
        </div>
      <?php endforeach; ?></div>
    </section>
  <?php endforeach;
  if (!$any) echo '<div class="card">' . empty_state('Không có đơn nào ở mục này', 'Đơn mới sẽ xuất hiện khi có người ứng tuyển vào vị trí của dự án.', 'inbox') . '</div>'; ?>

<?php elseif ($tab === 'tasks'):
  // ---------------- Gói D: công việc (FR09) — bảng Kanban ----------------
  $tasks = call_sp('sp_project_tasks', [$id])[0] ?? [];
  $desc = array_column(q('SELECT id, description FROM task WHERE project_id = ?', [$id]), 'description', 'id');
  $byTask = [];
  foreach (q("SELECT ta.task_id, ta.user_id, u.full_name FROM task_assignment ta JOIN task t ON t.id = ta.task_id
               JOIN users u ON u.id = ta.user_id WHERE t.project_id = ? AND ta.unassigned_at IS NULL ORDER BY u.full_name", [$id]) as $a)
      $byTask[$a['task_id']][] = $a;
  // Người từng ứng tuyển nhưng chưa là thành viên: vẫn hiện trong ô "Giao" để demo CSDL chặn (BR7)
  $nonMembers = q("SELECT DISTINCT u.id, u.full_name FROM application a JOIN positions po ON po.id = a.position_id JOIN users u ON u.id = a.applicant_id
                    WHERE po.project_id = ? AND u.id NOT IN (SELECT user_id FROM project_member WHERE project_id = ? AND left_at IS NULL)
                    ORDER BY u.full_name", [$id, $id]);
  $cols = ['todo' => [], 'in_progress' => [], 'done' => []];
  foreach ($tasks as $t) $cols[$t['status']][] = $t; ?>
  <div class="toolbar">
    <label class="search-inline"><?= icon('search') ?><input type="search" placeholder="Lọc công việc…" data-filter="#kanban"></label>
    <label class="switch"><input type="checkbox" data-mine-toggle="#kanban"><span></span>Chỉ việc của tôi</label>
    <span class="spacer"></span>
    <?php if ($owner): ?><button class="btn btn-primary" data-open="dlg-new-task"><?= icon('plus') ?>Tạo công việc</button><?php endif; ?>
  </div>
  <p class="hint">Owner và người được giao được đổi trạng thái; người khác bấm sẽ bị CSDL chặn (BR9). Giao việc cho người không phải thành viên bị chặn (BR7). Tạo việc / đổi trạng thái được tính là hoạt động (FR11).</p>
  <div class="kanban" id="kanban">
    <?php foreach ($cols as $status => $list): ?>
      <section class="kcol kcol-<?= $status ?>">
        <header><span class="tm-dot st-<?= $status ?>"></span><b><?= h(status_label('task', $status)) ?></b><em><?= count($list) ?></em></header>
        <div class="kcol-body">
        <?php if (!$list): ?><div class="kempty">Không có việc</div><?php endif; ?>
        <?php foreach ($list as $t): $tid = (int)$t['task_id']; $who = $byTask[$tid] ?? [];
              $mine = in_array($me, array_map('intval', array_column($who, 'user_id'))); ?>
          <article class="tcard<?= $t['ghi_chu'] ? ' is-late' : '' ?>" data-search="<?= h(mb_strtolower($t['title'] . ' ' . ($t['nguoi_dang_lam'] ?? ''))) ?>" data-mine="<?= $mine ? 1 : 0 ?>">
            <b class="tcard-title"><?= h($t['title']) ?></b>
            <?php if (!empty($desc[$tid])): ?><p class="clamp-2 muted small"><?= h($desc[$tid]) ?></p><?php endif; ?>
            <div class="tcard-meta"><?= due_chip($t['due_date'], $t['status']) ?>
              <span class="avatars"><?php foreach ($who as $w) echo avatar($w['full_name'], (int)$w['user_id'], 'xs'); ?><?= $who ? '' : '<small class="muted">Chưa giao</small>' ?></span></div>
            <?php if ($member): ?>
            <div class="tcard-foot">
              <form method="post" action="action.php" class="inline"><?= hidden_common('task_status') ?><input type="hidden" name="task_id" value="<?= $tid ?>">
                <select name="status" class="select-sm" data-autosubmit aria-label="Trạng thái">
                  <?php foreach (STATUS['task'] as $k => [$label]): ?><option value="<?= $k ?>" <?= $k === $t['status'] ? 'selected' : '' ?>><?= h($label) ?></option><?php endforeach; ?>
                </select><noscript><button class="btn btn-sm">Lưu</button></noscript></form>
              <?php if ($owner): ?>
              <details class="tmanage"><summary class="btn btn-sm btn-ghost"><?= icon('users') ?>Giao / sửa</summary>
                <div class="tmanage-body">
                  <?php foreach ($who as $w): ?>
                    <span class="chip chip-x"><?= h($w['full_name']) ?><?= action_button('unassign_task', ['task_id' => $tid, 'user_id' => $w['user_id']], '', 'btn-chip', '', 'Bỏ giao ' . $w['full_name'] . '?', 'x') ?></span>
                  <?php endforeach; ?>
                  <form method="post" action="action.php" class="inline-form"><?= hidden_common('assign_task') ?><input type="hidden" name="task_id" value="<?= $tid ?>">
                    <select name="user_id" aria-label="Người được giao"><?= opts($activeMembers, 'user_id', 'full_name') ?>
                      <?php if ($nonMembers): ?><optgroup label="Ứng viên chưa là thành viên (BR7 sẽ chặn)">
                        <?php foreach ($nonMembers as $o): ?><option value="<?= (int)$o['id'] ?>"><?= h($o['full_name']) ?></option><?php endforeach; ?></optgroup><?php endif; ?>
                    </select><button class="btn btn-sm btn-outline">Giao</button></form>
                  <form method="post" action="action.php" class="form form-tight"><?= hidden_common('update_task') ?><input type="hidden" name="task_id" value="<?= $tid ?>">
                    <input name="title" value="<?= h($t['title']) ?>" aria-label="Tên công việc">
                    <textarea name="description" rows="2" aria-label="Mô tả"><?= h($desc[$tid] ?? '') ?></textarea>
                    <div class="inline-form"><input type="date" name="due_date" value="<?= h($t['due_date']) ?>" aria-label="Hạn"><button class="btn btn-sm btn-outline">Lưu</button></div>
                  </form>
                </div></details>
              <?php endif; ?>
            </div>
            <?php endif; ?>
          </article>
        <?php endforeach; ?>
        </div>
      </section>
    <?php endforeach; ?>
  </div>

<?php elseif ($tab === 'members'):
  // ---------------- Gói E: thành viên, đảm nhiệm, rời dự án, bàn giao (FR08, FR12) ----------------
  $members = q('SELECT * FROM v_project_members WHERE project_id=? ORDER BY left_at IS NOT NULL, role DESC, full_name', [$id]);
  $assign  = q("SELECT pa.user_id, u.full_name, pa.position_id, po.title, pa.started_at
                  FROM position_assignment pa JOIN positions po ON po.id = pa.position_id JOIN users u ON u.id = pa.user_id
                 WHERE po.project_id = ? AND pa.ended_at IS NULL ORDER BY u.full_name", [$id]);
  $handovers = call_sp('sp_project_handovers', [$id])[0] ?? [];
  $others = array_values(array_filter($activeMembers, fn($m) => (int)$m['user_id'] !== $me));
  $active = array_filter($members, fn($m) => !$m['left_at']);
  $past = array_filter($members, fn($m) => $m['left_at']); ?>
  <div class="toolbar"><p class="muted"><?= count($active) ?> thành viên đang hoạt động<?= $past ? ' · ' . count($past) . ' đã rời' : '' ?></p>
    <?php if ($member): ?><?= action_button('leave_project', ['project_id' => $id], 'Rời dự án', 'btn-danger-ghost', '', 'Bạn chắc chắn muốn rời dự án này? Owner phải bàn giao trước (FR08).', 'logout') ?><?php endif; ?></div>
  <div class="members">
    <?php foreach ($active as $m): ?>
      <div class="mcard"><?= avatar($m['full_name'], (int)$m['user_id'], 'lg') ?>
        <div><span><a href="profile.php?id=<?= (int)$m['user_id'] ?>"><b><?= h($m['full_name']) ?></b></a><?= (int)$m['user_id'] === $me ? ' <small class="muted">(bạn)</small>' : '' ?></span>
          <div class="meta"><?= badge('role', $m['role']) ?><span><?= icon('calendar') ?>tham gia <?= h(ago($m['joined_at'])) ?></span></div>
          <div class="chips small"><?= $m['cac_vi_tri'] ? chips($m['cac_vi_tri']) : '<span class="muted">Không đảm nhiệm vị trí</span>' ?></div></div></div>
    <?php endforeach; ?>
  </div>
  <?php if ($past): ?>
    <details class="card past"><summary><?= icon('clock') ?>Thành viên đã rời (<?= count($past) ?>)</summary>
      <ul class="people"><?php foreach ($past as $m): ?><li><?= person($m['full_name'], (int)$m['user_id'], 'rời ' . h(fdate($m['left_at'])) . ' · tham gia ' . h(fdate($m['joined_at']))) ?></li><?php endforeach; ?></ul></details>
  <?php endif; ?>

  <div class="grid g-2">
    <section class="card">
      <div class="card-head"><h2><?= icon('briefcase') ?>Đảm nhiệm vị trí</h2><span class="dbref">position_assignment</span></div>
      <?php if (!$assign): ?><?= empty_state('Chưa ai đảm nhiệm vị trí', '', 'briefcase') ?><?php else: ?>
      <ul class="people">
        <?php foreach ($assign as $r): ?>
          <li><?= person($r['full_name'], (int)$r['user_id'], h($r['title']) . ' · từ ' . h(fdate($r['started_at']))) ?>
            <?= ($owner || (int)$r['user_id'] === $me) ? action_button('end_assignment', ['user_id' => $r['user_id'], 'position_id' => $r['position_id']], 'Kết thúc', 'btn-ghost', '', 'Kết thúc đảm nhiệm vị trí “' . $r['title'] . '” của ' . $r['full_name'] . '?') : '' ?></li>
        <?php endforeach; ?>
      </ul><?php endif; ?>
      <p class="hint">Muốn rời dự án phải kết thúc đảm nhiệm và công việc trước — <code>sp_leave_project</code> tự làm theo đúng thứ tự.</p>
    </section>

    <section class="card">
      <div class="card-head"><h2><?= icon('repeat') ?>Bàn giao owner (FR12)</h2><span class="muted">Luôn đúng một owner (BR2)</span></div>
      <?php if ($owner && $others): ?>
        <form method="post" action="action.php" class="form"><?= hidden_common('request_handover') ?>
          <input type="hidden" name="project_id" value="<?= $id ?>">
          <label>Giao quyền owner cho<select name="to_user_id"><?= opts($others, 'user_id', 'full_name') ?></select></label>
          <input name="note" placeholder="Hướng dẫn bàn giao (không ghi mật khẩu)" aria-label="Ghi chú">
          <button class="btn btn-dark btn-block"><?= icon('send') ?>Gửi yêu cầu bàn giao</button>
          <small class="hint">Người nhận chấp nhận ở trang Tổng quan. Mỗi dự án chỉ có một yêu cầu đang chờ.</small>
        </form>
      <?php endif; ?>
      <?php if ($handovers): ?>
      <ol class="timeline">
        <?php foreach (array_reverse($handovers) as $r): ?>
          <li><span class="tl-dot"></span><div><div class="tl-line"><b><?= h($r['nguoi_giao']) ?></b><?= icon('arrow') ?><b><?= h($r['nguoi_nhan']) ?></b><?= badge('handover', $r['status']) ?>
            <?= ($owner && $r['status'] === 'pending') ? action_button('cancel_handover', ['handover_id' => $r['handover_id']], 'Hủy', 'btn-ghost', '', 'Hủy yêu cầu bàn giao?') : '' ?></div>
            <small><?= h(ago($r['requested_at'])) ?><?= $r['note'] ? ' · “' . h($r['note']) . '”' : '' ?></small></div></li>
        <?php endforeach; ?>
      </ol>
      <?php elseif (!$owner): ?><?= empty_state('Chưa có yêu cầu bàn giao', '', 'repeat') ?><?php endif; ?>
    </section>
  </div>
<?php endif; ?>

<?php if ($owner):
  dialog_start('dlg-edit-project', 'Sửa thông tin dự án', 'FR03 · sp_update_project, sp_set_project_domains'); ?>
  <form method="post" action="action.php" class="form"><?= hidden_common('update_project') ?>
    <input type="hidden" name="project_id" value="<?= $id ?>">
    <label>Tên dự án<input name="title" value="<?= h($p['title']) ?>" required maxlength="200"></label>
    <label>Mô tả<textarea name="description" rows="5"><?= h($p['description']) ?></textarea></label>
    <label>Kho mã<input name="repository_url" value="<?= h($p['repository_url']) ?>" placeholder="https://github.com/..."></label>
    <div class="form-actions"><button class="btn btn-primary">Lưu thông tin</button></div>
  </form>
  <hr>
  <form method="post" action="action.php" class="form"><?= hidden_common('set_domains') ?>
    <input type="hidden" name="project_id" value="<?= $id ?>">
    <fieldset><legend>Lĩnh vực</legend><div class="check-grid">
      <?php foreach ($domains as $d): ?><label class="check"><input type="checkbox" name="domain_ids[]" value="<?= (int)$d['id'] ?>" <?= $d['on_'] ? 'checked' : '' ?>><span><?= h($d['name']) ?></span></label><?php endforeach; ?>
    </div><small class="hint">Bỏ chọn hết để thấy CSDL chặn (BR4).</small></fieldset>
    <div class="form-actions"><button type="button" class="btn btn-ghost" data-close>Đóng</button><button class="btn btn-primary">Lưu lĩnh vực</button></div>
  </form>
  <?php dialog_end();

  dialog_start('dlg-new-position', 'Tạo vị trí tuyển', 'FR04 · Sau khi tạo, thêm kỹ năng yêu cầu ở trang vị trí.'); ?>
  <form method="post" action="action.php" class="form"><?= hidden_common('create_position') ?>
    <input type="hidden" name="project_id" value="<?= $id ?>">
    <label>Tên vị trí<input name="title" required maxlength="150" placeholder="VD: Lập trình viên Backend"></label>
    <label>Mô tả<textarea name="description" rows="3" placeholder="Công việc cụ thể, yêu cầu thời gian…"></textarea></label>
    <label>Số người cần<input name="slots" type="number" value="1" class="w-num"></label>
    <small class="hint">Số người phải là số nguyên dương (BR5) — thử 0 để thấy CSDL chặn.</small>
    <div class="form-actions"><button type="button" class="btn btn-ghost" data-close>Hủy</button><button class="btn btn-primary"><?= icon('plus') ?>Tạo vị trí</button></div>
  </form>
  <?php dialog_end();

  dialog_start('dlg-new-task', 'Tạo công việc', 'FR09 · Tạo việc cũng cập nhật mốc hoạt động của dự án (FR11).'); ?>
  <form method="post" action="action.php" class="form"><?= hidden_common('create_task', "project.php?id=$id&tab=tasks") ?>
    <input type="hidden" name="project_id" value="<?= $id ?>">
    <label>Tên công việc<input name="title" required maxlength="200"></label>
    <label>Mô tả<textarea name="description" rows="3"></textarea></label>
    <label>Hạn hoàn thành<input name="due_date" type="date"></label>
    <div class="form-actions"><button type="button" class="btn btn-ghost" data-close>Hủy</button><button class="btn btn-primary"><?= icon('plus') ?>Tạo công việc</button></div>
  </form>
  <?php dialog_end();
endif;
page_end();
