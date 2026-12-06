// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// B4: סביבת הרצה ל-JS של map.html ב-Node.js, בלי דפדפן, בלי Leaflet ובלי רשת.
// טוען את בלוק ה-<script> הפנימי היחיד לתוך הקשר vm עם תחליפים (stubs) ל-L, document ו-fetch.
'use strict';  // מצב קפדני לקוד הבדיקה עצמו (לא לקוד הנבדק)
const fs = require('fs');  // קריאת קובץ ה-HTML המחולל
const vm = require('vm');  // הרצת הסקריפט בהקשר מבודד

// ---- תחליף "עמוק": כל מאפיין מחזיר תחליף, כל קריאה מחזירה תחליף. ערכים שנכתבים נשמרים ----
function deepStub(name) {  // name לצורך דיבוג בלבד
  const store = new Map();  // ערכים שהוצבו בקוד הנבדק (למשל L.foo = ...)
  const fn = function () {};  // יעד פונקציה, כדי שאפשר יהיה לקרוא ולבנות עם new
  const p = new Proxy(fn, {  // הפרוקסי עצמו
    get(t, prop) {  // קריאת מאפיין
      if (store.has(prop)) return store.get(prop);  // ערך שהוצב קודם — מוחזר כמו שהוא
      if (prop === Symbol.toPrimitive) return () => '';  // המרה למחרוזת/מספר: ריק (=> 0 במספר)
      if (prop === Symbol.iterator) return function* () {};  // איטרציה: ריקה
      if (prop === 'then') return undefined;  // לא "thenable", כדי ש-Promise לא ינסה לחכות לו
      if (prop === 'toString' || prop === 'valueOf') return () => '';  // המרות מפורשות
      if (prop === 'length') return 0;  // אורך מערך-כביכול: 0
      if (prop === 'prototype') return {};  // אב-טיפוס ריק
      const child = deepStub(name + '.' + String(prop));  // תחליף חדש למאפיין
      store.set(prop, child);  // נשמר כדי שהזהות תהיה יציבה בין קריאות
      return child;  // מוחזר
    },
    set(t, prop, v) { store.set(prop, v); return true; },  // כתיבה: נשמרת
    has() { return true; },  // 'x' in stub => true
    apply() { return deepStub(name + '()'); },  // קריאה כפונקציה: תחליף חדש
    construct() { return deepStub('new ' + name); },  // new: תחליף חדש
  });
  return p;  // התחליף
}

