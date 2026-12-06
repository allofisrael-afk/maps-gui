// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// B4: בדיקות גבול/קטגוריה ל-JS של מפת הדסקטופ (map.html שמחולל מ-MAP.py בעותק המבודד).
// הרצה: source iso_env.sh; cd "$ISO"; "$ISO_PY" <B4>/gen_map.py; node <B4>/test_js.js
// התוצאה הצפויה של כל בדיקה נכתבה כאן לפני ההרצה, לפי המשמעות (לא לפי מה שהקוד עושה).
'use strict';  // מצב קפדני
const fs = require('fs');  // כתיבת תוצאות וקריאת MAP.py לשורות מקור
const path = require('path');  // נתיבים
const h = require('./harness.js');  // סביבת ההרצה

const ISO = process.env.ISO;  // העותק המבודד
if (!ISO) { console.error('ISO not set: source iso_env.sh first'); process.exit(2); }  // חובה לעבוד מול העותק המבודד
const HTML = path.join(ISO, '_isolated', 'b4_tmp', 'map_desktop.html');  // המפה שחוללה ע"י gen_map.py
const MAPPY = fs.readFileSync(path.join(ISO, 'MAP.py'), 'utf8').split(/\r?\n/);  // שורות MAP.py (לציון מקור מדויק)
const OUT = path.join(__dirname, '_js_results.json');  // קובץ ביניים — נכתב אחרי כל בדיקה
const results = [];  // כל התוצאות

// מאתר את מספר השורה ב-MAP.py שבה מופיע טקסט (הגדרת פונקציה וכו')
function src(needle, nth) {
  let k = 0;  // מונה התאמות
  for (let i = 0; i < MAPPY.length; i++) { if (MAPPY[i].indexOf(needle) !== -1) { if (k === (nth || 0)) return 'MAP.py:' + (i + 1); k++; } }  // השורה
  return 'MAP.py:?';  // לא נמצא
}

// רישום תוצאה ושמירה מיידית לקובץ (שמירה מצטברת)
function record(t, actual, verdict, note) {
  results.push({ id: t.id, process: t.process, category: t.category, kind: t.kind, input: t.input, expected: t.expected, actual, verdict, source: t.source, note: note || t.note || '' });  // שורה
  fs.writeFileSync(OUT, JSON.stringify(results, null, 1), 'utf8');  // שמירה אחרי כל בדיקה
}

// השוואה עמוקה עם סבולת למספרים
function eq(a, b, tol) {
  tol = tol == null ? 1e-4 : tol;  // ברירת מחדל
  if (typeof a === 'number' && typeof b === 'number') return Math.abs(a - b) <= tol;  // מספרים
  if (a === null || b === null || typeof a !== 'object' || typeof b !== 'object') return a === b;  // פרימיטיביים
  const ka = Object.keys(a), kb = Object.keys(b);  // מפתחות
  if (ka.length !== kb.length) return false;  // מספר שדות שונה
  return ka.every((k) => eq(a[k], b[k], tol));  // כל שדה
}
const tick = () => new Promise((r) => setImmediate(r));  // מחכה לסיום microtasks של Promise
function plain(x) { return x == null ? x : JSON.parse(JSON.stringify(x)); }  // העתקה נקייה מאובייקטי ההקשר

// אובייקט שכבה מזויף ששומר מה צויר (צבע/סגנון/פופאפ)
function layerRec(kind, args, sink) {
  const o = { kind, args, popup: null, addTo() { return o; }, bindPopup(p) { o.popup = typeof p === 'function' ? '[fn]' : String(p); return o; }, openPopup() { return o; }, bindTooltip() { return o; }, on() { return o; }, setStyle() { return o; }, getLatLng() { return null; }, remove() { o.removed = true; }, setRadius() { return o; }, setLatLngs() { return o; } };  // שכבה
  sink.push(o);  // נשמר לבדיקה
  return o;  // מוחזר לקוד הנבדק
}

