<?php
require __DIR__ . '/lib.php';
$me = require_login();
// FR01, FR02: hồ sơ và kỹ năng. profile.php = của tôi (sửa được); profile.php?id=X = xem hồ sơ người khác (chỉ đọc).
$uid = (int)($_GET['id'] ?? $me);
$self = $uid === $me;
[$info, $skills, $projects] = call_sp('sp_view_profile', [$uid]) + [[], [], []];
if (!$info) { http_response_code(404); page_start('Không tìm thấy', 'profile'); echo '<div class="card">' . empty_state('Không có người dùng này', '', 'user') . '</div>'; page_end(); exit; }
$u = $info[0];
$have = array_flip(array_column($skills, 'skill_id'));
$allSkills = array_values(array_filter(q('SELECT id, name FROM skill ORDER BY name'), fn($s) => !isset($have[$s['id']])));
$activeProjects = array_filter($projects, fn($r) => $r['trang_thai'] === 'Đang hoạt động');
$ownerOf = array_filter($activeProjects, fn($r) => $r['role'] === 'owner');

page_start($self ? 'Hồ sơ của tôi' : $u['full_name'], $self ? 'profile' : ''); ?>

<section class="profile-hero card">
  <?= avatar($u['full_name'], $uid, 'xl') ?>
  <div class="ph-main">
    <h1><?= h($u['full_name']) ?><?= $self ? ' <small class="muted">(bạn)</small>' : '' ?></h1>
    <p class="muted"><?= h($u['bio'] ?: 'Chưa có giới thiệu.') ?></p>
    <div class="hero-meta">
      <span><?= icon('send') ?><?= h($u['email']) ?></span>
      <?php if ($u['profile_url']): ?><a href="<?= h($u['profile_url']) ?>" target="_blank" rel="noopener"><?= icon('link') ?><?= h(preg_replace('#^https?://#', '', $u['profile_url'])) ?></a><?php endif; ?>
      <span><?= icon('calendar') ?>Tham gia <?= h(fdate($u['created_at'])) ?></span>
    </div>
  </div>
  <div class="mini-stats">
    <div><b><?= count($skills) ?></b><span>kỹ năng</span></div>
    <div><b><?= count($activeProjects) ?></b><span>dự án</span></div>
    <div><b><?= count($ownerOf) ?></b><span>làm owner</span></div>
  </div>
</section>

<div class="grid g-3">
  <div class="span-2 stack">
    <section class="card">
      <div class="card-head"><h2><?= icon('layers') ?>Kỹ năng (FR02)</h2><span class="muted">Mức 1 = mới bắt đầu · 5 = thành thạo</span></div>
      <?php if (!$skills): ?>
        <?= empty_state($self ? 'Bạn chưa khai báo kỹ năng nào' : 'Chưa khai báo kỹ năng', $self ? 'Thêm kỹ năng để nhận gợi ý vị trí phù hợp (FR05).' : '', 'layers') ?>
      <?php else: ?>
      <div class="skills">
        <?php foreach ($skills as $s): ?>
          <div class="skill">
            <div><b><?= h($s['ky_nang']) ?></b><div class="chips small"><?= chips($s['linh_vuc']) ?></div></div>
            <div class="skill-level"><?= level_dots((int)$s['muc']) ?><small>Mức <?= (int)$s['muc'] ?></small></div>
            <?php if ($self): ?>
            <div class="skill-act">
              <form method="post" action="action.php" class="inline"><?= hidden_common('set_skill') ?><input type="hidden" name="skill_id" value="<?= (int)$s['skill_id'] ?>">
                <select name="level" class="select-sm" data-autosubmit aria-label="Đổi mức <?= h($s['ky_nang']) ?>">
                  <?php for ($i = 1; $i <= 5; $i++): ?><option value="<?= $i ?>" <?= $i == $s['muc'] ? 'selected' : '' ?>>Mức <?= $i ?></option><?php endfor; ?>
                </select><noscript><button class="btn btn-sm">Lưu</button></noscript></form>
              <?= action_button('remove_skill', ['skill_id' => $s['skill_id']], '', 'btn-icon', '', 'Xóa kỹ năng “' . $s['ky_nang'] . '”?', 'trash') ?>
            </div>
            <?php endif; ?>
          </div>
        <?php endforeach; ?>
      </div>
      <?php endif; ?>
      <?php if ($self): ?>
        <form method="post" action="action.php" class="inline-form add-skill"><?= hidden_common('set_skill') ?>
          <select name="skill_id" aria-label="Kỹ năng"><?= opts($allSkills, 'id', 'name') ?></select>
          <input name="level" type="number" value="3" class="w-num" aria-label="Mức (1–5)">
          <button class="btn btn-primary"><?= icon('plus') ?>Thêm kỹ năng</button>
        </form>
        <p class="hint">Thử nhập mức <b>6</b> để thấy CSDL chặn bằng CHECK <code>level BETWEEN 1 AND 5</code> (BR8 / FR02).</p>
      <?php endif; ?>
    </section>

    <section class="card">
      <div class="card-head"><h2><?= icon('folder') ?>Dự án tham gia</h2></div>
      <?php if (!$projects): ?><?= empty_state('Chưa tham gia dự án nào', '', 'folder') ?><?php else: ?>
      <div class="proj-list">
        <?php foreach ($projects as $r): ?>
          <a class="proj-row<?= $r['trang_thai'] !== 'Đang hoạt động' ? ' is-dim' : '' ?>" href="project.php?id=<?= (int)$r['project_id'] ?>">
            <span class="proj-main"><b><?= h($r['du_an']) ?></b>
              <span class="meta"><?= badge('role', $r['role']) ?><?= $r['trang_thai'] !== 'Đang hoạt động' ? pill('Đã rời', 'gray') : '' ?>
                <?= $r['cac_vi_tri'] ? '<span>' . icon('briefcase') . h($r['cac_vi_tri']) . '</span>' : '' ?></span></span>
            <?= icon('arrow') ?></a>
        <?php endforeach; ?>
      </div><?php endif; ?>
    </section>
  </div>

  <?php if ($self): ?>
  <section class="card">
    <div class="card-head"><h2><?= icon('user') ?>Thông tin cá nhân (FR01)</h2></div>
    <form method="post" action="action.php" class="form"><?= hidden_common('update_profile') ?>
      <label>Email<input value="<?= h($u['email']) ?>" disabled></label>
      <label>Họ tên<input name="full_name" value="<?= h($u['full_name']) ?>" required maxlength="150"></label>
      <label>Giới thiệu<textarea name="bio" rows="4" placeholder="Bạn giỏi gì, muốn tham gia loại dự án nào?"><?= h($u['bio']) ?></textarea></label>
      <label>Đường dẫn hồ sơ<input name="profile_url" value="<?= h($u['profile_url']) ?>" placeholder="https://github.com/…"></label>
      <button class="btn btn-primary btn-block">Lưu hồ sơ</button>
    </form>
  </section>
  <?php else: ?>
  <section class="card"><div class="card-head"><h2><?= icon('shield') ?>Hồ sơ công khai</h2></div>
    <p class="muted">Bạn đang xem hồ sơ của người khác (chỉ đọc). Owner dùng trang này để xem kỹ năng tự khai của ứng viên khi duyệt đơn (FR07).</p>
    <a class="btn btn-outline btn-block" href="javascript:history.back()"><?= icon('back') ?>Quay lại</a></section>
  <?php endif; ?>
</div>
<?php page_end();