// ---- אלמנט DOM מזויף, מספיק לבניית פאנלים (style, value, children, listeners) ----
class FakeEl {
  constructor(tag) {  // tag: שם התגית
    this.tagName = String(tag || 'div').toUpperCase();  // כמו בדפדפן
    this.style = { cssText: '' };  // סגנון כאובייקט רגיל
    this.children = [];  // ילדים
    this.childNodes = this.children;  // שם חלופי
    this.parentNode = null;  // הורה
    this._listeners = {};  // מאזינים לפי סוג אירוע
    this._attrs = {};  // מאפייני HTML
    this.textContent = '';  // טקסט
    this.innerHTML = '';  // HTML
    this.className = '';  // מחלקות
    this.dataset = {};  // data-*
    this.classList = { add() {}, remove() {}, toggle() {}, contains() { return false; } };  // מחלקות (לא נבדק)
    this.title = '';  // רמז
    this.disabled = false;  // מצב
    this.checked = false;  // תיבת סימון
    this.selected = false;  // option
    this._value = '';  // ערך שדה
  }
  get value() {  // ערך: לשדה רגיל — מה שנכתב; ל-select — האופציה הנבחרת
    if (this.tagName === 'SELECT' && !this._valueSet) {  // select שלא הוצב לו ערך ישירות
      const opts = this.children.filter((c) => c.tagName === 'OPTION');  // האופציות
      const sel = opts.find((o) => o.selected) || opts[0];  // הנבחרת או הראשונה
      return sel ? String(sel.value) : '';  // הערך שלה
    }
    return this._value;  // שדה רגיל
  }
  set value(v) {  // כתיבת ערך
    this._value = String(v);  // תמיד מחרוזת, כמו בדפדפן
    if (this.tagName === 'SELECT') {  // select: מסמן את האופציה המתאימה
      this._valueSet = true;  // מעכשיו הערך הישיר קובע
      this.children.forEach((o) => { if (o.tagName === 'OPTION') o.selected = String(o.value) === this._value; });  // סימון
    }
  }
  get options() { return this.children.filter((c) => c.tagName === 'OPTION'); }  // אופציות של select
  get selectedIndex() { return this.options.findIndex((o) => String(o.value) === this.value); }  // אינדקס נבחר
  set selectedIndex(i) { const o = this.options[i]; if (o) this.value = o.value; }  // בחירה לפי אינדקס
  get parentElement() { return this.parentNode; }  // הורה (שם חלופי, משמש להסתרת שורות שלמות)
  get firstChild() { return this.children[0] || null; }  // ילד ראשון
  get lastChild() { return this.children[this.children.length - 1] || null; }  // ילד אחרון
  appendChild(c) { if (c && typeof c === 'object') { this.children.push(c); c.parentNode = this; } return c; }  // הוספת ילד
  insertBefore(c) { return this.appendChild(c); }  // הכנסה (סדר לא חשוב לבדיקות)
  removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); return c; }  // הסרת ילד
  remove() { if (this.parentNode) this.parentNode.removeChild(this); }  // הסרה עצמית
  setAttribute(k, v) { this._attrs[k] = String(v); }  // מאפיין
  getAttribute(k) { return k in this._attrs ? this._attrs[k] : null; }  // קריאת מאפיין
  removeAttribute(k) { delete this._attrs[k]; }  // הסרת מאפיין
  addEventListener(type, fn) { (this._listeners[type] = this._listeners[type] || []).push(fn); }  // מאזין
  removeEventListener(type, fn) { const a = this._listeners[type] || []; const i = a.indexOf(fn); if (i >= 0) a.splice(i, 1); }  // הסרת מאזין
  dispatch(type, extra) {  // הפעלת אירוע (לשימוש הבדיקות)
    const ev = Object.assign({ type, target: this, currentTarget: this, preventDefault() {}, stopPropagation() {} }, extra || {});  // אובייקט אירוע
    (this._listeners[type] || []).slice().forEach((fn) => fn.call(this, ev));  // קריאה לכל מאזין
  }
  focus() { this.dispatch('focus'); }  // מוקד
  blur() { this.dispatch('blur'); }  // יציאה ממוקד
  click() { this.dispatch('click'); }  // לחיצה
  querySelector() { return null; }  // לא נדרש
  querySelectorAll() { return []; }  // לא נדרש
  getBoundingClientRect() { return { top: 0, left: 0, right: 100, bottom: 100, width: 100, height: 100 }; }  // מידות קבועות
  scrollIntoView() {}  // לא רלוונטי
  getContext() { return deepStub('ctx2d'); }  // canvas
  get offsetHeight() { return 100; }  // מידות קבועות
  get offsetWidth() { return 100; }  // מידות קבועות
  get scrollHeight() { return 100; }  // מידות קבועות
  get clientHeight() { return 100; }  // מידות קבועות
}

// מחפש ברקורסיה את כל האלמנטים שעונים על תנאי
function findAll(root, pred, out) {
  out = out || [];  // תוצאה
  if (!root || !root.children) return out;  // אין ילדים
  for (const c of root.children) { if (pred(c)) out.push(c); findAll(c, pred, out); }  // ירידה לעומק
  return out;  // כל ההתאמות
}

