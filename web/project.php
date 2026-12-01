<?php
require __DIR__ . '/lib.php';
$me = require_login();
// Trang chi tiết dự án, chia tab theo gói:
//   overview (B, D: FR03, FR10, FR11) · positions (C: FR04) · applications (C: FR07)
//   tasks (D: FR09) · members (E: FR08, FR12)
$id = (int)($_GET['id'] ?? 0);
$sets = call_sp('sp_project_detail', [$id]);
if (empty($sets[0])) { http_response_code(404); exit('Không có dự án này'); }
$p = $sets[0][0];
$positions = $sets[1] ?? [];
$owner  = is_owner($id);
$member = is_member($id);
$tab = $_GET['tab'] ?? 'overview';
$TABS = ['overview' => 'Tổng quan', 'positions' => 'Vị trí tuyển', 'applications' => 'Duyệt đơn',
         'tasks' => 'Công việc', 'members' => 'Thành viên & bàn giao'];
if (!$owner) unset($TABS['applications']);
if (!isset($TABS[$tab])) $tab = 'overview';
$activeMembers = q("SELECT user_id, full_name FROM v_project_members WHERE project_id=? AND left_at IS NULL ORDER BY full_name", [$id]);
$skills = q('SELECT id, name FROM skill ORDER BY name');

function opts(array $rows, string $v, string $l): string {
    $o = ''; foreach ($rows as $r) $o .= '<option value="' . h($r[$v]) . '">' . h($r[$l]) . '</option>'; return $o;
}

page_start($p['title']); ?>
<h3><?= h($p['title']) ?> <span class="badge bg-info text-dark"><?= h($p['status']) ?></span>
  <?php if ($owner): ?><span class="badge bg-warning text-dark">Bạn là owner</span><?php elseif ($member): ?><span class="badge bg-success">Bạn là thành viên</span><?php endif; ?></h3>
<ul class="nav nav-tabs mb-3">
<?php foreach ($TABS as $k => $label): ?>
  <li class="nav-item"><a class="nav-link <?= $k === $tab ? 'active' : '' ?>" href="project.php?id=<?= $id ?>&tab=<?= $k ?>"><?= h($label) ?></a></li>
<?php endforeach; ?>
</ul>

<?php if ($tab === 'overview'):
  // ---------------- Gói B + D: thông tin, tiến độ, nhân sự, trạng thái, đình trệ ----------------
  $staff = q('SELECT * FROM v_project_staffing WHERE project_id=?', [$id])[0];
  $stale = array_filter(call_sp('sp_stale_projects', [14])[0] ?? [], fn($r) => (int)$r['project_id'] === $id);
  $hist  = call_sp('sp_project_status_history', [$id])[0] ?? []; ?>
  <?php if ($stale): $s = array_values($stale)[0]; ?>
    <div class="alert alert-warning"><b>Cảnh báo đình trệ (FR11):</b> dự án không có hoạt động trong <?= (int)$s['days_inactive'] ?> ngày
      (từ <?= h($s['last_activity_at']) ?>, ngưỡng 14 ngày). Owner nên xem lại và cập nhật trạng thái nếu cần.</div>
  <?php endif; ?>
  <div class="row">
  <div class="col-md-7"><div class="card"><div class="card-body">
    <p><?= nl2br(h($p['description'])) ?></p>
    <table class="table table-sm">
      <tr><th>Lĩnh vực</th><td><?= h($p['linh_vuc']) ?></td></tr>
      <tr><th>Người tạo</th><td><?= h($p['nguoi_tao']) ?></td></tr>
      <tr><th>Owner hiện tại</th><td><?= h($p['owner_hien_tai']) ?></td></tr>
      <tr><th>Kho mã</th><td><?= h($p['repository_url']) ?></td></tr>
      <tr><th>Hoạt động gần nhất</th><td><?= h($p['last_activity_at']) ?></td></tr>
    </table>
  </div></div></div>
  <div class="col-md-5"><div class="card"><div class="card-body">
    <h5>Tiến độ và nhân sự (FR10)</h5>
    <p class="fs-4 mb-1"><?= h($p['tien_do']) ?></p>
    <p class="text-muted"><?= (int)$p['done_tasks'] ?>/<?= (int)$p['total_tasks'] ?> công việc hoàn thành</p>
    <p>Thành viên: <b><?= (int)$staff['so_thanh_vien'] ?></b> · đang đảm nhiệm vị trí: <b><?= (int)$staff['so_nguoi_dam_nhiem'] ?></b><br>
       Chỗ: <?= (int)$staff['da_dam_nhiem'] ?>/<?= (int)$staff['tong_cho'] ?> đã có người, còn trống <b><?= (int)$staff['con_trong'] ?></b></p>
  </div></div>
  <?php if ($owner): ?>
  <div class="card"><div class="card-body">
    <h5>Đổi trạng thái dự án (FR03)</h5>
    <form method="post" action="action.php"><?= hidden_common('change_status') ?>
      <input type="hidden" name="project_id" value="<?= $id ?>">
      <select class="form-select mb-2" name="new_status">
        <?php foreach (['planning', 'active', 'paused', 'completed', 'cancelled'] as $st): ?>
          <option <?= $st === $p['status'] ? 'selected' : '' ?>><?= $st ?></option><?php endforeach; ?>
      </select>
      <input class="form-control mb-2" name="note" placeholder="Ghi chú">
      <button class="btn btn-warning">Đổi trạng thái</button>
      <div><small class="text-muted">completed/cancelled sẽ tự đóng mọi vị trí đang mở, cùng một giao dịch.</small></div>
    </form>
  </div></div>
  <?php endif; ?>
  </div></div>
  <div class="card"><div class="card-body"><h5>Lịch sử trạng thái</h5>
    <?= table($hist, ['changed_at' => 'Lúc', 'old_status' => 'Từ', 'new_status' => 'Sang', 'changed_by_name' => 'Người đổi', 'note' => 'Ghi chú']) ?>
  </div></div>

