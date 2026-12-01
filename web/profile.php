<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR01, FR02: hồ sơ và kỹ năng của chính mình
[$info, $skills, $projects] = call_sp('sp_view_profile', [$me]) + [[], [], []];
$u = $info[0];
$allSkills = q('SELECT id, name FROM skill ORDER BY name');
page_start('Hồ sơ'); ?>
<div class="row">
<div class="col-md-5"><div class="card"><div class="card-body">
  <h5>Thông tin cá nhân (FR01)</h5>
  <form method="post" action="action.php"><?= hidden_common('update_profile') ?>
    <label class="form-label">Email</label><input class="form-control mb-2" value="<?= h($u['email']) ?>" disabled>
    <label class="form-label">Họ tên</label><input class="form-control mb-2" name="full_name" value="<?= h($u['full_name']) ?>">
    <label class="form-label">Giới thiệu</label><textarea class="form-control mb-2" name="bio" rows="3"><?= h($u['bio']) ?></textarea>
    <label class="form-label">Đường dẫn hồ sơ</label><input class="form-control mb-2" name="profile_url" value="<?= h($u['profile_url']) ?>">
    <button class="btn btn-primary">Lưu</button>
  </form>
</div></div></div>
<div class="col-md-7"><div class="card"><div class="card-body">
  <h5>Kỹ năng (FR02)</h5>
  <?= table($skills, ['ky_nang' => 'Kỹ năng', 'muc' => 'Mức (1–5)', 'linh_vuc' => 'Lĩnh vực'],
      fn($r) => action_button('remove_skill', ['skill_id' => $r['skill_id']], 'Xóa', 'btn-outline-danger')) ?>
  <form method="post" action="action.php" class="row g-2"><?= hidden_common('set_skill') ?>
    <div class="col-6"><select class="form-select" name="skill_id">
      <?php foreach ($allSkills as $s): ?><option value="<?= $s['id'] ?>"><?= h($s['name']) ?></option><?php endforeach; ?>
    </select></div>
    <div class="col-3"><input class="form-control" name="level" type="number" value="3" title="Mức 1–5"></div>
    <div class="col-3"><button class="btn btn-success w-100">Thêm / đổi mức</button></div>
  </form>
  <small class="text-muted">Thử nhập mức 6 để thấy CSDL chặn (FR02).</small>
</div></div>
<div class="card"><div class="card-body">
  <h5>Dự án tham gia</h5>
  <?= table($projects, ['du_an' => 'Dự án', 'role' => 'Vai trò', 'trang_thai' => 'Tư cách', 'cac_vi_tri' => 'Vị trí'],
      fn($r) => '<a href="project.php?id=' . (int)$r['project_id'] . '">Mở</a>') ?>
</div></div></div>
</div>
<?php page_end();