// ---- טעינת map.html לתוך הקשר vm ----
function loadMap(htmlPath, opts) {
  opts = opts || {};  // אפשרויות
  const html = fs.readFileSync(htmlPath, 'utf8');  // תוכן הקובץ
  const start = html.indexOf('<script>');  // בלוק הסקריפט הפנימי היחיד (השאר הם src= ל-CDN שלא נטען)
  const end = html.lastIndexOf('</script>');  // סוף הבלוק
  const code = html.slice(start + '<script>'.length, end);  // קוד ה-JS בלבד
  function buildEnv() {  // בונה סביבה חדשה (תחליפים, מסמך, אחסון)
  const alerts = [];  // הודעות alert שנאספו
  const controls = [];  // אפשרויות של כל L.Control.extend (כדי להריץ onAdd בבדיקות)
  const fetches = [];  // כל קריאות fetch (צריכות להיות מטופלות ע"י הבדיקה)
  const L = deepStub('L');  // Leaflet מזויף
  L.DomUtil = { create(tag, cls, parent) { const e = new FakeEl(tag); e.className = cls || ''; if (parent && parent.appendChild) parent.appendChild(e); return e; },  // יצירת אלמנט אמיתי-מזויף
    addClass() {}, removeClass() {}, hasClass() { return false; }, disableTextSelection() {}, enableTextSelection() {} };  // שאר DomUtil
  L.DomEvent = { on(el, type, fn) { if (el && el.addEventListener) { String(type).split(' ').forEach((t) => el.addEventListener(t, fn)); } return L.DomEvent; },  // רישום מאזין אמיתי
    off() { return L.DomEvent; }, stopPropagation() {}, preventDefault() {}, stop() {}, disableClickPropagation() {}, disableScrollPropagation() {} };  // שאר DomEvent
  const ctrlBase = deepStub('L.Control');  // בסיס הבקרות
  ctrlBase.extend = function (o) { controls.push(o); const C = function () { this._opts = o; }; C.prototype.addTo = function () { return this; }; C.prototype.remove = function () { return this; }; return C; };  // שומר את onAdd
  L.Control = ctrlBase;  // הצבה
  const docEls = {};  // getElementById קבוע לכל מזהה
  const docListeners = [];  // מאזינים שנרשמו על document
  const document = { title: '', body: new FakeEl('body'), documentElement: new FakeEl('html'), head: new FakeEl('head'),  // מסמך מזויף
    createElement: (t) => new FakeEl(t), createTextNode: (t) => { const e = new FakeEl('#text'); e.textContent = t; return e; },  // יצירה
    getElementById: (id) => (docEls[id] = docEls[id] || new FakeEl('div')), querySelector: () => null, querySelectorAll: () => [],  // שליפה
    addEventListener(type, fn) { docListeners.push({ type, fn }); }, removeEventListener() {}, activeElement: null };  // מאזינים ברמת המסמך: נשמרים לבדיקות (למשל Ctrl+Z)
  const storage = {};  // localStorage בזיכרון
  const sandbox = {  // הגלובלים של ההקשר
    L, document, console: opts.verbose ? console : { log() {}, warn() {}, error() {}, info() {} },  // קונסולה שקטה כברירת מחדל
    alert: (m) => alerts.push(String(m)), confirm: () => true, prompt: () => null,  // דיאלוגים
    fetch: (url, o) => { fetches.push({ url: String(url), o }); return new Promise(() => {}); },  // fetch: לעולם לא חוזר (אין רשת)
    setTimeout: () => 0, clearTimeout() {}, setInterval: () => 0, clearInterval() {}, requestAnimationFrame: () => 0,  // טיימרים: לא רצים
    localStorage: { getItem: (k) => (k in storage ? storage[k] : null), setItem: (k, v) => { storage[k] = String(v); }, removeItem: (k) => { delete storage[k]; } },  // אחסון
    navigator: { userAgent: 'node', clipboard: { writeText: () => Promise.resolve() } }, location: { href: 'file:///map.html', search: '', hash: '' },  // סביבה
    Blob: function () {}, URL: { createObjectURL: () => 'blob:x', revokeObjectURL() {} }, FileReader: function () {},  // קבצים
    addEventListener() {}, removeEventListener() {}, innerWidth: 1600, innerHeight: 900, devicePixelRatio: 1,  // חלון
    getComputedStyle: () => ({ getPropertyValue: () => '' }), matchMedia: () => ({ matches: false, addListener() {} }),  // CSS
    Promise, JSON, Math, Date, Number, String, Object, Array, Set, Map, isNaN, parseFloat, parseInt, RegExp, Error, encodeURIComponent, decodeURIComponent,  // מובנים
  };
  sandbox.window = sandbox;  // window = ההקשר הגלובלי
  sandbox.self = sandbox;  // כנ"ל
    return { sandbox, alerts, controls, fetches, docListeners };  // הסביבה
  }
  const missing = [];  // שמות גלובליים חסרים שהוחלפו בתחליף
  let lastErr = null;  // השגיאה האחרונה בהרצת הרמה העליונה
  let env = null;  // הסביבה של הניסיון האחרון
  for (let attempt = 0; attempt < 80; attempt++) {  // ניסיונות חוזרים: כל ReferenceError מוסיף תחליף, בהקשר חדש
    env = buildEnv();  // הקשר נקי (אחרת let/const יוכרזו פעמיים)
    missing.forEach((n) => { env.sandbox[n] = deepStub(n); });  // התחליפים שנאספו עד עכשיו
    vm.createContext(env.sandbox);  // יצירת ההקשר
    try { vm.runInContext(code, env.sandbox, { filename: 'map_desktop.html.js' }); lastErr = null; break; }  // הרצה מלאה
    catch (e) {
      const m = /^(\w+) is not defined/.exec((e && e.message) || '');  // גלובלי חסר?
      if (m && missing.indexOf(m[1]) === -1) { missing.push(m[1]); lastErr = e; continue; }  // מוסיפים ומנסים שוב
      lastErr = e; break;  // שגיאה אחרת: עוצרים ומדווחים
    }
  }
  const sandbox = env.sandbox, alerts = env.alerts, controls = env.controls, fetches = env.fetches, docListeners = env.docListeners;  // הסביבה הסופית
  return { ctx: sandbox, alerts, controls, fetches, docListeners, missing, topLevelError: lastErr ? String(lastErr && lastErr.stack || lastErr) : null, FakeEl, findAll, deepStub };  // הכל לבדיקות
}

module.exports = { loadMap, FakeEl, findAll, deepStub };  // ייצוא
