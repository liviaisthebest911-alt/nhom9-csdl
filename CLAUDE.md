# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

University database course project (Nhóm 9): a MariaDB implementation of a people-matching / multi-discipline project collaboration system, designed in `docs/bao-cao-phan-tich-thiet-ke-CSDL.pdf` (16 BCNF tables). All business rules live **in the database** (CHECK, generated-column UNIQUE, triggers, stored procedures). `web/` is a thin plain-PHP demo layer only. Docs, comments, error messages and commit messages are in Vietnamese. **`CONVENTIONS.md` is the binding team contract — read it before changing SQL.**

## Commands

Target is MariaDB ≥ 10.4 (XAMPP on Windows; README shows `C:\xampp\mysql\bin\mysql`, on Linux plain `mysql` works). Always run from the repo root — `00_run_all.sql` uses relative `SOURCE sql/...` paths.

```sh
# Rebuild DB from scratch (DROPS nhom9_csdl). Last line must be "OK: nhom9_csdl da duoc dung lai".
# Keep --abort-source-on-error, otherwise source continues past errors and still prints OK.
mysql -u root --default-character-set=utf8mb4 --abort-source-on-error -e "source sql/00_run_all.sql"

# Schema constraint tests: --force because statements fail on purpose. Expect exactly 12 ERROR lines, each under a [PHẢI LỖI] line.
mysql -u root nhom9_csdl --force --default-character-set=utf8mb4 -e "source tests/test_schema_constraints.sql"

# Self-grading logic tests: last line must be "FAIL = 0". They COMMIT test data (IDs ≥ 900, *@test.vn),
# so run right after a rebuild, scenarios before logic; rebuild before re-running.
mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_scenarios.sql"
mysql -u root nhom9_csdl --default-character-set=utf8mb4 -e "source tests/test_logic.sql"

# Web demo (needs pdo_mysql). Login with any seeded demo account, password 123456.
php -S localhost:8000 -t web
```

- No per-test runner. Each test file defines `t_expect_error(label, sql, prefix)`, `t_expect_ok(label, sql)`, `t_check(label, cond, detail)` that record into a temp table `t_result`, then prints PASS/FAIL per row and a total. To run one check, rebuild the DB and source a file containing the helper definitions plus the single call and the final `SELECT … FROM t_result`.
- `tests/test_concurrent_accept.bat` is Windows-only: real concurrent `sp_accept_application` on seed data; exactly one must succeed, the other fails with `BR6`.
- Web DB connection defaults to `root`/no password @ `127.0.0.1:3306/nhom9_csdl`; override with `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASS`.

## Architecture

**Packages A–E** each own a set of tables and two files: `sql/{10..50}_X_schema.sql` (tables) and `sql/{61..65}_X_logic.sql` (triggers/procedures/views). A = users/skills/suggestions, B = project/domain (+ owns `00_run_all.sql` and `web/lib.php`), C = positions/applications/accept, D = tasks/progress/status history, E = members/position assignment/owner handover. `90_seed.sql` is shared seed data with fixed ID ranges (CONVENTIONS §7). Schema files load in FK order A→E; logic files load after all tables, in any order (MariaDB doesn't check called procedures exist at CREATE time — errors only surface at runtime).

**Cross-package calls only go through the contract in CONVENTIONS §6** (e.g. `hp_add_or_restore_member`, `hp_lock_project_for_owner`, `fn_position_filled`, views `v_position_slots`, `v_project_progress`, `v_project_staffing`). Don't write to another package's tables directly except via triggers documented in its logic file. Keep names/parameters of contract procedures stable.

**Procedure rules that are easy to break** (CONVENTIONS §4–5):
- `sp_*` = entry points: own `START TRANSACTION … COMMIT` with `EXIT HANDLER` doing `ROLLBACK; RESIGNAL;`. First param of any writing `sp_` is `p_actor_id`; authorization (BR9 owner check) happens inside the procedure.
- `hp_*` = helpers called from other packages' `sp_`: **never** start/commit/rollback a transaction or declare an exit handler — `START TRANSACTION` implicitly commits the caller's partial work. Just `SIGNAL`.
- Errors: `SIGNAL SQLSTATE '45000'` with a Vietnamese message **prefixed by the rule code** from the report (`'BR6: Vị trí đã hết chỗ'`). Tests match on this prefix and the web shows it verbatim.
- Row locks (`SELECT … FOR UPDATE`) must follow the order `project → positions → application / project_handover → project_member → position_assignment / task` to avoid deadlocks.
- Prefixes: params `p_`, locals `v_`; triggers `trg_<table>_<bi|bu|bd|ai|au|ad>`; constraints `pk_ fk_ uq_ ck_ ix_ ft_`. Lists are passed as `'1,3,4'` strings and read with `FIND_IN_SET`.
- Triggers only `SIGNAL` or modify *other* tables (plus `SET NEW.col` in BEFORE triggers).

**Partial-unique pattern:** MariaDB has no `UNIQUE … WHERE`. Uniqueness like "one pending application per user/position", "one pending handover per project", "at most one active owner" is done with a `STORED` generated column that is `1` when the row must be unique and `NULL` otherwise, plus a `UNIQUE` index on it. "At least one owner/domain" (BR2/BR4) is enforced by procedures and `BEFORE UPDATE/DELETE` triggers.

**Compatibility constraints:** tables `users` and `positions` (not `user`/`position` — reserved/parsed as functions). No MariaDB ≥10.5 features (`INSERT … RETURNING`, `JSON_TABLE`). Generated columns use `STORED`, not `PERSISTENT`. Times via `NOW()` only (never `UTC_TIMESTAMP()`); statuses are `VARCHAR` + `CHECK IN (...)` with the report's exact values.

**Seed data:** `90_seed.sql` is what `tests/` rely on (IDs 1–11, positions 1–9…; never change those rows). `95_demo_data.sql` adds richer demo data with new IDs only (see CONVENTIONS §7) and is sourced by `00_run_all.sql`.

**Web layer:** read pages use `q()` (parameterized SELECT); every write is a POST to `web/action.php`, which maps `act` → `sp_` name + ordered POST fields via the `$ACTIONS` table and always injects the session user as `p_actor_id`. To expose a new operation, add a row there — never INSERT/UPDATE from PHP. `call_sp()` only accepts names matching `^sp_[a-z_]+$`. `lib.php` also holds the app shell (`page_start`/`page_head`/`page_end`, `auth_start`), status labels/badges (`STATUS`, `badge()`), inline SVG icons (`icon()`), SVG/CSS charts (`ring`, `donut`, `hbars`, `columns`, `meter`), the notification bell (`notifications()`), and syncs PHP's timezone to MariaDB `NOW()` on connect. Flash errors starting with `BRx:`/`FRxx:` render as a rule-code toast. `app.js` handles dialogs (`data-open`, `#hash` auto-open), `data-confirm`, `data-autosubmit`, and client-side filters; no external libraries or CDNs (demo must work offline).

## Git

Edit only your package's files; shared files (`00_run_all.sql`, `90_seed.sql`, `CONVENTIONS.md`) need team agreement. Rebuild with `00_run_all.sql` with no `ERROR` before pushing. Commit messages in Vietnamese, prefixed with the package(s): `[C] Thêm sp_accept_application`. `.bat` files must stay CRLF (`.gitattributes`).
