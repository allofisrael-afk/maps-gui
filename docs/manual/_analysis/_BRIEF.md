# Brief for analysis subagents (maps-gui operating manual, stage 2)

Repo root: d:\PY-IS\maps-gui (Windows). You analyse ONE domain and write ONE notes file.

## Hard rules
- READ-ONLY on the whole repo. The only file you may create/modify is your own notes file under docs/manual/_analysis/.
- Do not run the app, servers, network calls, builds, pip/npm installs. Reading files and `git log`/`git show`/`grep` are fine. Pure offline Python one-liners that import a module to print a constant are fine only if the module has no side effects at import.
- Never read or copy: `.env`, `wa-status/config.json`, `wa-status/session/`, any credential file. If you find a secret/key/token/password or personal data in code or git history, record ONLY its location (file:line or commit hash) and type, never the value.
- Never modify the existing manuals `מדריך-הפעלה-Desktop.md`, `מדריך-הפעלה-Android.md`, or any other file.
- Every claim about the system must cite file:line (repo-relative) and carry one label: **אומת בקוד** / **הסקה** / **לא ידוע**. (Nobody runs anything in this stage, so never use "אומת בהרצה".) Do not invent or fill gaps by guessing.
- If docs/comments (MAPS-GUI_README.md, MAPS-GUI_SRS.md, the existing manuals, code comments) contradict the code, the code wins: record the contradiction in the "סתירות" section with both locations.
- Write the notes in Hebrew. Code identifiers, file names, paths, commands and on-screen text stay in English/original, in backticks.

## Notes file structure (use the sections that apply to your domain; write "לא רלוונטי" otherwise)
1. **קבצים שנקראו**: table: file | נקרא (full) / נסרק (partial, say which parts) | note.
2. **רכיבים וקשרים**: components, who calls whom, data flow, external interfaces (URL host, auth type, rate limits/terms if visible), data structures/files/caches on disk.
3. **תהליכים**: for each user-facing or operational process: מה מפעיל אותו, קלט (fields, units, valid ranges, defaults), שלבים, פלט, טיפול בשגיאות (exact error messages as shown on screen), how to know it succeeded.
4. **אלגוריתמיקה**: per algorithm: מטרה, עקרון פעולה, נוסחאות עם יחידות, פרמטרים וברירות מחדל, הנחות, מגבלות ומקרי קצה. Give one small numeric example you can derive by hand from the code, if possible (mark it הסקה unless trivially from constants).
5. **GUI** (if your domain has UI): every screen/window/panel/button/field/menu: label as on screen, what it does, valid values, error messages. Cite file:line.
6. **קטגוריות וסיווגים**: every classification in the code (category name, meaning, assignment rules, thresholds, defaults, what happens to data matching none). Flag contradictory / overlapping / undefined rules.
7. **משתמשים והרשאות**: user types, permissions, authentication (or state clearly there is none).
8. **אבטחת מידע**: storage & transport, encryption, secrets (location only), input validation, vulnerable deps, logging of sensitive data. Each finding: severity (קריטי/גבוה/בינוני/נמוך), location, suggested fix.
9. **התקנה ותפעול**: requirements, install, config keys (names only), run commands, backup, upgrade.
10. **באגים, חוב טכני, פערי בדיקות**: each with location, severity, suggested fix.
11. **רעיונות לשיפור**: description, benefit, effort, risk, priority.
12. **סתירות תיעוד מול קוד**.
13. **שאלות פתוחות / לא אומת**.
14. **הצעות לבדיקות שלב 3**: concrete runnable test ideas for this domain (valid, boundary at/just-below/just-above thresholds, invalid: missing/bad format/out-of-range/empty/duplicate, ambiguous), with the exact function/endpoint to call and the expected result per the category's MEANING (not just the code). Note which need network (and whether the service is free/no-key public or needs a key).

Be thorough but factual. Length is fine; padding is not. When done, reply with: the notes file path, a 10-line summary, and the list of repo files you read fully vs scanned.
