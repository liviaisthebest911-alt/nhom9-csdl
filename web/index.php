<?php
require __DIR__ . '/lib.php';
$me = require_login();
// Trang chủ: dự án của tôi, gợi ý vị trí (FR05), đơn của tôi (FR06), yêu cầu bàn giao gửi tới tôi (FR12)
$myProjects = q("SELECT m.project_id, p.title, p.status, m.role, m.trang_thai, m.cac_vi_tri
                   FROM v_project_members m JOIN project p ON p.id = m.project_id
                  WHERE m.user_id = ? ORDER BY m.left_at IS NOT NULL, p.id", [$me]);
$suggest  = call_sp('sp_suggest_positions', [$me])[0] ?? [];
$myApps   = call_sp('sp_my_applications', [$me])[0] ?? [];
$handover = q("SELECT h.id, p.title, u.full_name AS nguoi_giao, h.note, h.requested_at
                 FROM project_handover h JOIN project p ON p.id = h.project_id JOIN users u ON u.id = h.from_user_id
                WHERE h.to_user_id = ? AND h.status = 'pending'", [$me]);
page_start('Trang chủ'); ?>

<?php if ($handover): ?>
<div class="card border-warning"><div class="card-body">
  <h5>Yêu cầu bàn giao owner gửi tới bạn (FR12)</h5>
  <?= table($handover, ['title' => 'Dự án', 'nguoi_giao' => 'Người giao', 'note' => 'Ghi chú', 'requested_at' => 'Lúc'],
      fn($r) => action_button('respond_handover', ['handover_id' => $r['id'], 'accept' => 1], 'Nhận', 'btn-success') . ' ' .
                action_button('respond_handover', ['handover_id' => $r['id'], 'accept' => 0], 'Từ chối', 'btn-outline-danger'), 'Phản hồi') ?>
</div></div>
<?php endif; ?>

<div class="card"><div class="card-body">
  <div class="d-flex justify-content-between"><h5>Dự án của tôi</h5><a class="btn btn-sm btn-primary" href="projects.php#new">+ Tạo dự án</a></div>
  <?= table($myProjects, ['title' => 'Dự án', 'status' => 'Trạng thái DA', 'role' => 'Vai trò', 'trang_thai' => 'Tư cách', 'cac_vi_tri' => 'Vị trí đảm nhiệm'],
      fn($r) => '<a href="project.php?id=' . (int)$r['project_id'] . '">Mở</a>') ?>
</div></div>

<div class="card"><div class="card-body">
  <h5>Gợi ý vị trí phù hợp với kỹ năng của bạn (FR05)</h5>
  <?= table($suggest, ['project_title' => 'Dự án', 'position_title' => 'Vị trí', 'remaining_slots' => 'Còn chỗ',
                       'so_ky_nang_dat' => 'KN đạt', 'tong_ky_nang_yeu_cau' => 'KN yêu cầu', 'muc_phu_hop' => 'Mức phù hợp (%)'],
      fn($r) => '<a href="position.php?id=' . (int)$r['position_id'] . '">Xem / ứng tuyển</a>') ?>
</div></div>

<div class="card"><div class="card-body">
  <h5>Đơn ứng tuyển của tôi (FR06)</h5>
  <?= table($myApps, ['project_title' => 'Dự án', 'position_title' => 'Vị trí', 'status' => 'Trạng thái',
                      'applied_at' => 'Nộp lúc', 'decided_at' => 'Xử lý lúc', 'nguoi_xu_ly' => 'Người xử lý'],
      fn($r) => $r['status'] === 'pending' ? action_button('withdraw', ['application_id' => $r['application_id']], 'Rút đơn', 'btn-outline-danger') : '') ?>
</div></div>
<?php page_end();