<?php elseif ($tab === 'positions'):
  // ---------------- Gói C: vị trí tuyển (FR04) ----------------
  $reqs = q("SELECT r.position_id, GROUP_CONCAT(CONCAT(s.name, ' ≥ ', r.min_level) ORDER BY s.name SEPARATOR ', ') AS yc
               FROM position_skill_requirement r JOIN skill s ON s.id = r.skill_id JOIN positions po ON po.id = r.position_id
              WHERE po.project_id = ? GROUP BY r.position_id", [$id]);
  $reqMap = array_column($reqs, 'yc', 'position_id');
  foreach ($positions as &$po) $po['yc'] = $reqMap[$po['position_id']] ?? 'Chưa có tiêu chí'; unset($po); ?>
  <div class="card"><div class="card-body">
  <?= table($positions, ['title' => 'Vị trí', 'status' => 'Tuyển', 'slots' => 'Cần', 'filled' => 'Đang có', 'remaining_slots' => 'Còn trống',
                         'tinh_trang' => 'Tình trạng', 'yc' => 'Kỹ năng yêu cầu'],
      function ($r) use ($owner) {
          $b = '<a class="btn btn-sm btn-link" href="position.php?id=' . (int)$r['position_id'] . '">Xem / ứng tuyển</a>';
          if ($owner) {
              $b .= $r['status'] === 'open'
                  ? action_button('close_position', ['position_id' => $r['position_id']], 'Đóng', 'btn-outline-secondary')
                  : action_button('open_position', ['position_id' => $r['position_id']], 'Mở', 'btn-outline-success');
              $b .= ' <form method="post" action="action.php" class="d-inline">' . hidden_common('update_slots')
                  . '<input type="hidden" name="position_id" value="' . (int)$r['position_id'] . '">'
                  . '<input name="slots" type="number" value="' . (int)$r['slots'] . '" style="width:4.5em" class="form-control-sm border"> '
                  . '<button class="btn btn-sm btn-outline-primary">Đổi số cần</button></form>';
          }
          return $b;
      }, 'Thao tác') ?>
  </div></div>
  <?php if ($owner): ?>
  <div class="row">
  <div class="col-md-6"><div class="card"><div class="card-body">
    <h5>Tạo vị trí</h5>
    <form method="post" action="action.php"><?= hidden_common('create_position') ?>
      <input type="hidden" name="project_id" value="<?= $id ?>">
      <input class="form-control mb-2" name="title" placeholder="Tên vị trí" required>
      <textarea class="form-control mb-2" name="description" rows="2" placeholder="Mô tả"></textarea>
      <input class="form-control mb-2" name="slots" type="number" value="1" placeholder="Số người cần">
      <button class="btn btn-primary">Tạo</button>
    </form>
  </div></div></div>
  <div class="col-md-6"><div class="card"><div class="card-body">
    <h5>Thêm / đổi kỹ năng yêu cầu</h5>
    <form method="post" action="action.php"><?= hidden_common('set_requirement') ?>
      <select class="form-select mb-2" name="position_id"><?= opts($positions, 'position_id', 'title') ?></select>
      <select class="form-select mb-2" name="skill_id"><?= opts($skills, 'id', 'name') ?></select>
      <input class="form-control mb-2" name="min_level" type="number" value="3" placeholder="Mức tối thiểu 1–5">
      <button class="btn btn-primary">Lưu</button>
    </form>
  </div></div></div>
  </div>
  <?php endif; ?>

<?php elseif ($tab === 'applications'):
  // ---------------- Gói C: duyệt đơn (FR07), chỉ owner ----------------
  foreach ($positions as $po):
    try { $apps = call_sp('sp_list_position_applications', [$me, $po['position_id'], null])[0] ?? []; }
    catch (PDOException $e) { $apps = []; echo '<div class="alert alert-danger">' . h(sql_error($e)) . '</div>'; } ?>
    <div class="card"><div class="card-body">
      <h5><?= h($po['title']) ?> <small class="text-muted">còn trống <?= (int)$po['remaining_slots'] ?>/<?= (int)$po['slots'] ?></small></h5>
      <?= table($apps, ['full_name' => 'Ứng viên', 'status' => 'Trạng thái', 'applied_at' => 'Nộp lúc', 'message' => 'Lời giới thiệu',
                        'so_ky_nang_dat' => 'KN đạt', 'tong_ky_nang_yeu_cau' => 'KN yêu cầu', 'ky_nang_tu_khai' => 'Kỹ năng tự khai'],
          fn($r) => $r['status'] === 'pending'
              ? action_button('accept', ['application_id' => $r['application_id']], 'Chấp nhận', 'btn-success') . ' '
              . action_button('reject', ['application_id' => $r['application_id']], 'Từ chối', 'btn-outline-danger')
              : '', 'Xét duyệt') ?>
    </div></div>
  <?php endforeach; if (!$positions) echo '<p class="text-muted">Dự án chưa có vị trí.</p>'; ?>

<?php elseif ($tab === 'tasks'):
  // ---------------- Gói D: công việc (FR09) ----------------
  $tasks = call_sp('sp_project_tasks', [$id])[0] ?? [];
  $assignees = q("SELECT ta.task_id, ta.user_id, u.full_name FROM task_assignment ta JOIN task t ON t.id = ta.task_id
                    JOIN users u ON u.id = ta.user_id WHERE t.project_id = ? AND ta.unassigned_at IS NULL", [$id]);
  $byTask = []; foreach ($assignees as $a) $byTask[$a['task_id']][] = $a; ?>
  <div class="card"><div class="card-body">
  <?= table($tasks, ['title' => 'Công việc', 'status' => 'Trạng thái', 'due_date' => 'Hạn', 'nguoi_dang_lam' => 'Người đang làm', 'ghi_chu' => ''],
      function ($r) use ($owner, $member, $activeMembers, $byTask) {
          $b = '';
          if ($member) {
              $b .= '<form method="post" action="action.php" class="d-inline">' . hidden_common('task_status')
                  . '<input type="hidden" name="task_id" value="' . (int)$r['task_id'] . '"><select name="status" class="form-select-sm">';
              foreach (['todo', 'in_progress', 'done'] as $s) $b .= '<option ' . ($s === $r['status'] ? 'selected' : '') . ">$s</option>";
              $b .= '</select> <button class="btn btn-sm btn-outline-primary">Đổi</button></form> ';
          }
          if ($owner) {
              $b .= '<form method="post" action="action.php" class="d-inline">' . hidden_common('assign_task')
                  . '<input type="hidden" name="task_id" value="' . (int)$r['task_id'] . '"><select name="user_id" class="form-select-sm">'
                  . opts($activeMembers, 'user_id', 'full_name') . '</select> <button class="btn btn-sm btn-outline-success">Giao</button></form> ';
              foreach ($byTask[$r['task_id']] ?? [] as $a)
                  $b .= action_button('unassign_task', ['task_id' => $r['task_id'], 'user_id' => $a['user_id']], 'Bỏ ' . $a['full_name'], 'btn-outline-secondary') . ' ';
          }
          return $b;
      }, 'Thao tác') ?>
  <small class="text-muted">Owner và người đang được giao được đổi trạng thái. Tạo việc hoặc đổi trạng thái được tính là hoạt động (FR11).</small>
  </div></div>
  <?php if ($owner): ?>
  <div class="card"><div class="card-body col-md-6">
    <h5>Tạo công việc</h5>
    <form method="post" action="action.php"><?= hidden_common('create_task') ?>
      <input type="hidden" name="project_id" value="<?= $id ?>">
      <input class="form-control mb-2" name="title" placeholder="Tên công việc" required>
      <textarea class="form-control mb-2" name="description" rows="2" placeholder="Mô tả"></textarea>
      <input class="form-control mb-2" name="due_date" type="date">
      <button class="btn btn-primary">Tạo</button>
    </form>
  </div></div>
  <?php endif; ?>

<?php elseif ($tab === 'members'):
  // ---------------- Gói E: thành viên, đảm nhiệm, rời dự án, bàn giao (FR08, FR12) ----------------
  $members = q('SELECT * FROM v_project_members WHERE project_id=? ORDER BY left_at IS NOT NULL, role DESC, full_name', [$id]);
  $assign  = q("SELECT pa.user_id, u.full_name, pa.position_id, po.title, pa.started_at
                  FROM position_assignment pa JOIN positions po ON po.id = pa.position_id JOIN users u ON u.id = pa.user_id
                 WHERE po.project_id = ? AND pa.ended_at IS NULL ORDER BY u.full_name", [$id]);
  $handovers = call_sp('sp_project_handovers', [$id])[0] ?? [];
  $others = array_values(array_filter($activeMembers, fn($m) => (int)$m['user_id'] !== $me)); ?>
  <div class="card"><div class="card-body"><h5>Thành viên</h5>
    <?= table($members, ['full_name' => 'Họ tên', 'role' => 'Vai trò', 'trang_thai' => 'Tư cách', 'joined_at' => 'Tham gia', 'left_at' => 'Rời', 'cac_vi_tri' => 'Vị trí đảm nhiệm']) ?>
    <?php if ($member): ?>
      <?= action_button('leave_project', ['project_id' => $id], 'Tôi rời dự án', 'btn-outline-danger') ?>
      <small class="text-muted ms-2">Owner phải bàn giao trước khi rời (FR08).</small>
    <?php endif; ?>
  </div></div>
  <div class="card"><div class="card-body"><h5>Đảm nhiệm vị trí đang hiệu lực</h5>
    <?= table($assign, ['full_name' => 'Thành viên', 'title' => 'Vị trí', 'started_at' => 'Từ'],
        fn($r) => ($owner || (int)$r['user_id'] === $me)
            ? action_button('end_assignment', ['user_id' => $r['user_id'], 'position_id' => $r['position_id']], 'Kết thúc đảm nhiệm', 'btn-outline-secondary') : '') ?>
  </div></div>
  <div class="card"><div class="card-body"><h5>Bàn giao owner (FR12)</h5>
    <?= table($handovers, ['requested_at' => 'Lúc', 'nguoi_giao' => 'Người giao', 'nguoi_nhan' => 'Người nhận', 'status' => 'Trạng thái', 'decided_at' => 'Quyết định', 'note' => 'Ghi chú'],
        fn($r) => ($owner && $r['status'] === 'pending') ? action_button('cancel_handover', ['handover_id' => $r['handover_id']], 'Hủy', 'btn-outline-danger') : '') ?>
    <?php if ($owner && $others): ?>
    <form method="post" action="action.php" class="row g-2"><?= hidden_common('request_handover') ?>
      <input type="hidden" name="project_id" value="<?= $id ?>">
      <div class="col-md-4"><select class="form-select" name="to_user_id"><?= opts($others, 'user_id', 'full_name') ?></select></div>
      <div class="col-md-5"><input class="form-control" name="note" placeholder="Ghi chú"></div>
      <div class="col-md-3"><button class="btn btn-warning w-100">Gửi yêu cầu bàn giao</button></div>
    </form>
    <small class="text-muted">Người nhận vào Trang chủ để chấp nhận hoặc từ chối.</small>
    <?php endif; ?>
  </div></div>
<?php endif;
page_end();
