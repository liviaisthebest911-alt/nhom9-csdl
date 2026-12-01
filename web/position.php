<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR05 + FR06: xem vị trí, so kỹ năng của tôi với yêu cầu, nộp đơn
$id  = (int)($_GET['id'] ?? 0);
$pos = q("SELECT po.id, po.title, po.description, po.project_id, p.title AS project_title, p.status AS project_status,
                 v.status, v.slots, v.filled, v.remaining_slots, v.tinh_trang
            FROM positions po JOIN project p ON p.id = po.project_id JOIN v_position_slots v ON v.position_id = po.id
           WHERE po.id = ?", [$id]);
if (!$pos) { http_response_code(404); exit('Không có vị trí này'); }
$pos = $pos[0];
$gap = call_sp('sp_position_skill_gap', [$me, $id])[0] ?? [];
page_start($pos['title']); ?>
<p><a href="project.php?id=<?= (int)$pos['project_id'] ?>&tab=positions">← <?= h($pos['project_title']) ?></a></p>
<div class="card"><div class="card-body">
  <h4><?= h($pos['title']) ?> <span class="badge bg-secondary"><?= h($pos['tinh_trang']) ?></span></h4>
  <p><?= nl2br(h($pos['description'])) ?></p>
  <p>Cần <b><?= (int)$pos['slots'] ?></b> người · đang đảm nhiệm <b><?= (int)$pos['filled'] ?></b> · còn trống <b><?= (int)$pos['remaining_slots'] ?></b>
     · trạng thái dự án <b><?= h($pos['project_status']) ?></b></p>
</div></div>
<div class="card"><div class="card-body">
  <h5>Kỹ năng yêu cầu so với kỹ năng của bạn (FR05)</h5>
  <?= $gap ? table($gap, ['skill_name' => 'Kỹ năng', 'min_level' => 'Mức tối thiểu', 'level_hien_co' => 'Mức của bạn', 'ket_qua' => 'Kết quả'])
           : '<p class="text-muted">Chưa có tiêu chí đánh giá.</p>' ?>
</div></div>
<div class="card"><div class="card-body">
  <h5>Ứng tuyển (FR06)</h5>
  <form method="post" action="action.php"><?= hidden_common('apply') ?>
    <input type="hidden" name="position_id" value="<?= $id ?>">
    <textarea class="form-control mb-2" name="message" rows="3" placeholder="Lời giới thiệu"></textarea>
    <button class="btn btn-primary">Nộp đơn</button>
    <small class="text-muted ms-2">CSDL tự chặn nếu vị trí đóng, hết chỗ, bạn đã có đơn chờ hoặc đang đảm nhiệm.</small>
  </form>
</div></div>
<?php page_end();
