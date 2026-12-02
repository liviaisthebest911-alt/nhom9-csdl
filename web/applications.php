<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR06: đơn tôi đã nộp (sp_my_applications) · FR07: đơn chờ tôi duyệt ở mọi dự án tôi là owner.
$view = ($_GET['view'] ?? '') === 'review' ? 'review' : 'mine';
$mine = call_sp('sp_my_applications', [$me])[0] ?? [];
$posOf = array_column(q('SELECT id, position_id FROM application WHERE applicant_id = ?', [$me]), 'position_id', 'id');
$review = q("SELECT a.id, a.applied_at, a.message, u.id AS uid, u.full_name, u.email, po.id AS pos_id, po.title AS pos, p.id AS pid, p.title AS proj,
                    (SELECT COUNT(*) FROM position_skill_requirement r JOIN user_skill us ON us.skill_id = r.skill_id AND us.user_id = u.id
                      WHERE r.position_id = po.id AND us.level >= r.min_level) AS ok,
                    (SELECT COUNT(*) FROM position_skill_requirement r WHERE r.position_id = po.id) AS tot,
                    v.remaining_slots, v.slots
               FROM application a JOIN users u ON u.id = a.applicant_id JOIN positions po ON po.id = a.position_id
               JOIN project p ON p.id = po.project_id JOIN v_position_slots v ON v.position_id = po.id
               JOIN project_member pm ON pm.project_id = p.id AND pm.user_id = ? AND pm.role = 'owner' AND pm.left_at IS NULL
              WHERE a.status = 'pending' ORDER BY a.applied_at", [$me]);
$isOwner = (bool) q("SELECT 1 FROM project_member WHERE user_id = ? AND role = 'owner' AND left_at IS NULL", [$me]);
$cnt = array_count_values(array_column($mine, 'status'));

page_start('Đơn ứng tuyển', 'applications');
page_head('Đơn ứng tuyển', 'Theo dõi đơn bạn đã nộp' . ($isOwner ? ' và duyệt đơn vào các dự án bạn làm owner.' : '.'),
    '<a class="btn btn-outline" href="positions.php">' . icon('search') . 'Tìm vị trí</a>'); ?>

<div class="toolbar"><div class="seg">
  <a href="applications.php" class="<?= $view === 'mine' ? 'on' : '' ?>">Đơn của tôi <em><?= count($mine) ?></em></a>
  <?php if ($isOwner): ?><a href="applications.php?view=review" class="<?= $view === 'review' ? 'on' : '' ?>">Chờ tôi duyệt <em class="<?= $review ? 'hot' : '' ?>"><?= count($review) ?></em></a><?php endif; ?>
</div></div>

<?php if ($view === 'mine'): ?>
  <div class="chip-filter" data-chip-filter="#my-apps">
    <button class="on" data-value="">Tất cả <em><?= count($mine) ?></em></button>
    <?php foreach (STATUS['app'] as $k => [$label]): ?><button data-value="<?= $k ?>"><?= h($label) ?> <em><?= (int)($cnt[$k] ?? 0) ?></em></button><?php endforeach; ?>
  </div>
  <section class="card">
  <?php if (!$mine): ?>
    <?= empty_state('Bạn chưa nộp đơn nào', 'Xem các vị trí phù hợp với kỹ năng của bạn.', 'send', '<a class="btn btn-primary btn-sm" href="positions.php?sort=match">Xem gợi ý</a>') ?>
  <?php else: ?>
    <div class="table-wrap"><table class="table" id="my-apps">
      <thead><tr><th>Vị trí</th><th>Dự án</th><th>Trạng thái</th><th>Nộp</th><th>Xử lý</th><th></th></tr></thead>
      <tbody>
      <?php foreach ($mine as $a): ?>
        <tr data-status="<?= h($a['status']) ?>">
          <td><a href="position.php?id=<?= (int)($posOf[$a['application_id']] ?? 0) ?>"><b><?= h($a['position_title']) ?></b></a></td>
          <td><?= h($a['project_title']) ?></td>
          <td><?= badge('app', $a['status']) ?></td>
          <td class="nowrap" title="<?= h($a['applied_at']) ?>"><?= h(ago($a['applied_at'])) ?></td>
          <td class="nowrap"><?= $a['decided_at'] ? h(ago($a['decided_at'])) . '<small class="muted"> · ' . h($a['nguoi_xu_ly']) . '</small>' : '<span class="muted">—</span>' ?></td>
          <td class="nowrap"><?= $a['status'] === 'pending' ? action_button('withdraw', ['application_id' => $a['application_id']], 'Rút đơn', 'btn-ghost', '', 'Rút đơn ứng tuyển này?') : '' ?></td>
        </tr>
      <?php endforeach; ?>
      </tbody></table></div>
  <?php endif; ?>
  </section>

<?php else: ?>
  <?php if (!$review): ?>
    <div class="card"><?= empty_state('Không còn đơn nào chờ duyệt', 'Đơn mới vào các dự án bạn làm owner sẽ hiện ở đây.', 'inbox') ?></div>
  <?php else: ?>
  <section class="card"><div class="apps">
    <?php foreach ($review as $a): $ok = (int)$a['ok']; $tot = (int)$a['tot']; ?>
      <div class="app-row">
        <div class="app-who"><?= person($a['full_name'], (int)$a['uid'], h($a['email'])) ?><small class="muted">Nộp <?= h(ago($a['applied_at'])) ?></small></div>
        <div class="app-body"><span><b><a href="position.php?id=<?= (int)$a['pos_id'] ?>"><?= h($a['pos']) ?></a></b> · <a class="muted" href="project.php?id=<?= (int)$a['pid'] ?>&tab=applications"><?= h($a['proj']) ?></a></span>
          <?php if ($a['message']): ?><p class="quote">“<?= h($a['message']) ?>”</p><?php endif; ?>
          <small class="muted">Vị trí còn <?= (int)$a['remaining_slots'] ?>/<?= (int)$a['slots'] ?> chỗ</small></div>
        <div class="app-match"><?php if ($tot): ?><span><b><?= $ok ?>/<?= $tot ?></b> kỹ năng đạt</span><?= meter($ok, $tot, $ok === $tot ? 'meter-green' : '') ?>
          <?php else: ?><span class="muted">Chưa có tiêu chí</span><?php endif; ?></div>
        <div class="app-act">
          <?= action_button('accept', ['application_id' => $a['id']], 'Nhận', 'btn-primary', '', '', 'check') ?>
          <?= action_button('reject', ['application_id' => $a['id']], 'Từ chối', 'btn-ghost', '', 'Từ chối đơn của ' . $a['full_name'] . '?') ?></div>
      </div>
    <?php endforeach; ?>
  </div></section>
  <?php endif; ?>
<?php endif; ?>
<?php page_end();