async function main() {
  // ===================== 1. פענוח קואורדינטות במסלול מותאם =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const parse = env.ctx._parseCustomRouteLine;  // הפונקציה הנבדקת
    const S = src('function _parseCustomRouteLine');  // מקור
    const SD = src('function _tryParseDecimalLine');  // מקור הפענוח העשרוני
    const SH = src('function _parseHemisphereToken');  // מקור הפענוח הדחוס
    const SDMS = src('function _tryParseDmsLine');  // מקור DMS
    const cases = [  // [id, kind, input, expected, source, note]
      ['B4-CR-01', 'valid', 'N3127.551 E3359.569 3000', { lat: 31.459183, lng: 33.992817, alt: 3000 }, SH, 'DDM עם אות כיוון וגובה'],
      ['B4-CR-02', 'valid', 'E3359.569 N3127.551', { lat: 31.459183, lng: 33.992817, alt: null }, SH, 'DDM בסדר הפוך — האות קובעת, לא המיקום'],
      ['B4-CR-03', 'valid', 'N3127.551,E3359.569', { lat: 31.459183, lng: 33.992817, alt: null }, SH, 'מופרד בפסיק בלי רווח'],
      ['B4-CR-04', 'valid', 'S3127.551 W03359.569', { lat: -31.459183, lng: -33.992817, alt: null }, SH, 'חצי כדור דרומי/מערבי ו-DDDMM'],
      ['B4-CR-05', 'valid', 'C N35.19 E29.61', { lat: 35.19, lng: 29.61, alt: null }, S, 'תווית מובילה מדולגת; מעלות עשרוניות עם אות'],
      ['B4-CR-06', 'valid', '31°11\'24"N 34°48\'00"E', { lat: 31.19, lng: 34.8, alt: null }, SDMS, 'מעלות-דקות-שניות עם סמלים'],
      ['B4-CR-07', 'valid', '31°11\'24"N 34°48\'00"E 500', { lat: 31.19, lng: 34.8, alt: 500 }, SDMS, 'DMS + גובה'],
      ['B4-CR-08', 'valid', '31.77 135.2', { lat: 31.77, lng: 135.2, alt: null }, SD, 'עשרוני לא עמום: השני >90 ולכן קו אורך'],
      ['B4-CR-09', 'valid', '135.2 31.77 250', { lat: 31.77, lng: 135.2, alt: 250 }, SD, 'עשרוני לא עמום בסדר הפוך + גובה'],
      ['B4-CR-10', 'valid', '-31.5 -150', { lat: -31.5, lng: -150, alt: null }, SD, 'ערכים שליליים'],
      ['B4-CR-11', 'ambiguous', '31.77 35.21', 'UNCLEAR: שני הערכים ≤90. בשאר האפליקציה הסדר LAT LON (ירושלים), אבל בקוד נקבע ב-28/09 שהסדר כאן הוא LON LAT. איזה סדר המשתמש אמור לקבל, והאם צריך להציג אזהרת עמימות?', SD, 'B27'],
      ['B4-CR-12', 'ambiguous', '34.90 29.85', 'UNCLEAR: כמו B4-CR-11 (לפי ההחלטה בקוד: אילת, lng 34.90 lat 29.85)', SD, 'B27'],
      ['B4-CR-13', 'boundary', '90 31.5', 'UNCLEAR: 90 בדיוק נחשב "בטווח קו רוחב" ולכן השורה עמומה; כמו B4-CR-11', SD, 'גבול ±90'],
      ['B4-CR-14', 'boundary', '90.0001 31.5', { lat: 31.5, lng: 90.0001, alt: null }, SD, 'מעט מעל 90 — חייב להיות קו אורך'],
      ['B4-CR-15', 'boundary', '180 31.5', { lat: 31.5, lng: 180, alt: null }, SD, 'קו אורך 180 בדיוק — תקין'],
      ['B4-CR-16', 'boundary', '180.5 31.5', null, SD, 'קו אורך מעל 180 — חסר משמעות, צריך להידחות'],
      ['B4-CR-17', 'invalid', '181 200', null, SD, 'שני הערכים מעל 90'],
      ['B4-CR-18', 'boundary', 'N9000.000 E03400.000', { lat: 90, lng: 34, alt: null }, SH, 'קו רוחב 90 בדיוק (הקוטב) — תקין'],
      ['B4-CR-19', 'boundary', 'N9030.000 E03400.000', null, SH, 'קו רוחב 90.5 — מחוץ לטווח'],
      ['B4-CR-20', 'invalid', 'N3175.000 E03460.000', null, SH, 'דקות 75 ו-60 — לא חוקי ב-DDM (דקות 0–59.999)'],
      ['B4-CR-21', 'boundary', 'N3159.999 E03459.999', { lat: 31.999983, lng: 34.999983, alt: null }, SH, 'דקות 59.999 — הגבול העליון החוקי'],
      ['B4-CR-22', 'invalid', '31°11\'60"N 34°48\'00"E', null, SDMS, 'שניות 60 — לא חוקי'],
      ['B4-CR-23', 'invalid', 'abc', null, S, 'זבל'],
      ['B4-CR-24', 'invalid', 'abc def', null, S, 'זבל בשני טוקנים'],
      ['B4-CR-25', 'invalid', '', null, S, 'ריק'],
      ['B4-CR-26', 'invalid', '    ', null, S, 'רווחים בלבד'],
      ['B4-CR-27', 'invalid', '31.5 34.8 100 200', null, SD, 'ארבעה מספרים'],
      ['B4-CR-28', 'invalid', 'N3127.551 N3200.000', null, SH, 'שני קווי רוחב, אין קו אורך (כפילות)'],
      ['B4-CR-29', 'invalid', 'N3127.551 E3359.569 3000 4000', null, SH, 'שני גבהים'],
      ['B4-CR-30', 'ambiguous', '31 46.2 35 12.6', 'null או lat 31.77/lng 35.21 — אסור קואורדינטה שגויה', S, 'מעלות ודקות בלי סמלים (DM עם רווחים) — פורמט לא נתמך'],
      ['B4-CR-31', 'invalid', 'N31.5 E', null, SH, 'אות כיוון בלי מספר'],
      ['B4-CR-32', 'invalid', 'N123456.7 E03400.000', null, SH, '6 ספרות שלמות — אורך לא מוכר'],
    ];
    for (const [id, kind, input, expected, source, note] of cases) {  // כל מקרה
      const t = { id, process: 'פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine)', category: 'קואורדינטות — פורמט/טווח', kind, input, expected, source, note };  // תיאור
      let actual; try { actual = plain(parse(input)); } catch (e) { actual = 'THROW: ' + e.message; }  // הרצה
      let verdict;  // פסיקה
      if (typeof expected === 'string' && expected.startsWith('UNCLEAR')) verdict = 'unclear';  // משמעות לא ברורה
      else if (id === 'B4-CR-30') verdict = (actual === null || (actual && Math.abs(actual.lat - 31.77) < 1e-3 && Math.abs(actual.lng - 35.21) < 1e-3)) ? 'pass' : 'fail';  // מקרה מיוחד
      else verdict = eq(actual, expected) ? 'pass' : 'fail';  // השוואה
      record(t, actual, verdict);  // רישום
    }
  }

  // ===================== 2. מזג אוויר בלחיצה (fetchWeather) =====================
  async function weatherCase(t, weatherResp, elevResp) {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const ctx = env.ctx;  // ההקשר
    const markers = [];  // סמנים שצוירו
    ctx.L.marker = (...a) => layerRec('marker', a, markers);  // רישום סמן ופופאפ
    let displayed = null;  // ארגומנטים של displayWeatherOnMap
    const realDisplay = ctx.displayWeatherOnMap;  // הפונקציה האמיתית
    ctx.displayWeatherOnMap = function (lat, lon, data, elev) { displayed = { lat, lon, data: plain(data), elev }; return realDisplay.apply(this, arguments); };  // מרגל + קריאה אמיתית
    ctx.fetch = (url) => {  // fetch מדומה — אין רשת
      if (String(url).indexOf('/weather') !== -1) return Promise.resolve({ ok: weatherResp.status === 200, status: weatherResp.status, json: () => Promise.resolve(weatherResp.body) });  // מזג אוויר
      return Promise.resolve({ ok: true, status: 200, json: () => Promise.resolve(elevResp) });  // גובה
    };
    ctx.fetchWeather(31.7683, 35.2137);  // הקריאה הנבדקת
    for (let i = 0; i < 6; i++) await tick();  // סיום כל השרשרת
    const popup = markers.length ? markers[0].popup : null;  // תוכן הפופאפ
    const tempLine = popup ? (popup.match(/טמפרטורה:<\/strong>\s*([^<]*)/) || [])[1] : null;  // שורת הטמפרטורה
    const weatherLine = popup ? (popup.match(/מזג אוויר:<\/strong>\s*([^<]*)/) || [])[1] : null;  // שורת התיאור
    return { displayed: !!displayed, alerts: env.alerts.slice(), tempLine: tempLine && tempLine.trim(), weatherLine: weatherLine && weatherLine.trim() };  // מה שנצפה
  }
  {
    const S = src('if (!data.weather || !data.temperature)');  // B1
    const base = { process: 'שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap)', category: 'טמפרטורה/תצוגת מזג אוויר' };  // משותף
    const elev = { results: [{ elevation: 754 }] };  // גובה מדומה
    const wc = [  // [id, kind, input, response, expectedFn-desc, check]
      ['B4-WX-01', 'valid', { temperature: 25.3, weather: 'בהיר' }, 200, 'פופאפ מוצג, טמפרטורה "25.3°C", בלי alert', (a) => a.displayed && a.tempLine === '25.3°C' && a.alerts.length === 0],
      ['B4-WX-02', 'boundary', { temperature: 0, weather: 'שלג' }, 200, 'פופאפ מוצג, טמפרטורה "0°C", בלי alert (0°C היא טמפרטורה אמיתית)', (a) => a.displayed && a.tempLine === '0°C' && a.alerts.length === 0],
      ['B4-WX-03', 'boundary', { temperature: -0.5, weather: 'כפור' }, 200, 'פופאפ מוצג, "-0.5°C"', (a) => a.displayed && a.tempLine === '-0.5°C' && a.alerts.length === 0],
      ['B4-WX-04', 'boundary', { temperature: 0.1, weather: 'קר' }, 200, 'פופאפ מוצג, "0.1°C"', (a) => a.displayed && a.tempLine === '0.1°C' && a.alerts.length === 0],
      ['B4-WX-05', 'invalid', { weather: 'בהיר' }, 200, 'בלי טמפרטורה: מוצג עם "לא זמין" בשדה הטמפרטורה (displayWeatherOnMap תומך בזה), או הודעה ברורה', (a) => (a.displayed && a.tempLine === 'לא זמין') || (!a.displayed && a.alerts.length === 1)],
      ['B4-WX-06', 'invalid', { temperature: 20, weather: '' }, 200, 'תיאור ריק אבל יש טמפרטורה: פופאפ מוצג עם "20°C" ותיאור "לא זמין"', (a) => a.displayed && a.tempLine === '20°C' && a.weatherLine === 'לא זמין'],
      ['B4-WX-07', 'invalid', { error: 'quota', reason: 'daily limit' }, 429, 'הודעה שמסבירה שמכסת ה-API נוצלה (כמו בשכבות הגבהים/הטמפרטורה)', (a) => !a.displayed && a.alerts.length === 1 && a.alerts[0].indexOf('מכסת') !== -1],
      ['B4-WX-08', 'invalid', { error: 'server' }, 500, 'alert שגיאה, בלי פופאפ', (a) => !a.displayed && a.alerts.length === 1],
    ];
    for (const [id, kind, body, status, expected, check] of wc) {  // כל מקרה
      const t = Object.assign({ id, kind, input: { status, body }, expected, source: S, note: '' }, base);  // תיאור
      let a; try { a = await weatherCase(t, { status, body }, elev); } catch (e) { a = { error: e.message }; }  // הרצה
      const v = a.error ? 'fail' : (check(a) ? 'pass' : 'fail');  // פסיקה
      let note = '';  // הערה
      if (id === 'B4-WX-02' && v === 'fail') note = 'B1: הבדיקה !data.temperature מתייחסת ל-0 כ"אין נתונים"';  // סיבה
      if (id === 'B4-WX-06' && v === 'fail') note = 'אותו תנאי: !data.weather חוסם גם כשיש טמפרטורה, למרות ש-displayWeatherOnMap יודע להציג "לא זמין"';  // סיבה
      if (id === 'B4-WX-07' && v === 'fail') note = 'fetchWeather זורק "HTTP 429" גולמי; הטיפול ב-429 קיים רק ב-' + src("if (r.status === 429)") + ' (שכבות)';  // סיבה
      record(t, a, v, note);  // רישום
    }
  }

  // ===================== 3. בליסטי: החלפת יחידות מילים ↔ מעלות =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const ctrl = env.controls.find((o) => o.onAdd && o.onAdd.toString().indexOf('יחידות קלט') !== -1);  // בקרת הכלי הבליסטי
    let root = null, err = null;  // שורש הפאנל
    try { root = ctrl.onAdd.call({ options: {} }, env.ctx.map); } catch (e) { err = e.message; }  // בניית הפאנל
    const labels = root ? h.findAll(root, (x) => x.tagName === 'LABEL') : [];  // כל השדות
    const field = (txt, nth) => { const l = labels.filter((x) => x.children[0] && x.children[0].textContent === txt)[nth || 0]; return l ? l.children.find((c) => c.tagName === 'INPUT' || c.tagName === 'SELECT') : null; };  // שדה לפי תווית
    const unitSel = field('יחידות קלט');  // בורר היחידות
    const az = field('אזימוט ירי');  // אזימוט (טאב מסלול בודד)
    const qe = field('הגבהה קבועה');  // הגבהה קבועה
    const S = src("var unitSel = _mkSelect('יחידות קלט'");  // מקור
    const base = { process: 'כלי בליסטי — החלפת "יחידות קלט"', category: 'המרת יחידות זווית (מיל NATO 6400 ↔ מעלות)', source: S };  // משותף
    const snap = () => ({ unit: unitSel && unitSel.value, az: az && az.value, azMax: az && az.max, qe: qe && qe.value, qeMax: qe && qe.max });  // מצב השדות
    if (!unitSel || !az) {  // לא נמצאו השדות
      record(Object.assign({ id: 'B4-BU-01', kind: 'valid', input: 'onAdd', expected: 'הפאנל נבנה' }, base), err || 'fields not found', 'not_run', 'לא ניתן לבנות את הפאנל בסביבת Node');  // לא רץ
    } else {
      const before = snap();  // ברירת המחדל
      record(Object.assign({ id: 'B4-BU-01', kind: 'valid', input: 'מצב התחלתי', expected: { unit: 'mils', az: '600', azMax: 6400 } }, base), before, (before.unit === 'mils' && before.az === '600' && Number(before.azMax) === 6400) ? 'pass' : 'fail');  // בסיס
      unitSel.value = 'deg'; unitSel.dispatch('change');  // החלפה למעלות (כמו המשתמש)
      const afterDeg = snap();  // אחרי ההחלפה
      record(Object.assign({ id: 'B4-BU-02', kind: 'boundary', input: 'אזימוט 600 מיל, הגבהה קבועה 450 מיל → בחירת "מעלות"', expected: { az: '33.75', azMax: 360, qe: '25.3125' }, note: 'B4: 600×360/6400=33.75°, 450 מיל=25.3125°' }, base), afterDeg,
        (Math.abs(Number(afterDeg.az) - 33.75) < 0.01 && Number(afterDeg.azMax) === 360 && Math.abs(Number(afterDeg.qe) - 25.3125) < 0.01) ? 'pass' : 'fail',
        'B4: אין מאזין change שממיר ערכים או מעדכן min/max (רק _attachSelectUndo). הערך 600 נשלח לשרת כ-600°');  // פסיקה
      az.value = '360'; unitSel.value = 'mils'; unitSel.dispatch('change');  // 360° → חזרה למילים
      const afterMils = snap();  // אחרי ההחלפה חזרה
      record(Object.assign({ id: 'B4-BU-03', kind: 'boundary', input: 'אזימוט 360° → בחירת "מילים"', expected: { az: '6400' } }, base), afterMils, Number(afterMils.az) === 6400 ? 'pass' : 'fail', 'B4');  // פסיקה
    }
  }

  // ===================== 4. רשימת חישובים: סטטוס → תווית =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const listEl = new h.FakeEl('div');  // מיכל הרשימה
    const S = src('function _jrRow');  // מקור
    const cases = [  // [id, kind, status, expected, check]
      ['B4-JS-01', 'valid', 'starting', 'שעון חול ⏳ (רץ), כפתור ביטול גלוי', (st, rn) => st.startsWith('⏳') && rn.row.stop.style.display === ''],
      ['B4-JS-02', 'valid', 'running', '⏳ + התקדמות', (st) => st.startsWith('⏳')],
      ['B4-JS-03', 'valid', 'done', '✅', (st) => st === '✅'],
      ['B4-JS-04', 'valid', 'error', '⚠️ שגיאה', (st) => st === '⚠️ שגיאה'],
      ['B4-JS-05', 'valid', 'cancelled', 'בוטל', (st) => st === 'בוטל'],
      ['B4-JS-06', 'invalid', 'queued', 'סטטוס לא מוכר לא יוצג כ"בוטל" (למשל "?" או הטקסט הגולמי)', (st) => st !== 'בוטל'],
      ['B4-JS-07', 'invalid', undefined, 'סטטוס חסר לא יוצג כ"בוטל"', (st) => st !== 'בוטל'],
      ['B4-JS-08', 'ambiguous', 'RUNNING', 'UNCLEAR: האם השרת עשוי להחזיר סטטוס באותיות גדולות? אם כן — צריך להיחשב "רץ"', null],
    ];
    for (const [id, kind, status, expected, check] of cases) {  // כל מקרה
      const rn = { label: 'חישוב ' + id, status, prog: '40%', note: '', show: true, undone: false, row: null, layer: {} };  // רשומת חישוב
      let st; try { env.ctx._jrRow(listEl, rn, { cancel() {}, remove() {} }); st = rn.row.st.textContent; } catch (e) { st = 'THROW: ' + e.message; }  // הרצה
      const verdict = check ? (check(st, rn) ? 'pass' : 'fail') : 'unclear';  // פסיקה
      record({ id, process: 'רשימת חישובים ברקע (_jrRow)', category: 'סטטוס חישוב → תווית', kind, input: { status: status === undefined ? '(undefined)' : status }, expected, source: S }, st, verdict,
        (verdict === 'fail') ? 'כל סטטוס שאינו running/starting/done/error מוצג "בוטל" (סתירה 4 בניתוח)' : '');  // רישום
    }
  }

  // ===================== 5. צבעים: LOS / הערכת מסלול / מעקב / דופלר / מאזור לאזור =====================
  const GREEN = '#00cc44', RED = '#ff3300', ORANGE = '#ff9500', GRAY = '#6c7086';  // קבועי צבע
  {  // 5א. קו ראייה
    const env = h.loadMap(HTML);  // סביבה טרייה
    const drawn = [];  // קטעים
    env.ctx.L.polyline = (pts, o) => layerRec('polyline', [plain(pts), o], drawn);  // מרגל
    const S = src('function _drawLosOnMap');  // מקור
    const run = (vis) => { drawn.length = 0; const s = { lineLayers: [], data: { points: vis.map((v, i) => ({ lat: 31 + i * 0.01, lon: 35, visible: v })) } }; env.ctx._drawLosOnMap(s); return drawn.map((d) => d.args[1].color); };  // הרצה
    const c1 = run([true, true, false, false, true]);  // רצף מעורב
    record({ id: 'B4-CL-01', process: 'קו ראייה — צביעה על המפה (_drawLosOnMap)', category: 'LOS גלוי/חסום', kind: 'valid', input: 'visible=[T,T,F,F,T]', expected: [GREEN, RED, GREEN], source: S }, c1, eq(c1, [GREEN, RED, GREEN]) ? 'pass' : 'fail');  // רישום
    const c2 = run([true, null, null, true]);  // נקודות בלי נתוני גובה
    record({ id: 'B4-CL-02', process: 'קו ראייה — צביעה על המפה (_drawLosOnMap)', category: 'LOS גלוי/חסום', kind: 'ambiguous', input: 'visible=[T,null,null,T] (שטח בלי נתוני גובה)', expected: 'הקטע הלא ידוע מסומן בנפרד ("לא ידוע"), לא ירוק ולא אדום (D-M7)', source: S }, c2,
      (c2.indexOf(RED) === -1 && c2.every((c) => c === GREEN) === false) ? 'pass' : 'fail', 'D-M7: null נחשב falsy ומצויר אדום (חסום)');  // רישום
    const c3 = run([false]);  // נקודה אחת
    record({ id: 'B4-CL-03', process: 'קו ראייה — צביעה על המפה (_drawLosOnMap)', category: 'LOS גלוי/חסום', kind: 'boundary', input: 'נקודה אחת בלבד', expected: 'לא מצויר קו (צריך לפחות 2 נקודות)', source: S }, c3, c3.length === 0 ? 'pass' : 'fail');  // רישום
  }
  {  // 5ב. הערכת מסלול (דופלר)
    const env = h.loadMap(HTML);  // סביבה טרייה
    const drawn = [];  // קטעים
    env.ctx.L.polyline = (pts, o) => layerRec('polyline', [plain(pts), o], drawn);  // מרגל
    env.ctx.L.circleMarker = (p, o) => layerRec('circle', [plain(p), o], drawn);  // מרגל
    const S = src('function _drawRouteEvalRun');  // מקור
    const statuses = [['detected', 'ok'], ['doppler_blind', 'doppler'], ['blocked', 'terrain'], ['out_of_range', 'out_of_range'], ['weird_new', 'x'], ['blocked', 'no_elevation_data'], ['detected', 'no_elevation_data']];  // סטטוס+סיבה לכל נקודה (הראשונה רק התחלה)
    const pts = [{ lat: 31, lng: 35, status: 'detected', reason: 'ok', dist_km: 1 }].concat(statuses.map((s, i) => ({ lat: 31 + (i + 1) * 0.01, lng: 35, status: s[0], reason: s[1], dist_km: 2 + i })));  // הנקודות
    let err = null; try { env.ctx._drawRouteEvalRun({ layer: { clearLayers() {} }, routeSrc: 'custom', label: 'x' }, { points: pts }); } catch (e) { err = e.message; }  // הרצה
    const segs = drawn.filter((d) => d.kind === 'polyline');  // הקטעים
    const exp = [GREEN, ORANGE, RED, GRAY, GRAY];  // צפוי ל-5 הראשונים
    const act = segs.slice(0, 5).map((d) => d.args[1].color);  // בפועל
    record({ id: 'B4-CL-04', process: 'הערכת מסלול מול מכ"ם (_drawRouteEvalRun)', category: 'סטטוס נקודה → צבע', kind: 'valid', input: 'detected/doppler_blind/blocked/out_of_range/סטטוס לא מוכר', expected: exp, source: S }, { colors: act, err }, eq(act, exp) ? 'pass' : 'fail', 'סטטוס לא מוכר → אפור, כמו מחוץ לטווח');  // רישום
    const seg6 = segs[5], seg7 = segs[6];  // נקודות בלי נתוני גובה
    record({ id: 'B4-CL-05', process: 'הערכת מסלול מול מכ"ם (_drawRouteEvalRun)', category: 'שטח בלי נתוני גובה (D-M7)', kind: 'ambiguous', input: "status='blocked', reason='no_elevation_data'", expected: 'צבע/סימון "לא ידוע" נפרד, לא אדום-חסום (D-M7)', source: S },
      { color: seg6 && seg6.args[1].color, popup: seg6 && seg6.popup && seg6.popup.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim() }, (seg6 && seg6.args[1].color !== RED) ? 'pass' : 'fail', 'D-M7: הצבע נגזר רק מ-status, ולכן אדום; רק הפופאפ אומר "נתוני גובה חסרים"');  // רישום
    record({ id: 'B4-CL-06', process: 'הערכת מסלול מול מכ"ם (_drawRouteEvalRun)', category: 'שטח בלי נתוני גובה (D-M7)', kind: 'ambiguous', input: "status='detected', reason='no_elevation_data'", expected: 'סימון "לא ידוע", לא ירוק-מזוהה (D-M7)', source: S },
      { color: seg7 && seg7.args[1].color }, (seg7 && seg7.args[1].color !== GREEN) ? 'pass' : 'fail', 'D-M7: הצבע נגזר רק מ-status (בדיקה בצד הלקוח בלבד; האם השרת שולח שילוב כזה — תחום B אחר)');  // רישום
  }
  {  // 5ג. בדיקת מעקב: _RADAR_TRACK_COLORS[p.track_state || p.status]
    const env = h.loadMap(HTML);  // סביבה טרייה
    const C = env.ctx._RADAR_TRACK_COLORS;  // הטבלה
    const S = src('var _RADAR_TRACK_COLORS');  // מקור
    const colorOf = (p) => C[p.track_state || p.status] || GRAY;  // אותו ביטוי כמו ב-MAP.py (שורות השימוש)
    const t1 = { tracked: colorOf({ status: 'detected', track_state: 'tracked' }), detected: colorOf({ status: 'detected', track_state: null }) };  // שני מצבים
    record({ id: 'B4-CL-07', process: 'בדיקת מעקב מכ"ם — צבע נקודה', category: 'במעקב מול מזוהה בלבד', kind: 'ambiguous', input: "track_state='tracked' מול status='detected' בלי track_state", expected: 'שני צבעים שונים (במעקב ≠ רק זוהה)', source: S }, t1, t1.tracked !== t1.detected ? 'pass' : 'fail', 'B24: tracked ו-detected שניהם #00cc44');  // רישום
    const t2 = { coasting: colorOf({ status: 'detected', track_state: 'coasting' }), untracked: colorOf({ status: 'detected', track_state: 'detected_untracked' }), blocked: colorOf({ status: 'blocked' }), unknown: colorOf({ status: 'mystery' }) };  // שאר המצבים
    const e2 = { coasting: '#86efac', untracked: '#3b82f6', blocked: RED, unknown: GRAY };  // צפוי
    record({ id: 'B4-CL-08', process: 'בדיקת מעקב מכ"ם — צבע נקודה', category: 'מצב מעקב → צבע', kind: 'valid', input: 'coasting / detected_untracked / blocked / סטטוס לא מוכר', expected: e2, source: S }, t2, eq(t2, e2) ? 'pass' : 'fail');  // רישום
    const R = env.ctx._RADAR_TRACK_REASONS;  // טקסטי סיבה
    const routeReasonSrc = src("radar_range: 'מעבר לטווח המכ");  // הטקסט בהערכת מסלול
    const t3 = { track_radar_range: R.radar_range, track_out_of_range: R.out_of_range };  // הטקסטים בבדיקת המעקב
    record({ id: 'B4-CL-09', process: 'בדיקת מעקב מול הערכת מסלול — טקסט סיבה', category: 'עקביות תוויות סיבה', kind: 'ambiguous', input: 'radar_range, out_of_range', expected: 'אותה סיבה → אותו טקסט בשני הכלים ("מעבר לטווח המכ"ם (משוואת מכ"ם/ריבוד)", "מחוץ לטווח המכ"ם כלל")', source: S + ' מול ' + routeReasonSrc }, t3,
      (t3.track_radar_range === 'מעבר לטווח המכ"ם (משוואת מכ"ם/ריבוד)' && t3.track_out_of_range === 'מחוץ לטווח המכ"ם כלל') ? 'pass' : 'fail', 'B25');  // רישום
  }
  {  // 5ד. סריקת דופלר
    const env = h.loadMap(HTML);  // סביבה טרייה
    const drawn = [];  // קטעים
    env.ctx.L.polyline = (pts, o) => layerRec('polyline', [null, o], drawn);  // מרגל (הנקודות לא נחוצות)
    env.ctx.L.polygon = (pts, o) => layerRec('polygon', [null, o], drawn);  // רקע
    env.ctx.L.circleMarker = (p, o) => layerRec('circle', [null, o], drawn);  // נקודת הצופה
    env.ctx.L.latLng = (a, b) => ({ lat: a, lng: b, distanceTo: () => 99999 });  // נקודה פשוטה
    const S = src('function _drawRadarScanRun');  // מקור
    const rays = [  // שלוש קרניים: מזוהה, עיוור לדופלר, מזוהה-חלקית-ונחסם
      { bearing_deg: 0, radar_lat: 31.1, radar_lon: 35, doppler_ok: true, blocked: false },
      { bearing_deg: 90, radar_lat: 31, radar_lon: 35.1, doppler_ok: false, blocked: false },
      { bearing_deg: 180, radar_lat: 30.95, radar_lon: 35, doppler_ok: true, blocked: true },
    ];
    let err = null; try { env.ctx._drawRadarScanRun({ layer: { clearLayers() {} }, label: 'x' }, { rays, span_deg: 360, observer_lat: 31, observer_lon: 35, range_km: 20, min_range_km: 0 }); } catch (e) { err = e.message; }  // הרצה
    const lines = drawn.filter((d) => d.kind === 'polyline').map((d) => d.args[1].color);  // צבעי הקטעים
    record({ id: 'B4-CL-10', process: 'סריקת מכ"ם דופלר (_drawRadarScanRun)', category: 'קרן → צבע', kind: 'valid', input: 'קרן מזוהה / עיוורת לדופלר / מזוהה ואז חסומה', expected: [GREEN, ORANGE, GREEN, RED], source: S }, { colors: lines, err }, eq(lines, [GREEN, ORANGE, GREEN, RED]) ? 'pass' : 'fail');  // רישום
  }
  {  // 5ה. מאזור לאזור: קוד מצב → מפתח
    const env = h.loadMap(HTML);  // סביבה טרייה
    const S = src('function _afCodeKey');  // מקור
    env.ctx._af.cur = { vis: { track_mode: 'detection' } };  // מצב "גילוי לכל נקודה" (_af.vis הוא getter לחישוב הנבחר _af.cur)
    const det = [0, 1, 2, 3, 4, 5].map((c) => env.ctx._afCodeKey(c));  // מיפוי
    record({ id: 'B4-CL-11', process: 'מאזור לאזור — בדיקה מלאה (_afCodeKey)', category: 'קוד מצב → מפתח צבע', kind: 'valid', input: 'קודים 0–5, מצב detection', expected: ['out_of_range', 'blocked', 'doppler_blind', 'detected', 'coasting', 'tracked'], source: S }, det, eq(det, ['out_of_range', 'blocked', 'doppler_blind', 'detected', 'coasting', 'tracked']) ? 'pass' : 'fail');  // רישום
    env.ctx._af.cur = { vis: { track_mode: 'track' } };  // מצב מעקב
    const k3 = env.ctx._afCodeKey(3);  // קוד 3 במצב מעקב
    record({ id: 'B4-CL-12', process: 'מאזור לאזור — בדיקה מלאה (_afCodeKey)', category: 'קוד מצב → מפתח צבע', kind: 'valid', input: 'קוד 3 במצב track', expected: 'detected_untracked', source: S }, k3, k3 === 'detected_untracked' ? 'pass' : 'fail');  // רישום
    const unk = [6, -1, null].map((c) => env.ctx._afCodeKey(c));  // קודים לא מוכרים
    record({ id: 'B4-CL-13', process: 'מאזור לאזור — בדיקה מלאה (_afCodeKey)', category: 'קוד מצב → מפתח צבע', kind: 'invalid', input: 'קודים 6, -1, null', expected: 'סימון "לא ידוע" נפרד (לא "מחוץ לטווח", שהוא מצב פיזיקלי מוגדר)', source: S }, unk, unk.every((k) => k !== 'out_of_range') ? 'pass' : 'fail', 'קוד לא מוכר נבלע כ-out_of_range, ונספר כ"לא נצפה"');  // רישום
  }

  // ===================== 6. NOTAM: צבע לאזור עם כמה קטגוריות =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const ctx = env.ctx;  // ההקשר
    const shapes = [];  // צורות שצוירו
    ctx.L.circle = (c, o) => layerRec('circle', [plain(c), plain(o)], shapes);  // מרגל מעגל
    ctx.L.polygon = (p, o) => layerRec('polygon', [null, plain(o)], shapes);  // מרגל פוליגון
    ctx.L.featureGroup = () => ({ addTo() { return this; }, getBounds() { return {}; } });  // קבוצה
    const cats = ctx.NOTAM_CATEGORIES.map((c) => c.id);  // הסדר האמיתי מ-notam_categories.py
    const col = (id) => ctx.NOTAM_CATEGORIES.find((c) => c.id === id).color;  // צבע לפי id
    const S = src('var primaryCat = NOTAM_CATEGORIES.filter');  // מקור
    const zone = (id, categories, source) => ({ id, icao: 'LLLL', text: 'T', categories, geometry: source === 'poly' ? { type: 'polygon', points: [[31, 35], [31.1, 35], [31.1, 35.1]], source: 'text' } : { type: 'circle', center: [31, 35], radius_m: 5000, source: source || 'text' } });  // אזור
    const draw = (zones, active) => { shapes.length = 0; ctx.uasNotamZones = zones; ctx.activeNotamCategories = new Set(active); ctx._redrawNotamLayer(); return shapes.map((s) => ({ kind: s.kind, color: s.args[1].color, fillOpacity: s.args[1].fillOpacity, dash: s.args[1].dashArray })); };  // ציור
    const A = cats[0], B = cats[2], Cc = cats[5];  // שלוש קטגוריות בסדר הרשימה
    const base = { process: 'שכבת NOTAM (_redrawNotamLayer)', category: 'NOTAM — צבע לאזור רב-קטגורי' };  // משותף
    let r = draw([zone('Z1', [Cc, A])], [A, Cc]);  // שתיהן מסומנות, הסדר באזור הפוך
    record(Object.assign({ id: 'B4-NT-01', kind: 'valid', input: { zoneCats: [Cc, A], active: [A, Cc] }, expected: col(A), source: S, note: 'הצבע = הקטגוריה הראשונה בסדר הרשימה שמסומנת, לא בסדר האזור' }, base), r, (r.length === 1 && r[0].color === col(A)) ? 'pass' : 'fail');  // רישום
    r = draw([zone('Z2', [A, Cc])], [Cc]);  // רק השנייה מסומנת
    record(Object.assign({ id: 'B4-NT-02', kind: 'valid', input: { zoneCats: [A, Cc], active: [Cc] }, expected: col(Cc), source: S, note: 'קטגוריה לא מסומנת לא קובעת צבע' }, base), r, (r.length === 1 && r[0].color === col(Cc)) ? 'pass' : 'fail');  // רישום
    r = draw([zone('Z3', [B])], [A]);  // אזור שלא תואם
    record(Object.assign({ id: 'B4-NT-03', kind: 'boundary', input: { zoneCats: [B], active: [A] }, expected: 'האזור לא מצויר', source: S }, base), r, r.length === 0 ? 'pass' : 'fail');  // רישום
    r = draw([zone('Z4', ['unknown_cat', B])], [B]);  // קטגוריה לא מוכרת לצד מוכרת
    record(Object.assign({ id: 'B4-NT-04', kind: 'invalid', input: { zoneCats: ['unknown_cat', B], active: [B] }, expected: col(B), source: S }, base), r, (r.length === 1 && r[0].color === col(B)) ? 'pass' : 'fail');  // רישום
    r = draw([zone('Z5', [])], [A]);  // אזור בלי קטגוריות
    record(Object.assign({ id: 'B4-NT-05', kind: 'invalid', input: { zoneCats: [], active: [A] }, expected: 'האזור לא מצויר בשכבה מסוננת (וצריך להיספר בנפרד כ"לא סווג" — D-M8, בצד השרת)', source: S }, base), r, r.length === 0 ? 'pass' : 'fail', 'הספירה של לא-מסווגים נבדקת בתחום השרת/אלגוריתמים, לא כאן');  // רישום
    r = draw([zone('Z6', [A], 'q_line_approx')], [A]);  // גיאומטריה מקורבת
    record(Object.assign({ id: 'B4-NT-06', kind: 'valid', input: { geometrySource: 'q_line_approx' }, expected: { dash: '9,6', fillOpacity: 0.22 }, source: src("var isApprox = z.geometry.source === 'q_line_approx'") }, base), r, (r.length === 1 && r[0].dash === '9,6' && r[0].fillOpacity === 0.22) ? 'pass' : 'fail');  // רישום
    r = draw([zone('Z7', [A, B, Cc], 'poly')], cats);  // כל הקטגוריות מסומנות
    record(Object.assign({ id: 'B4-NT-07', kind: 'boundary', input: { zoneCats: [A, B, Cc], active: 'כל 7' }, expected: col(A), source: S }, base), r, (r.length === 1 && r[0].color === col(A) && r[0].dash == null && r[0].fillOpacity === 0.4) ? 'pass' : 'fail');  // רישום
    const colorsSet = new Set(ctx.NOTAM_CATEGORIES.map((c) => c.color));  // ייחודיות צבעים
    record(Object.assign({ id: 'B4-NT-08', kind: 'ambiguous', input: 'צבעי 7 הקטגוריות', expected: '7 צבעים שונים (אחרת אי אפשר להבחין בין קטגוריות)', source: 'notam_categories.py' }, base), plain(ctx.NOTAM_CATEGORIES.map((c) => [c.id, c.color])), colorsSet.size === ctx.NOTAM_CATEGORIES.length ? 'pass' : 'fail');  // רישום
  }

  // ===================== 7. מכ"מים מוצבים: שורת מצב סוג =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const ctx = env.ctx;  // ההקשר
    ctx._rtLib = [{ name: 'LibRadar', file: 'lib1.json', params: {}, notes: null }];  // ספרייה
    ctx._rtMyProfiles = [{ name: 'Mine', params: {} }];  // סוגים שלי
    const S = src('function _rsStatusText');  // מקור
    const st = (site) => { ctx._rs.sites = site ? [site] : []; ctx._rs.active = site ? site.name : ''; return plain(ctx._rsStatusText()); };  // הרצה
    const base = { process: 'מכ"מים מוצבים — שורת מצב (_rsStatusText)', category: 'מצב סוג מכ"ם' };  // משותף
    let a = st(null);  // ידני
    record(Object.assign({ id: 'B4-RS-01', kind: 'valid', input: 'אין מכ"ם פעיל', expected: { textStartsWith: 'ידני', color: '#555' }, source: S }, base), a, (a.text.startsWith('ידני') && a.color === '#555') ? 'pass' : 'fail');  // רישום
    a = st({ name: 'S1', params: { type_key: 'lib:lib1.json', lat: 31.5, lon: 34.8 } });  // ספרייה
    record(Object.assign({ id: 'B4-RS-02', kind: 'valid', input: 'סוג מהספרייה', expected: '🔒 ... (ספרייה, נעול), ירוק', source: S }, base), a, (a.text.startsWith('🔒 ') && a.text.indexOf('(ספרייה, נעול)') !== -1 && a.color === '#15803d') ? 'pass' : 'fail');  // רישום
    a = st({ name: 'S2', params: { type_key: 'my:Mine', lat: 31.5, lon: 34.8 } });  // שלי
    record(Object.assign({ id: 'B4-RS-03', kind: 'valid', input: 'סוג שלי', expected: '✎ ... (שלי, ניתן לעריכה), ירוק', source: S }, base), a, (a.text.startsWith('✎ ') && a.text.indexOf('(שלי, ניתן לעריכה)') !== -1 && a.color === '#15803d') ? 'pass' : 'fail');  // רישום
    a = st({ name: 'S3', params: { type_key: 'my:Deleted', type_name: 'Deleted', lat: 31.5, lon: 34.8 } });  // סוג שנמחק
    record(Object.assign({ id: 'B4-RS-04', kind: 'invalid', input: 'סוג שנמחק (my:Deleted)', expected: '"(סוג חסר!)" באדום, בלי סמל ✎ של "שלי, ניתן לעריכה"', source: S }, base), a, (a.text.indexOf('(סוג חסר!)') !== -1 && a.color === '#b91c1c' && !a.text.startsWith('✎')) ? 'pass' : 'fail', 'הסמל נקבע רק לפי t.lib; לסוג חסר מוצג ✎ למרות שאין מה לערוך');  // רישום
    a = st({ name: 'S4', params: { type_key: 'lib:gone.json', lat: 31.5, lon: 34.8 } });  // קובץ ספרייה שהוסר
    record(Object.assign({ id: 'B4-RS-05', kind: 'invalid', input: 'מפתח ספרייה שהקובץ שלו לא קיים', expected: '"(סוג חסר!)" באדום', source: S }, base), a, (a.text.indexOf('(סוג חסר!)') !== -1 && a.color === '#b91c1c') ? 'pass' : 'fail');  // רישום
    a = st({ name: 'S5', params: { type_key: null, lat: null, lon: null } });  // בלי סוג ובלי מיקום
    record(Object.assign({ id: 'B4-RS-06', kind: 'invalid', input: 'בלי type_key ובלי מיקום', expected: '"(סוג חסר!)" + "לא הוצב"', source: S }, base), a, (a.text.indexOf('(סוג חסר!)') !== -1 && a.text.indexOf('לא הוצב') !== -1) ? 'pass' : 'fail');  // רישום
    a = st({ name: 'S6', params: { type_key: 'my:Mine', lat: 0, lon: 0 } });  // מיקום 0,0
    record(Object.assign({ id: 'B4-RS-07', kind: 'boundary', input: 'מיקום lat=0, lon=0', expected: 'מוצג "0.0000, 0.0000" (0 הוא מיקום, לא "לא הוצב")', source: S }, base), a, a.text.indexOf('0.0000, 0.0000') !== -1 ? 'pass' : 'fail');  // רישום
  }

  // ===================== 8. איפוס מפה (resetMapState) =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const ctx = env.ctx;  // ההקשר
    const called = new Set();  // אילו פונקציות נקראו (כולל בעקיפין)
    const names = Object.getOwnPropertyNames(ctx).filter((n) => typeof ctx[n] === 'function' && /^_?(clear|_clear|toggle)|Clear|Remove|_rtRemoveRun|_afRemoveRun/.test(n) && n !== 'clearTimeout' && n !== 'clearInterval');  // פונקציות ניקוי
    names.forEach((n) => { const orig = ctx[n]; ctx[n] = function () { called.add(n); try { return orig.apply(this, arguments); } catch (e) { called.add(n + ':THROW'); } }; });  // עטיפה שקוראת למקור
    const removed = [];  // שכבות שהוסרו מהמפה
    ctx.map.removeLayer = (l) => { removed.push(l && l.tag); };  // מרגל
    ctx.map.hasLayer = () => true;  // כל שכבה "על המפה"
    const fake = (tag) => ({ tag, remove() { removed.push(tag); }, clearLayers() { removed.push(tag + ':clear'); }, addTo() { return this; } });  // שכבה מזויפת
    ctx.ballisticsPathLn = fake('ballisticsPath');  // תוצאה בליסטית קיימת
    ctx._undoStack.push({ label: 'x', restore() {} });  // פעולה במחסנית
    ctx._rs.siteLayer = fake('radarSites');  // שכבת המכ"מים המוצבים
    const undoBefore = ctx._undoStack.length;  // לפני
    let err = null; try { ctx.resetMapState(); } catch (e) { err = e.message; }  // ההרצה
    const S = src('function resetMapState');  // מקור
    const base = { process: 'איפוס מפה (resetMapState ← כפתור "איפוס" ב-main.py)', category: 'מה האיפוס מנקה' };  // משותף
    const has = (n) => called.has(n);  // נקרא?
    const covered = { flight: has('clearFlightRoute'), routeEval: has('_clearRouteEvaluation'), notam: has('clearAllNotamCategories'), coord: has('clearUasCoordZonesLayer'), ctr: has('clearAirportCtrLayer'), temp: has('clearTempHeatmap'), ruler: has('clearRuler'), los: has('clearLosMap'), radial: has('clearRadialLosResult'), doppler: has('clearRadarDopplerResult'), customRoute: has('_clearCustomRoute'), elevation: has('clearElevationLayer') };  // השכבות הבסיסיות
    record(Object.assign({ id: 'B4-RST-01', kind: 'valid', input: 'איפוס מפה', expected: 'כל השכבות הבסיסיות מנוקות (טיסה, הערכת מסלול, NOTAM, תיאום, CTR, טמפרטורה, סרגל, LOS, רדיוס ראייה, דופלר, מסלול מותאם, גבהים)', source: S }, base), { covered, err }, Object.values(covered).every(Boolean) ? 'pass' : 'fail');  // רישום
    const tools = { ballistics: has('_ballisticsClearResult') || removed.indexOf('ballisticsPath') !== -1, trackCheck: has('_clearRadarTrack'), placement: has('_rtPlacementClear'), areaFire: has('_afRemoveRun') };  // כלים מתקדמים
    record(Object.assign({ id: 'B4-RST-02', kind: 'valid', input: 'איפוס מפה כשיש תוצאה בליסטית, בדיקת מעקב, הצבת מכ"מים ומאזור-לאזור', expected: 'גם תוצאות הכלים האלה מוסרות מהמפה ("איפוס" = מפה נקייה)', source: S }, base), tools, Object.values(tools).every(Boolean) ? 'pass' : 'fail', 'B18: resetMapState לא קורא ל-_ballisticsClearResult, _clearRadarTrack, _rtPlacementClear ולא מסיר חישובי מאזור-לאזור');  // רישום
    record(Object.assign({ id: 'B4-RST-03', kind: 'ambiguous', input: 'איפוס מפה כשיש מכ"מים מוצבים', expected: 'UNCLEAR: האם איפוס מפה אמור להסתיר את המכ"מים המוצבים (הגדרות שמורות, לא תוצאה)?', source: S }, base), { radarSitesLayerCleared: removed.indexOf('radarSites') !== -1 || removed.indexOf('radarSites:clear') !== -1 }, 'unclear');  // רישום
    record(Object.assign({ id: 'B4-RST-04', kind: 'ambiguous', input: 'איפוס מפה כשיש פעולות במחסנית Undo', expected: 'UNCLEAR: האם Ctrl+Z אחרי איפוס אמור להחזיר מצב קודם, או שהמחסנית צריכה להתרוקן?', source: S }, base), { undoBefore, undoAfter: ctx._undoStack.length }, 'unclear', 'כיום המחסנית לא מתרוקנת — Undo אחרי איפוס משחזר פעולות על שכבות שכבר נמחקו');  // רישום
  }

  // ===================== 9. עזרים נוספים מסעיף 14 (T6–T10, T23, B31) =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const ctx = env.ctx;  // ההקשר
    // T6 גבהי בחינה
    const S6 = src('function _radarTargetHeights');  // מקור
    const th = (raw, unit) => { env.alerts.length = 0; ctx._radarTgtHInput = { value: raw }; ctx._radarTgtUnitSel = { value: unit || 'm' }; ctx._radarTgtRefSel = { value: 'agl' }; const r = ctx._radarTargetHeights(); return { out: r && r.map((x) => x.m), alerts: env.alerts.slice() }; };  // הרצה
    const thCases = [  // [id, kind, raw, unit, expected, check]
      ['B4-TH-01', 'valid', '32, 12, 10', 'm', { out: [32, 12, 10], alerts: [] }, null],
      ['B4-TH-02', 'valid', '32', 'kft', { out: [9753.6], alerts: [] }, null],
      ['B4-TH-03', 'invalid', 'abc', 'm', 'null + alert "גובה בחינה לא תקין"', (r) => r.out === null && r.alerts.length === 1 && r.alerts[0].indexOf('גובה בחינה לא תקין') !== -1],
      ['B4-TH-04', 'boundary', '1,2,3,4,5,6,7,8,9,10', 'm', { out: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], alerts: [] }, null],
      ['B4-TH-05', 'boundary', '1,2,3,4,5,6,7,8,9,10,11', 'm', 'null + alert "עד 10 גבהים"', (r) => r.out === null && r.alerts.length === 1 && r.alerts[0].indexOf('עד 10') !== -1],
      ['B4-TH-06', 'boundary', '', 'm', { out: [0], alerts: [] }, null],
      ['B4-TH-07', 'invalid', '12abc', 'm', 'null + alert (ערך חלקי לא תקין)', (r) => r.out === null && r.alerts.length === 1],
      ['B4-TH-08', 'invalid', '-600', 'm', 'UNCLEAR: האם גובה מתחת ל-min=-500 של השדה צריך להידחות?', null],
      ['B4-TH-09', 'ambiguous', '10, 10', 'm', 'UNCLEAR: גובה כפול — לחשב פעמיים או לאחד?', null],
    ];
    for (const [id, kind, raw, unit, expected, check] of thCases) {  // כל מקרה
      let r; try { r = th(raw, unit); } catch (e) { r = { error: e.message }; }  // הרצה
      const unclear = typeof expected === 'string' && expected.startsWith('UNCLEAR');  // לא ברור?
      const v = unclear ? 'unclear' : (check ? (check(r) ? 'pass' : 'fail') : (eq(r, expected) ? 'pass' : 'fail'));  // פסיקה
      let note = '';  // הערה
      if (id === 'B4-TH-07' && v === 'fail') note = 'parseFloat("12abc")=12 — שארית הטקסט נבלעת בשקט';  // סיבה
      record({ id, process: 'גבהי בחינה בכלי הדופלר (_radarTargetHeights)', category: 'רשימת גבהים — פורמט/כמות', kind, input: { raw, unit }, expected, source: S6 }, r, v, note);  // רישום
    }
    // T7 גזרות
    const S7 = src('function _rsInSector');  // מקור
    const sec = [[0, 315, 45, true], [46, 315, 45, false], [315, 315, 45, true], [45, 315, 45, true], [314.9, 315, 45, false], [200, 100, 100, true], [360, 0, 90, true], [-10, 315, 45, true]];  // [brg,start,end,expected]
    for (let i = 0; i < sec.length; i++) {  // כל מקרה
      const [b, s, e, exp] = sec[i];  // פירוק
      const act = ctx._rsInSector(b, s, e);  // הרצה
      record({ id: 'B4-SEC-0' + (i + 1), process: 'בדיקת גזרה (_rsInSector/_rsSectorSpan)', category: 'אזימוט בגזרה', kind: (b === 45 || b === 315 || b === 314.9 || b === 46) ? 'boundary' : (s === e ? 'ambiguous' : 'valid'), input: { brg: b, start: s, end: e }, expected: exp, source: S7, note: s === e ? 'start=end מתפרש כמעגל מלא (ר\' ניתוח 4.4)' : '' }, act, act === exp ? 'pass' : 'fail');  // רישום
    }
    // T8 המרת גובה
    const S8 = src('function _rsHeightM');  // מקור
    const hm = [[32, 'kft', 9753.6], [1000, 'ft', 304.8], [500, 'm', 500], [0, 'kft', 0], [500, 'yards', 'UNCLEAR: יחידה לא מוכרת — לדחות או להניח מטרים?']];  // מקרים
    hm.forEach(([v, u, exp], i) => { const act = ctx._rsHeightM(v, u); const unclear = typeof exp === 'string'; record({ id: 'B4-HM-0' + (i + 1), process: 'המרת גובה בחינה (_rsHeightM)', category: 'יחידות גובה', kind: unclear ? 'invalid' : (v === 0 ? 'boundary' : 'valid'), input: { v, unit: u }, expected: exp, source: S8 }, act, unclear ? 'unclear' : (eq(act, exp) ? 'pass' : 'fail')); });  // רישום
    // T9 מרחק ותצוגה
    const S9 = src('function _haversineM'), S9b = src('function _fmtDist');  // מקורות
    const d1 = ctx._haversineM({ lat: 31, lng: 35 }, { lat: 31.1, lng: 35 });  // 0.1° רוחב
    record({ id: 'B4-DST-01', process: 'סרגל מדידה (_haversineM)', category: 'מרחק', kind: 'valid', input: '(31,35)→(31.1,35)', expected: 11119.5, source: S9 }, d1, Math.abs(d1 - 11119.5) < 1 ? 'pass' : 'fail');  // רישום
    const d0 = ctx._haversineM({ lat: 31, lng: 35 }, { lat: 31, lng: 35 });  // אותה נקודה
    record({ id: 'B4-DST-02', process: 'סרגל מדידה (_haversineM)', category: 'מרחק', kind: 'boundary', input: 'אותה נקודה', expected: 0, source: S9 }, d0, d0 === 0 ? 'pass' : 'fail');  // רישום
    const f = [[9999, '10.00 ק"מ  /  5.40 NM'], [10000, '10.0 ק"מ  /  5.40 NM'], [18520, '18.5 ק"מ  /  10.0 NM'], [0, '0.00 ק"מ  /  0.00 NM']];  // מקרים
    f.forEach(([m, exp], i) => { const act = ctx._fmtDist(m); record({ id: 'B4-DST-0' + (i + 3), process: 'סרגל מדידה (_fmtDist)', category: 'תצוגת מרחק', kind: 'boundary', input: m + ' מ\'', expected: exp, source: S9b, note: m === 9999 ? '9,999 מ\' מעוגל ל-"10.00" (2 ספרות) ו-10,000 ל-"10.0" — עקבי מבחינת ערך' : '' }, act, act === exp ? 'pass' : 'fail'); });  // רישום
    // T10 מגבלות מכ"ם לקו ראייה
    const S10 = src('function _rsLosLimitsText');  // מקור
    ctx._bearingDeg = () => 10;  // כיוון קבוע (לא נבדק כאן)
    const sess = (km, obsH, tgtH, r) => ({ rs: r, sec: null, tgtTxt: '0 מ\'', margin: 0, data: { total_km: km, observer_h: obsH, target_h: tgtH }, obsMk: { getLatLng: () => ({}) }, tgtMk: { getLatLng: () => ({}) } });  // צמד
    const R1 = { label: 'R', boresight: 0, antenna: 'generic', maxScan: 180, range: 30, minRange: 1, vc: 0, vw: 10 };  // מכ"ם
    const lt = [  // [id, kind, km, obs, tgt, expected-substrings, notSubstrings]
      ['B4-LL-01', 'valid', 20, 10, 500, ['בטווח ✔', 'עילוי 1.3° בשדה ✔'], []],
      ['B4-LL-02', 'boundary', 30, 10, 500, ['בטווח ✔'], ['מעבר לטווח']],
      ['B4-LL-03', 'boundary', 30.01, 10, 500, ['מעבר לטווח ✖'], []],
      ['B4-LL-04', 'boundary', 0.99, 10, 10, ['בתוך הטווח המינימלי ✖'], []],
      ['B4-LL-05', 'boundary', 1, 10, 10, [], ['בתוך הטווח המינימלי']],
      ['B4-LL-06', 'valid', 2, 10, 800, ['מחוץ לשדה האנכי ✖'], []],
    ];
    for (const [id, kind, km, o, tg, has, hasNot] of lt) {  // כל מקרה
      const act = ctx._rsLosLimitsText(sess(km, o, tg, R1));  // הרצה
      const ok = has.every((x) => act.indexOf(x) !== -1) && hasNot.every((x) => act.indexOf(x) === -1);  // בדיקה
      record({ id, process: 'מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText)', category: 'טווח / טווח מינימלי / שדה אנכי', kind, input: { km, observer_h: o, target_h: tg, range: 30, minRange: 1, vc: 0, vw: 10 }, expected: { contains: has, notContains: hasNot }, source: S10 }, act, ok ? 'pass' : 'fail');  // רישום
    }
    // T23 Undo
    const SU = src('function _pushUndo');  // מקור
    ctx._undoStack.length = 0; ctx._redoStack = [];  // ניקוי
    for (let i = 1; i <= 51; i++) ctx._pushUndo('a' + i, function () { return function () { return null; }; });  // 51 פעולות
    const u1 = { len: ctx._undoStack.length, first: ctx._undoStack[0].label, last: ctx._undoStack[ctx._undoStack.length - 1].label };  // מצב
    record({ id: 'B4-UN-01', process: 'Undo/Redo (_pushUndo)', category: 'תקרת מחסנית', kind: 'boundary', input: '51 פעולות', expected: { len: 50, first: 'a2', last: 'a51' }, source: SU }, u1, eq(u1, { len: 50, first: 'a2', last: 'a51' }) ? 'pass' : 'fail');  // רישום
    let undoErr = null; try { ctx._performUndo(); } catch (e) { undoErr = e.message; }  // Undo
    const redoAfterUndo = ctx._redoStack.length;  // Redo זמין
    ctx._pushUndo('new', function () { return function () { return null; }; });  // פעולה חדשה
    const u2 = { redoAfterUndo, redoAfterNew: ctx._redoStack.length, undoErr };  // מצב
    record({ id: 'B4-UN-02', process: 'Undo/Redo (_pushUndo/_performUndo)', category: 'פעולה חדשה מוחקת Redo', kind: 'valid', input: 'Undo ואז פעולה חדשה', expected: { redoAfterUndo: 1, redoAfterNew: 0, undoErr: null }, source: SU }, u2, eq(u2, { redoAfterUndo: 1, redoAfterNew: 0, undoErr: null }) ? 'pass' : 'fail');  // רישום
    // B31 Ctrl+Z בתוך שדה טקסט
    const kd = env.docListeners.filter((l) => l.type === 'keydown');  // מאזיני מקלדת
    let undoCalls = 0; const realUndo = ctx._performUndo; ctx._performUndo = function () { undoCalls++; };  // מרגל
    let prevented = false;  // האם נמנע ה-Undo המקומי של השדה
    const input = new h.FakeEl('input');  // שדה טקסט ממוקד
    kd.forEach((l) => l.fn({ ctrlKey: true, metaKey: false, shiftKey: false, key: 'z', target: input, preventDefault() { prevented = true; } }));  // Ctrl+Z
    ctx._performUndo = realUndo;  // שחזור
    record({ id: 'B4-UN-03', process: 'קיצור Ctrl+Z גלובלי', category: 'Undo בזמן הקלדה', kind: 'ambiguous', input: 'Ctrl+Z כשהמוקד בשדה טקסט', expected: 'ה-Undo של השדה עצמו (מחיקת ההקלדה), לא ביטול פעולת מפה', source: src("document.addEventListener('keydown'") }, { mapUndoCalls: undoCalls, nativePrevented: prevented, listeners: kd.length }, (undoCalls === 0 && !prevented) ? 'pass' : 'fail', 'B31');  // רישום
  }

  // ===================== 9ב. RCS לפי סוג מטוס (המקבילה ב-JS של rcsForAircraftType ב-Dart) =====================
  {
    const env = h.loadMap(HTML);  // סביבה טרייה
    const S = src('function _rcsForAircraftType');  // מקור
    const rc = [  // [id, kind, code, expected, note]
      ['B4-RCS-01', 'valid', 'B744', 150, '747'], ['B4-RCS-02', 'valid', 'A388', 150, 'A380'], ['B4-RCS-03', 'valid', 'B77W', 80, '777'],
      ['B4-RCS-04', 'valid', 'B738', 30, '737'], ['B4-RCS-05', 'valid', 'E190', 8, 'אזורי'], ['B4-RCS-06', 'valid', 'C172', 1.5, 'קל'],
      ['B4-RCS-07', 'invalid', null, 30, 'חסר → ברירת מחדל'], ['B4-RCS-08', 'boundary', '', 30, 'ריק → ברירת מחדל'],
      ['B4-RCS-09', 'boundary', 'b744', 150, 'אותיות קטנות'],
      ['B4-RCS-10', 'ambiguous', 'C130', '≥8 (מטוס תובלה גדול, לא "מטוס קל")', 'C-130 Hercules: הקידומת C1 מסווגת אותו כמטוס קל'],
      ['B4-RCS-11', 'ambiguous', 'C17', '≥80 (מטוס תובלה כבד)', 'C-17 Globemaster: הקידומת C1'],
      ['B4-RCS-12', 'ambiguous', 'C5M', '≥80 (C-5 Galaxy, מהגדולים בעולם)', 'הקידומת C5 מיועדת ל-Cessna 5xx'],
      ['B4-RCS-13', 'ambiguous', 'F16', 'UNCLEAR: מטוס קרב לא בטבלה — ברירת מחדל 30 מ"ר (נוסעים) סבירה?', ''],
    ];
    for (const [id, kind, code, exp, note] of rc) {  // כל מקרה
      const act = env.ctx._rcsForAircraftType(code);  // הרצה
      let v;  // פסיקה
      if (typeof exp === 'number') v = act === exp ? 'pass' : 'fail';  // מספר מדויק
      else if (exp.startsWith('UNCLEAR')) v = 'unclear';  // לא ברור
      else v = act >= Number(exp.match(/≥(\d+)/)[1]) ? 'pass' : 'fail';  // סף תחתון
      record({ id, process: 'RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android)', category: 'קידומת ICAO → RCS', kind, input: code, expected: exp, source: S }, act, v, note);  // רישום
    }
    // השוואה טקסטואלית בין טבלת ה-JS לטבלת ה-Dart (לא הרצת Dart)
    const dart = fs.readFileSync(path.join(ISO, 'maps-gui-android-src', 'lib', 'services', 'api_service.dart'), 'utf8');  // קוד ה-Dart
    const fnStart = dart.indexOf('static double rcsForAircraftType');  // תחילת הפונקציה
    const body = dart.slice(fnStart, dart.indexOf('_routeEvalTargetSpacingKm', fnStart));  // גוף הפונקציה (עד ההגדרה הבאה בקובץ)
    const dartRows = [...body.matchAll(/has\(\[([^\]]*)\]\)\) return ([0-9.]+)/g)].map((m) => [m[1].split(',').map((x) => x.trim().replace(/'/g, '')), Number(m[2])]);  // הטבלה
    const jsRows = plain(env.ctx._AIRCRAFT_RCS_TABLE);  // טבלת ה-JS
    record({ id: 'B4-RCS-14', process: 'RCS לפי סוג מטוס — Desktop מול Android', category: 'זהות טבלאות', kind: 'valid', input: 'טבלת הקידומות ב-MAP.py מול api_service.dart', expected: 'זהות מלאה (התיעוד בקוד טוען "זהה בדיוק")', source: S + ' ; maps-gui-android-src/lib/services/api_service.dart:' + (dart.slice(0, fnStart).split('\n').length) }, { js: jsRows, dart: dartRows, jsDefault: env.ctx._AIRCRAFT_RCS_DEFAULT }, eq(jsRows, dartRows) ? 'pass' : 'fail', 'השוואת טקסט של הטבלאות בלבד — קוד ה-Dart לא הורץ');  // רישום
  }

  // ===================== 10. לוגיקת Dart של Android (לא ניתן להריץ) =====================
  const dartNote = 'Flutter/Dart לא מותקן (D-M9: לא מתקינים Flutter) — לא הורץ';  // סיבה
  record({ id: 'B4-AND-01', process: 'Android parseCoordLine', category: 'קואורדינטות — Android', kind: 'valid', input: 'parseCoordLine', expected: 'הרצת Dart', source: 'maps-gui-android-src/lib (Dart)' }, null, 'not_run', dartNote + '. המימוש המקביל ב-JS (_parseCustomRouteLine) נבדק ב-B4-CR-*; אין הוכחה שהמימושים זהים');  // רישום
  record({ id: 'B4-AND-02', process: 'Android classifyNotam', category: 'NOTAM — Android', kind: 'valid', input: 'classifyNotam', expected: 'הרצת Dart', source: 'maps-gui-android-src/lib (Dart)' }, null, 'not_run', dartNote + '. מקבילה בפייתון: notam_categories.py / notam_drones.py — מחוץ לתחום B4 (נבדקת בתחום האלגוריתמים/השרת)');  // רישום
  record({ id: 'B4-AND-03', process: 'Android rcsForAircraftType', category: 'RCS — Android', kind: 'valid', input: 'rcsForAircraftType', expected: 'הרצת Dart', source: 'maps-gui-android-src/lib (Dart)' }, null, 'not_run', dartNote + '. המקבילה ב-JS (_rcsForAircraftType) נבדקה ב-B4-RCS-01..13, והטבלאות הושוו טקסטואלית ב-B4-RCS-14');  // רישום

  const counts = results.reduce((a, r) => { a[r.verdict] = (a[r.verdict] || 0) + 1; return a; }, {});  // ספירה
  console.log('JS tests:', results.length, JSON.stringify(counts));  // סיכום
}

main().catch((e) => { console.error('FATAL', e && e.stack); process.exit(1); });  // שגיאה קטלנית
