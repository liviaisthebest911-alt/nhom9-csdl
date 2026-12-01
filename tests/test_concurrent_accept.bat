@echo off
REM =====================================================================
REM Tinh huong 3 (b): HAI luot duyet DONG THOI cho cho cuoi cung (BR6, BR13)
REM Chay tu THU MUC GOC repo, NGAY SAU khi dung lai DB bang 00_run_all.sql:
REM     tests\test_concurrent_accept.bat
REM
REM Du lieu mau: vi tri 1 (2 cho) dang co 1 nguoi -> con dung 1 cho;
REM              don 5 va don 6 dang pending; owner du an 1 la user 2.
REM Phien "giu khoa" khoa dong positions 1 trong 3 giay de 2 luot duyet chac chan chay chen nhau.
REM Ket qua dung: dung MOT dong "DUYET THANH CONG", dong con lai "ERROR ... BR6",
REM               v_position_slots: filled = 2, remaining_slots = 0.
REM =====================================================================
set MYSQL=C:\xampp\mysql\bin\mysql -u root --default-character-set=utf8mb4 nhom9_csdl

start "giu khoa" /b %MYSQL% -e "START TRANSACTION; SELECT id FROM positions WHERE id = 1 FOR UPDATE; SELECT SLEEP(3); COMMIT;"
timeout /t 1 >nul
start "duyet don 5" /b %MYSQL% -e "CALL sp_accept_application(2, 5); SELECT 'Don 5: DUYET THANH CONG' AS ket_qua;"
start "duyet don 6" /b %MYSQL% -e "CALL sp_accept_application(2, 6); SELECT 'Don 6: DUYET THANH CONG' AS ket_qua;"
timeout /t 6 >nul

echo.
echo ===== Ket qua sau khi ca hai luot chay xong =====
%MYSQL% -t -e "SELECT position_id, slots, filled, remaining_slots FROM v_position_slots WHERE position_id = 1; SELECT id, applicant_id, status FROM application WHERE id IN (5, 6);"
echo Muon chay lai: dung lai DB bang 00_run_all.sql truoc.
