<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR05: tìm dự án; FR03: tạo dự án
$domains = q('SELECT id, name FROM domain ORDER BY id');
$skills  = q('SELECT id, name FROM skill ORDER BY name');
$kw = $_GET['kw'] ?? ''; $dom = $_GET['domain'] ?? ''; $sk = $_GET['skill'] ?? '';
$rows = call_sp('sp_search_projects', [$kw ?: null, $dom ?: null, $sk ?: null, 50, 0])[0] ?? [];
page_start('Dự án'); ?>
<div class="card"><div class="card-body">
  <h5>Tìm dự án (FR05)</h5>
  <form class="row g-2 mb-3">
    <div class="col-md-4"><input class="form-control" name="kw" value="<?= h($kw) ?>" placeholder="Từ khóa"></div>
    <div class="col-md-3"><select class="form-select" name="domain"><option value="">-- Lĩnh vực --</option>
      <?php foreach ($domains as $d): ?><option value="<?= $d['id'] ?>" <?= $dom == $d['id'] ? 'selected' : '' ?>><?= h($d['name']) ?></option><?php endforeach; ?></select></div>
    <div class="col-md-3"><select class="form-select" name="skill"><option value="">-- Kỹ năng cần --</option>
      <?php foreach ($skills as $s): ?><option value="<?= $s['id'] ?>" <?= $sk == $s['id'] ? 'selected' : '' ?>><?= h($s['name']) ?></option><?php endforeach; ?></select></div>
    <div class="col-md-2"><button class="btn btn-secondary w-100">Tìm</button></div>
  </form>
  <?= table($rows, ['title' => 'Dự án', 'status' => 'Trạng thái', 'domains' => 'Lĩnh vực', 'owner_name' => 'Owner', 'open_positions' => 'Vị trí đang mở'],
      fn($r) => '<a href="project.php?id=' . (int)$r['id'] . '">Mở</a>') ?>
</div></div>

<div class="card" id="new"><div class="card-body">
  <h5>Tạo dự án mới (FR03)</h5>
  <form method="post" action="action.php"><?= hidden_common('create_project') ?>
    <input class="form-control mb-2" name="title" placeholder="Tên dự án" required>
    <textarea class="form-control mb-2" name="description" rows="3" placeholder="Mục tiêu, tình hình, nhu cầu hỗ trợ"></textarea>
    <input class="form-control mb-2" name="repository_url" placeholder="Đường dẫn kho mã (không bắt buộc)">
    <div class="mb-2">Lĩnh vực (ít nhất một — BR4):
      <?php foreach ($domains as $d): ?>
        <label class="ms-2"><input type="checkbox" name="domain_ids[]" value="<?= $d['id'] ?>"> <?= h($d['name']) ?></label>
      <?php endforeach; ?></div>
    <button class="btn btn-primary">Tạo dự án</button> <small class="text-muted">Bạn sẽ thành owner.</small>
  </form>
</div></div>
<?php page_end();
