// Tương tác nhỏ cho bản demo, không thư viện ngoài. Mọi thao tác ghi vẫn là form POST tới action.php.
(function () {
  'use strict';
  const $$ = (s, r = document) => Array.from(r.querySelectorAll(s));

  document.addEventListener('click', (e) => {
    const t = e.target;
    // Mở / đóng hộp thoại
    const open = t.closest('[data-open]');
    if (open) { const d = document.getElementById(open.dataset.open); if (d) { d.showModal(); d.querySelector('input:not([type=hidden]),textarea,select')?.focus(); } }
    if (t.closest('[data-close]')) t.closest('dialog')?.close();
    if (t.tagName === 'DIALOG') t.close();                       // bấm ra ngoài khung
    // Menu thả xuống: đóng khi bấm ra ngoài
    $$('details.dropdown[open]').forEach((d) => { if (!d.contains(t)) d.removeAttribute('open'); });
    // Thanh bên trên điện thoại
    if (t.closest('[data-toggle-sidebar]')) document.body.classList.toggle('sidebar-open');
    // Đóng thông báo
    const x = t.closest('.toast-x'); if (x) x.closest('.toast').classList.add('hide');
    // Đăng nhập nhanh bằng tài khoản demo
    const acc = t.closest('[data-login]');
    if (acc) {
      const f = document.getElementById('login-form');
      f.email.value = acc.dataset.login; f.password.value = '123456';
      acc.classList.add('is-loading'); f.requestSubmit();
    }
    // Lọc theo trạng thái bằng chip
    const chip = t.closest('[data-chip-filter] button');
    if (chip) {
      const box = chip.parentElement, target = document.querySelector(box.dataset.chipFilter);
      $$('button', box).forEach((b) => b.classList.toggle('on', b === chip));
      $$('[data-status]', target).forEach((r) => { r.hidden = chip.dataset.value !== '' && r.dataset.status !== chip.dataset.value; });
    }
  });

  // Hỏi lại trước thao tác khó hoàn tác; chống bấm gửi hai lần
  document.addEventListener('submit', (e) => {
    const f = e.target;
    if (f.dataset.confirm && !confirm(f.dataset.confirm)) { e.preventDefault(); return; }
    if (f.dataset.sent) { e.preventDefault(); return; }
    f.dataset.sent = '1';
    f.querySelector('button:not([type=button])')?.classList.add('is-loading');
  });

  // Quay lại trang bằng nút Back (bfcache): mở khóa các form đã gửi
  window.addEventListener('pageshow', (e) => {
    if (e.persisted) $$('form[data-sent]').forEach((f) => { delete f.dataset.sent; f.querySelector('.is-loading')?.classList.remove('is-loading'); });
  });

  // Chọn là lưu (trạng thái công việc, mức kỹ năng)
  document.addEventListener('change', (e) => { if (e.target.matches('[data-autosubmit]')) e.target.form.requestSubmit(); });

  // Lọc thẻ ngay trên trang: ô tìm, "chỉ việc của tôi", lọc theo dự án
  const applyFilters = (root) => {
    const kw = (document.querySelector(`[data-filter="#${root.id}"]`)?.value || '').trim().toLowerCase();
    const mine = document.querySelector(`[data-mine-toggle="#${root.id}"]`)?.checked;
    const proj = document.querySelector(`[data-project-filter="#${root.id}"]`)?.value || '';
    $$('[data-search]', root).forEach((c) => {
      c.hidden = (kw && !c.dataset.search.includes(kw)) || (mine && c.dataset.mine !== '1') || (proj && c.dataset.project !== proj);
    });
    $$('.kcol', root).forEach((col) => {
      const count = $$('[data-search]:not([hidden])', col).length;
      const em = col.querySelector('header em');
      if (em) em.textContent = count;
      const empty = col.querySelector('[data-filter-empty]');
      if (empty) empty.hidden = count > 0;
    });
  };
  $$('[data-filter],[data-mine-toggle],[data-project-filter]').forEach((el) => {
    const root = document.querySelector(el.dataset.filter || el.dataset.mineToggle || el.dataset.projectFilter);
    if (root) el.addEventListener(el.tagName === 'INPUT' && el.type === 'search' ? 'input' : 'change', () => applyFilters(root));
  });

  // Thông báo tự ẩn (lỗi để lâu hơn để kịp đọc mã luật)
  $$('.toast').forEach((t) => setTimeout(() => t.classList.add('hide'), t.classList.contains('toast-err') ? 9000 : 4500));

  // Mở hộp thoại theo #hash (vd projects.php#new-project), phím "/" để tìm kiếm, Esc đóng menu
  const h = location.hash.slice(1);
  if (h) document.getElementById('dlg-' + h)?.showModal();
  document.addEventListener('keydown', (e) => {
    if (e.key === '/' && !/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName)) { e.preventDefault(); document.querySelector('.search input')?.focus(); }
    if (e.key === 'Escape') { $$('details.dropdown[open]').forEach((d) => d.removeAttribute('open')); document.body.classList.remove('sidebar-open'); }
  });
})();
