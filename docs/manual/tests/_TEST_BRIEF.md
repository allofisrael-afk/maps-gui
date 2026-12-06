# Brief for stage-3 test subagents (maps-gui operating manual)

You write and run NEW boundary/category tests for ONE domain. Repo: d:\PY-IS\maps-gui. Approved plan: docs/manual/tests/RUN_PLAN.md. Decisions: docs/manual/decisions.md (D-M2, D-M5..D-M9 apply).

## Hard rules
- **Never modify source code, config or data** anywhere in the repo or the isolated copy. Never "fix" code or change thresholds so a test passes. You may only create files under `d:\PY-IS\maps-gui\docs\manual\tests\<your-folder>\` and your results under `docs\manual\tests\results\`.
- **Run only against the isolated copy.** Before running anything: `source /d/PY-IS/maps-gui/docs/manual/tests/iso_env.sh` (sets `$ISO`, `$ISO_PY`, and redirects all caches/stations to the isolated copy). Your test scripts must put `$ISO` (env var `ISO`) first on `sys.path` and import modules from there, NEVER from d:\PY-IS\maps-gui. Run with `"$ISO_PY" <your_test.py>` and with cwd = `$ISO`.
- **No network.** Block sockets in every test process (e.g. monkeypatch `socket.socket.connect` / `socket.create_connection` to raise) and mock every HTTP call (`requests.get/post/Session.request`). No real API keys: if a code path needs a key env var, set a fake SENTINEL value.
- Never read or print `.env`, `wa-status/config.json`, `wa-status/session/`. Never copy secrets into files (the FR24 token in api_service.dart: location only).
- Do not start servers on ports 5002-5004 (another run may use them). Use Flask `app.test_client()` instead.
- Only `$ISO_PY` and the standard library plus packages already in that venv. Do NOT pip install anything (no fakeredis, no pytest if absent — use plain scripts or unittest).
- An existing regression run may be executing in parallel in `$ISO`; do not touch `$ISO/tests/`, `$ISO/.qa/` or golden files.

## Method (mandatory order)
1. Read your domain's analysis notes in `docs/manual/_analysis/` (sections 6 and 14 especially) and `docs/manual/categories.md`.
2. For each process/category in your scope, create examples: valid; boundary (exactly at the threshold, just below, just above); invalid (missing, wrong format, out of range, empty, duplicate); ambiguous.
3. **Write the expected result into the test file BEFORE running**, according to the MEANING of the category (what a user would reasonably expect), not merely what the code does. Apply the owner's decisions: D-M6 out_of_range threshold = the range itself (×1); D-M7 missing elevation = "unknown" — both "visible" and "blocked" count as deviations (verdict `fail`, note "D-M7"); D-M8 NOTAM plurals must be caught and unmatched items must be counted (otherwise `fail`). If the meaning is genuinely unclear, set expected to `"UNCLEAR: <question>"` and verdict `unclear` — do not guess.
4. Run. Compare expected vs actual. For each mismatch, inspect intermediate values to locate the source (function + file:line in the ISO copy, which mirrors the repo).
5. If a test cannot run, mark `not_run` with the reason. Never present an estimated result as a run result.

## Output
- Results JSON: `docs/manual/tests/results/<ID>_<domain>.json`: a list of objects with keys:
  `id, process, category, kind (valid|boundary|invalid|ambiguous), input, expected, actual, verdict (pass|fail|unclear|not_run), source (file:line), note`.
- A short Hebrew summary `docs/manual/tests/<your-folder>/SUMMARY.md`: what was run, how to re-run (exact command), counts per category (pass/fail/unclear/not_run), each failure with cause, code location, severity (קריטי/גבוה/בינוני/נמוך) and suggested fix, plus recurring confusions and missing/overlapping categories you noticed.
- Final reply to me: paths, counts, top failures (10 lines max).
