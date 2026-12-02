<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR09: mọi công việc đang được giao cho tôi, ở mọi dự án — đổi trạng thái ngay tại đây (sp_update_task_status).
$tasks = q("SELECT t.id, t.title, t.description, t.status, t.due_date, t.completed_at, p.id AS pid, p.title AS ptitle, p.status AS pstatus
              FROM task t JOIN task_assignment ta ON ta.task_id = t.id AND ta.user_id = ? AND ta.unassigned_at IS NULL
              JOIN project p ON p.id = t.project_id
             ORDER BY t.due_date IS NULL, t.due_date, t.id", [$me]);
$cols = ['todo' => [], 'in_progress' => [], 'done' => []];
foreach ($tasks as $t) $cols[$t['status']][] = $t;
$projects = array_unique(array_column($tasks, 'ptitle', 'pid'));
$late = count(array_filter($tasks, fn($t) => $t['status'] !== 'done' && $t['due_date'] && $t['due_date'] < date('Y-m-d')));

page_start('Công việc của tôi', 'tasks');
page_head('Công việc của tôi', count($tasks) . ' công việc được giao' . ($late ? " · <span class=\"text-red\">$late quá hạn</span>" : '') . ' · đổi trạng thái để cập nhật tiến độ dự án (FR10).'); ?>

<div class="toolbar">
  <label class="search-inline"><?= icon('search') ?><input type="search" placeholder="Lọc theo tên công việc…" data-filter="#my-kanban"></label>
  <select data-project-filter="#my-kanban" aria-label="Lọc theo dự án"><option value="">Mọi dự án</option>
    <?php foreach ($projects as $pid => $title): ?><option value="<?= (int)$pid ?>"><?= h($title) ?></option><?php endforeach; ?></select>
</div>

<?php if (!$tasks): ?>
  <div class="card"><?= empty_state('Bạn chưa được giao công việc nào', 'Owner giao việc cho thành viên trong tab Công việc của dự án.', 'tasks') ?></div>
<?php else: ?>
<div class="kanban" id="my-kanban">
  <?php foreach ($cols as $status => $list): ?>
    <section class="kcol kcol-<?= $status ?>">
      <header><span class="tm-dot st-<?= $status ?>"></span><b><?= h(status_label('task', $status)) ?></b><em><?= count($list) ?></em></header>
      <div class="kcol-body">
      <?php if (!$list): ?><div class="kempty">Không có việc</div><?php endif; ?>
      <?php foreach ($list as $t): $isLate = $t['status'] !== 'done' && $t['due_date'] && $t['due_date'] < date('Y-m-d'); ?>
        <article class="tcard<?= $isLate ? ' is-late' : '' ?>" data-search="<?= h(mb_strtolower($t['title'] . ' ' . $t['ptitle'])) ?>" data-project="<?= (int)$t['pid'] ?>">
          <a class="tcard-proj" href="project.php?id=<?= (int)$t['pid'] ?>&tab=tasks"><?= icon('folder') ?><?= h($t['ptitle']) ?></a>
          <b class="tcard-title"><?= h($t['title']) ?></b>
          <?php if ($t['description']): ?><p class="clamp-2 muted small"><?= h($t['description']) ?></p><?php endif; ?>
          <div class="tcard-meta"><?= due_chip($t['due_date'], $t['status']) ?></div>
          <div class="tcard-foot">
            <form method="post" action="action.php" class="inline"><?= hidden_common('task_status') ?><input type="hidden" name="task_id" value="<?= (int)$t['id'] ?>">
              <select name="status" class="select-sm" data-autosubmit aria-label="Trạng thái">
                <?php foreach (STATUS['task'] as $k => [$label]): ?><option value="<?= $k ?>" <?= $k === $t['status'] ? 'selected' : '' ?>><?= h($label) ?></option><?php endforeach; ?>
              </select><noscript><button class="btn btn-sm">Lưu</button></noscript></form>
          </div>
        </article>
      <?php endforeach; ?>
      </div>
    </section>
  <?php endforeach; ?>
</div>
<?php endif; ?>
<?php page_end();
