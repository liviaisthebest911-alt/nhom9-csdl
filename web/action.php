<?php
// =====================================================================
// Mọi thao tác GHI đi qua file này: form gửi "act" + các trường,
// file tra bảng bên dưới để biết gọi sp_ nào với tham số nào.
// p_actor_id luôn lấy từ session (người đang đăng nhập), không lấy từ form.
// Gói nào thêm thao tác thì thêm dòng vào bảng của gói đó.
// =====================================================================
require __DIR__ . '/lib.php';
$actor = require_login();

// act => [procedure, [các trường POST theo đúng thứ tự tham số SAU p_actor_id], thông báo thành công]
$ACTIONS = [
    // Gói A — hồ sơ, kỹ năng (FR01, FR02)
    'update_profile'     => ['sp_update_profile',   ['full_name', 'bio', 'profile_url'], 'Đã cập nhật hồ sơ'],
    'set_skill'          => ['sp_set_user_skill',   ['skill_id', 'level'], 'Đã lưu kỹ năng'],
    'remove_skill'       => ['sp_remove_user_skill', ['skill_id'], 'Đã xóa kỹ năng'],
    // Gói B — dự án (FR03)
    'create_project'     => ['sp_create_project',   ['title', 'description', 'repository_url', 'domain_ids'], 'Đã tạo dự án'],
    'update_project'     => ['sp_update_project',   ['project_id', 'title', 'description', 'repository_url'], 'Đã cập nhật thông tin dự án'],
    'set_domains'        => ['sp_set_project_domains', ['project_id', 'domain_ids'], 'Đã cập nhật lĩnh vực'],
    'change_status'      => ['sp_change_project_status', ['project_id', 'new_status', 'note'], 'Đã đổi trạng thái dự án'],
    // Gói C — vị trí, ứng tuyển, duyệt đơn (FR04, FR06, FR07)
    'create_position'    => ['sp_create_position',  ['project_id', 'title', 'description', 'slots'], 'Đã tạo vị trí'],
    'update_position'    => ['sp_update_position',  ['position_id', 'title', 'description'], 'Đã cập nhật vị trí'],
    'set_requirement'    => ['sp_set_position_requirement', ['position_id', 'skill_id', 'min_level'], 'Đã lưu kỹ năng yêu cầu'],
    'remove_requirement' => ['sp_remove_position_requirement', ['position_id', 'skill_id'], 'Đã bỏ kỹ năng yêu cầu'],
    'open_position'      => ['sp_open_position',    ['position_id'], 'Đã mở tuyển'],
    'close_position'     => ['sp_close_position',   ['position_id'], 'Đã đóng tuyển'],
    'update_slots'       => ['sp_update_position_slots', ['position_id', 'slots'], 'Đã đổi số người cần'],
    'apply'              => ['sp_apply',            ['position_id', 'message'], 'Đã nộp đơn ứng tuyển'],
    'withdraw'           => ['sp_withdraw_application', ['application_id'], 'Đã rút đơn'],
    'accept'             => ['sp_accept_application', ['application_id'], 'Đã chấp nhận đơn — ứng viên đã vào dự án và đảm nhiệm vị trí'],
    'reject'             => ['sp_reject_application', ['application_id'], 'Đã từ chối đơn'],
    // Gói D — công việc (FR09)
    'create_task'        => ['sp_create_task',      ['project_id', 'title', 'description', 'due_date'], 'Đã tạo công việc'],
    'update_task'        => ['sp_update_task',      ['task_id', 'title', 'description', 'due_date'], 'Đã cập nhật công việc'],
    'assign_task'        => ['sp_assign_task',      ['task_id', 'user_id'], 'Đã giao việc'],
    'unassign_task'      => ['sp_unassign_task',    ['task_id', 'user_id'], 'Đã bỏ giao việc'],
    'task_status'        => ['sp_update_task_status', ['task_id', 'status'], 'Đã đổi trạng thái công việc'],
    // Gói E — thành viên, bàn giao (FR08, FR12)
    'end_assignment'     => ['sp_end_position_assignment', ['user_id', 'position_id'], 'Đã kết thúc đảm nhiệm'],
    'leave_project'      => ['sp_leave_project',    ['project_id'], 'Đã rời dự án'],
    'request_handover'   => ['sp_request_handover', ['project_id', 'to_user_id', 'note'], 'Đã gửi yêu cầu bàn giao'],
    'cancel_handover'    => ['sp_cancel_handover',  ['handover_id'], 'Đã hủy yêu cầu bàn giao'],
    'respond_handover'   => ['sp_respond_handover', ['handover_id', 'accept'], 'Đã phản hồi yêu cầu bàn giao'],
];

if ($_SERVER['REQUEST_METHOD'] !== 'POST' || !isset($ACTIONS[$_POST['act'] ?? ''])) {
    http_response_code(400); exit('Thao tác không hợp lệ');
}
[$proc, $fields, $okMsg] = $ACTIONS[$_POST['act']];

$params = [$actor];
foreach ($fields as $f) {
    $v = $_POST[$f] ?? null;
    if (is_array($v)) $v = implode(',', $v);          // checkbox nhiều giá trị -> '1,3,4' (CONVENTIONS mục 4)
    if (is_string($v)) $v = trim($v);
    $params[] = ($v === '' ? null : $v);
}

try {
    $sets = call_sp($proc, $params);
    if ($_POST['act'] === 'respond_handover') $okMsg = $_POST['accept'] ? 'Bạn đã nhận quyền owner dự án' : 'Đã từ chối yêu cầu bàn giao';
    flash('ok', $okMsg);
    // Tạo dự án xong thì mở luôn trang dự án mới
    if ($proc === 'sp_create_project' && isset($sets[0][0]['project_id'])) {
        header('Location: project.php?id=' . (int)$sets[0][0]['project_id']); exit;
    }
    // Tạo vị trí xong thì mở trang vị trí để thêm kỹ năng yêu cầu
    if ($proc === 'sp_create_position' && isset($sets[0][0]['position_id'])) {
        header('Location: position.php?id=' . (int)$sets[0][0]['position_id']); exit;
    }
} catch (PDOException $e) {
    flash('err', sql_error($e));
}
back();
