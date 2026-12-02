<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR05 + FR06: xem vị trí, so kỹ năng của tôi với yêu cầu, nộp / rút đơn.
// FR04 (owner): sửa vị trí, đổi số người cần, mở/đóng tuyển, thêm/bỏ kỹ năng yêu cầu.
$id  = (int)($_GET['id'] ?? 0);
$pos = q("SELECT po.id, po.title, po.description, po.project_id, po.created_at, po.closed_at, p.title AS project_title, p.status AS project_status,
                 v.status, v.slots, v.filled, v.remaining_slots, v.tinh_trang
            FROM positions po JOIN project p ON p.id = po.project_id JOIN v_position_slots v ON v.position_id = po.id
           WHERE po.id = ?", [$id]);
if (!$pos) { http_response_code(404); page_start('Không tìm thấy'); echo '<div class="card">' . empty_state('Không có vị trí này', '<a href="positions.php">Quay lại danh sách vị trí</a>', 'briefcase') . '</div>'; page_end(); exit; }
$pos = $pos[0];
$pid = (int)$pos['project_id'];
$owner = is_owner($pid);
$gap = call_sp('sp_position_skill_gap', [$me, $id])[0] ?? [];
$met = count(array_filter($gap, fn($g) => $g['ket_qua'] === 'Đạt'));
$myApp = q('SELECT id, status, applied_at, decided_at FROM application WHERE applicant_id = ? AND position_id = ? ORDER BY applied_at DESC, id DESC LIMIT 1', [$me, $id])[0] ?? null;
$assigned = (bool) q('SELECT 1 FROM position_assignment WHERE user_id = ? AND position_id = ? AND ended_at IS NULL', [$me, $id]);
$team = q('SELECT u.id, u.full_name, pa.started_at FROM position_assignment pa JOIN users u ON u.id = pa.user_id
            JOIN project_member pm ON pm.project_id = ? AND pm.user_id = pa.user_id AND pm.left_at IS NULL
           WHERE pa.position_id = ? AND pa.ended_at IS NULL ORDER BY pa.started_at', [$pid, $id]);
$appStats = array_column(q('SELECT status, COUNT(*) n FROM application WHERE position_id = ? GROUP BY status', [$id]), 'n', 'status');
$skills = q('SELECT id, name FROM skill ORDER BY name');
$acceptsApps = $pos['status'] === 'open' && in_array($pos['project_status'], ['planning', 'active']) && $pos['remaining_slots'] > 0;

page_start($pos['title'], 'positions');
page_head($pos['title'], badge('position', $pos['status']) . ($pos['tinh_trang'] !== 'Đang mở tuyển' ? ' ' . pill($pos['tinh_trang'], $pos['tinh_trang'] === 'Đủ người' ? 'indigo' : 'gray') : '')
    . ' <span class="muted">Đăng ' . h(ago($pos['created_at'])) . '</span>',
    $owner ? '<button class="btn btn-outline" data-open="dlg-edit-position">' . icon('edit') . 'Sửa vị trí</button>'
           . '<a class="btn btn-outline" href="project.php?id=' . $pid . '&tab=applications">' . icon('inbox') . 'Duyệt đơn' . (($appStats['pending'] ?? 0) ? ' <em class="count">' . (int)$appStats['pending'] . '</em>' : '') . '</a>' : '',
    '<a href="projects.php">Dự án</a><span>/</span><a href="project.php?id=' . $pid . '">' . h($pos['project_title']) . '</a><span>/</span><a href="project.php?id=' . $pid . '&tab=positions">Vị trí</a>'); ?>

<div class="grid g-3">
  <div class="span-2 stack">
    <section class="card">
      <div class="card-head"><h2><?= icon('log') ?>Mô tả công việc</h2></div>
      <p class="prose"><?= nl2br(h($pos['description'])) ?></p>
      <div class="facts">
        <div><span>Dự án</span><b><a href="project.php?id=<?= $pid ?>"><?= h($pos['project_title']) ?></a></b></div>
        <div><span>Trạng thái dự án</span><b><?= badge('project', $pos['project_status']) ?></b></div>
        <div><span>Số người cần</span><b><?= (int)$pos['slots'] ?></b></div>
        <div><span>Còn trống</span><b><?= (int)$pos['remaining_slots'] ?></b></div>
      </div>
    </section>

    <section class="card">
      <div class="card-head"><h2><?= icon('target') ?>Kỹ năng yêu cầu so với bạn</h2><span class="dbref">sp_position_skill_gap</span></div>
      <?php if (!$gap): ?>
        <?= empty_state('Vị trí chưa có tiêu chí kỹ năng', $owner ? 'Thêm kỹ năng yêu cầu ở bên dưới.' : 'Mọi ứng viên đều có thể ứng tuyển.', 'target') ?>
      <?php else: ?>
      <div class="gap-summary"><?= score(100 * $met / count($gap), '', 'phù hợp') ?>
        <div><b>Bạn đạt <?= $met ?>/<?= count($gap) ?> kỹ năng</b>
          <p class="muted"><?= $met === count($gap) ? 'Hồ sơ của bạn đáp ứng đủ yêu cầu.' : 'Bạn vẫn có thể ứng tuyển; owner sẽ thấy mức phù hợp khi xét đơn.' ?> Cập nhật kỹ năng trong <a href="profile.php">hồ sơ</a>.</p></div></div>
      <div class="gap-table">
        <div class="gap-row gap-headrow"><span>Kỹ năng</span><span>Yêu cầu</span><span>Của bạn</span><span></span></div>
        <?php foreach ($gap as $g): $ok = $g['ket_qua'] === 'Đạt'; ?>
          <div class="gap-row">
            <span class="gap-name"><b><?= h($g['skill_name']) ?></b></span>
            <span><?= level_dots((int)$g['min_level']) ?><small>≥ <?= (int)$g['min_level'] ?></small></span>
            <span><?= level_dots((int)$g['level_hien_co'], (int)$g['min_level']) ?><small><?= $g['level_hien_co'] ? (int)$g['level_hien_co'] : 'chưa có' ?></small></span>
            <span class="gap-end"><?= pill($ok ? 'Đạt' : 'Chưa đạt', $ok ? 'green' : 'red') ?>
              <?= $owner ? action_button('remove_requirement', ['position_id' => $id, 'skill_id' => $g['skill_id']], '', 'btn-icon', '', 'Bỏ kỹ năng “' . $g['skill_name'] . '” khỏi yêu cầu?', 'trash') : '' ?></span>
          </div>
        <?php endforeach; ?>
      </div>
      <?php endif; ?>
      <?php if ($owner): ?>
        <form method="post" action="action.php" class="inline-form"><?= hidden_common('set_requirement') ?>
          <input type="hidden" name="position_id" value="<?= $id ?>">
          <select name="skill_id" aria-label="Kỹ năng"><?= opts($skills, 'id', 'name') ?></select>
          <input name="min_level" type="number" value="3" class="w-num" aria-label="Mức tối thiểu" title="Mức tối thiểu 1–5 (thử 0 hoặc 6 để thấy BR8)">
          <button class="btn btn-outline"><?= icon('plus') ?>Thêm / đổi mức</button>
        </form>
        <p class="hint">Owner: thêm kỹ năng mới hoặc đổi mức tối thiểu của kỹ năng đã có. Mức ngoài 1–5 bị CSDL chặn (BR8).</p>
      <?php endif; ?>
    </section>
  </div>

  <div class="stack">
    <section class="card card-accent">
      <div class="card-head"><h2><?= icon('send') ?>Ứng tuyển</h2><span class="muted">FR06</span></div>
      <?php if ($assigned): ?>
        <div class="state state-green"><?= icon('check') ?><div><b>Bạn đang đảm nhiệm vị trí này</b><p>Xem công việc trong <a href="project.php?id=<?= $pid ?>&tab=tasks">dự án</a>.</p></div></div>
      <?php elseif ($myApp && $myApp['status'] === 'pending'): ?>
        <div class="state state-amber"><?= icon('clock') ?><div><b>Đơn của bạn đang chờ duyệt</b><p>Nộp <?= h(ago($myApp['applied_at'])) ?>. Owner sẽ xem hồ sơ và mức phù hợp của bạn.</p></div></div>
        <?= action_button('withdraw', ['application_id' => $myApp['id']], 'Rút đơn', 'btn-ghost btn-block', '', 'Rút đơn ứng tuyển này?', 'x') ?>
      <?php else: ?>
        <?php if ($myApp): ?><p class="muted small">Đơn trước của bạn: <?= badge('app', $myApp['status']) ?> <?= h(ago($myApp['decided_at'] ?? $myApp['applied_at'])) ?></p><?php endif; ?>
        <?php if (!$acceptsApps): ?>
          <div class="state state-gray"><?= icon('alert') ?><div><b>Vị trí hiện không nhận đơn</b>
            <p><?= $pos['status'] !== 'open' ? 'Vị trí đã đóng.' : ($pos['remaining_slots'] <= 0 ? 'Vị trí đã đủ người.' : 'Dự án không ở trạng thái nhận đơn.') ?> Bạn vẫn có thể bấm nộp để xem CSDL chặn.</p></div></div>
        <?php endif; ?>
        <form method="post" action="action.php" class="form"><?= hidden_common('apply') ?>
          <input type="hidden" name="position_id" value="<?= $id ?>">
          <label>Lời giới thiệu<textarea name="message" rows="4" placeholder="Kinh nghiệm, lý do muốn tham gia, thời gian có thể đóng góp…"></textarea></label>
          <button class="btn btn-primary btn-block"><?= icon('send') ?>Nộp đơn</button>
        </form>
        <p class="hint">CSDL tự chặn nếu vị trí đóng, hết chỗ (BR6), bạn đã có đơn chờ hoặc đang đảm nhiệm.</p>
      <?php endif; ?>
    </section>

    <section class="card">
      <div class="card-head"><h2><?= icon('users') ?>Nhân sự vị trí</h2><b><?= (int)$pos['filled'] ?>/<?= (int)$pos['slots'] ?></b></div>
      <?= meter((int)$pos['filled'], (int)$pos['slots'], 'meter-green') ?>
      <ul class="people">
        <?php foreach ($team as $t): ?><li><?= person($t['full_name'], (int)$t['id'], 'từ ' . h(fdate($t['started_at']))) ?></li><?php endforeach; ?>
        <?php for ($i = count($team); $i < (int)$pos['slots']; $i++): ?><li class="slot-empty"><span class="avatar avatar-sm avatar-empty"><?= icon('plus') ?></span>Chỗ trống</li><?php endfor; ?>
      </ul>
      <?php if ($appStats): ?><p class="muted small">Đơn: <?php foreach ($appStats as $s => $n) echo badge('app', $s) . ' ' . (int)$n . ' &nbsp;'; ?></p><?php endif; ?>
    </section>

    <?php if ($owner): ?>
    <section class="card">
      <div class="card-head"><h2><?= icon('shield') ?>Quản lý tuyển dụng</h2><span class="muted">Owner · FR04</span></div>
      <form method="post" action="action.php" class="inline-form"><?= hidden_common('update_slots') ?>
        <input type="hidden" name="position_id" value="<?= $id ?>">
        <label class="inline-label">Số người cần<input name="slots" type="number" value="<?= (int)$pos['slots'] ?>" class="w-num"></label>
        <button class="btn btn-outline">Lưu</button>
      </form>
      <p class="hint">Không giảm được xuống dưới số người đang đảm nhiệm (BR6).</p>
      <div class="btn-row">
        <?= $pos['status'] === 'open'
            ? action_button('close_position', ['position_id' => $id], 'Đóng tuyển', 'btn-outline', '', 'Đóng tuyển vị trí này?', 'pause')
            : action_button('open_position', ['position_id' => $id], 'Mở tuyển lại', 'btn-primary', '', '', 'check') ?>
      </div>
    </section>
    <?php endif; ?>
  </div>
</div>

<?php if ($owner):
  dialog_start('dlg-edit-position', 'Sửa vị trí', 'FR04 · sp_update_position'); ?>
  <form method="post" action="action.php" class="form"><?= hidden_common('update_position') ?>
    <input type="hidden" name="position_id" value="<?= $id ?>">
    <label>Tên vị trí<input name="title" value="<?= h($pos['title']) ?>" required maxlength="150"></label>
    <label>Mô tả<textarea name="description" rows="5"><?= h($pos['description']) ?></textarea></label>
    <div class="form-actions"><button type="button" class="btn btn-ghost" data-close>Hủy</button><button class="btn btn-primary">Lưu thay đổi</button></div>
  </form>
<?php dialog_end(); endif;
page_end();
