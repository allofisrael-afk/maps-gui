// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
// סיווג NOTAM ל-7 קטגוריות — נגזר מאותו מקור כמו notam_categories.py (השווה בעדכון עתידי).
// בהשראת מסך השכבות של אפליקציית DronesIL הרשמית — ר' notam_categories.py להסבר המלא.

class NotamCategory {
  const NotamCategory({required this.id, required this.label, required this.color});
  final String id;
  final String label;
  final int color; // 0xAARRGGBB — נבנה מ-Color בשימוש (ר' api_service.dart/map_screen.dart)
}

// הצבעים פרושים על גלגל הגוונים (לא פסטליים קרובים) כדי שיהיו מובחנים בבירור זה מזה
// וגם בולטים על רקע המפה הכהה — ר' אותה הערה ב-notam_categories.py
const List<NotamCategory> kNotamCategories = [
  NotamCategory(id: 'prohibited', label: 'אזורים אסורים לטיסה', color: 0xFFE63946),
  NotamCategory(id: 'restricted', label: 'אזורים מוגבלים לטיסה', color: 0xFFF4A261),
  NotamCategory(id: 'danger', label: 'אזורים מסוכנים לטיסה', color: 0xFFE9C46A),
  NotamCategory(id: 'uas', label: 'אזורי כלי טיס בלתי מאויש', color: 0xFF9B5DE5),
  NotamCategory(id: 'heliport_control', label: 'אזורי פיקוח מנחתים', color: 0xFF00B4D8),
  NotamCategory(id: 'helicopter', label: 'אזורי מסוקים', color: 0xFF2A9D8F),
  NotamCategory(id: 'airport_control', label: 'אזורי פיקוח שדות תעופה', color: 0xFF4361EE),
];

// מילות מפתח לכל קטגוריה — זהות בדיוק ל-notam_categories.py (השווה בעדכון עתידי)
const Map<String, List<String>> _categoryKeywords = {
  'prohibited': ['PROHIBITED'],
  'restricted': ['RESTRICTED', 'RESTRICTION'], // FR-D-322: נוסף RESTRICTION, כמו ב-Python
  'danger': ['DANGER'],
  'uas': ['UAS', 'UAV', 'RPAS'], // FR-D-322: נוסף RPAS (כלי טיס בהטסה מרחוק), כמו ב-Python
  'heliport_control': ['HELIPORT', 'HELIPAD'],
  'helicopter': ['HELICOPTER'],
  'airport_control': ['AERODROME', 'AIRPORT', 'CTR', 'ATZ'],
};

// FR-D-322: תבניות נוספות לכל קטגוריה, זהות ל-_EXTRA_PATTERNS ב-notam_categories.py.
// אלה ביטויים רגולריים מוכנים (לא עוברים escape ולא מקבלים S? של רבים)
const Map<String, List<String>> _extraPatterns = {
  'prohibited': [r'LLP\d+'], // אזור אסור לפי מספר, למשל LLP4
  'restricted': [r'LLR\d+'], // אזור מוגבל לפי מספר, למשל LLR27
  'danger': [r'LLD\d+'], // אזור מסוכן לפי מספר, למשל LLD5
  'airport_control': [r'AD'], // AD = Aerodrome, שדה תעופה
};

// regex יחיד לכל קטגוריה, \b כדי שלא יתפוס תת-מחרוזת בתוך מילה אחרת (למשל AIRPORT בתוך SEAPORT)
final Map<String, RegExp> _categoryPatterns = {
  for (final entry in _categoryKeywords.entries)
    entry.key: RegExp(
      r'\b(?:' + // תחילת גבול מילה וקבוצת חלופות
          [
            ...entry.value.map((k) => '${RegExp.escape(k)}S?'), // FR-D-322: כל מילת מפתח נתפסת גם ברבים (UAVS, AIRPORTS)
            ...(_extraPatterns[entry.key] ?? const <String>[]), // FR-D-322: התבניות הנוספות של הקטגוריה
          ].join('|') + // מחברים את כל החלופות ב-"או"
          r')\b', // סוף קבוצת החלופות וגבול מילה
      caseSensitive: false, // ללא תלות באותיות גדולות/קטנות, כמו re.IGNORECASE ב-Python
    ),
};

// קטגוריות "משתמעות" — זהה בדיוק ל-_IMPLIED_CATEGORIES ב-notam_categories.py (השווה בעדכון עתידי).
// NOTAM שמזכיר CTR/ATZ/AERODROME הוא תמיד גם "מוגבל" (לא "אסור" — זו קטגוריה חמורה יותר),
// גם כשהמילה "RESTRICTED" לא מופיעה במפורש — טיסת כטב"ם במרחב מבוקר דורשת אישור נת"א.
const Map<String, List<String>> _impliedCategories = {
  'airport_control': ['restricted'],
};

/// מחזיר רשימת id-ים של כל הקטגוריות שהטקסט תואם, כולל קטגוריות משתמעות (עשוי להיות יותר מאחת, או ריק)
List<String> classifyNotam(String text) {
  final matched = _categoryPatterns.entries
      .where((e) => e.value.hasMatch(text))
      .map((e) => e.key)
      .toList();
  for (final catId in List<String>.from(matched)) {
    for (final impliedId in _impliedCategories[catId] ?? const <String>[]) {
      if (!matched.contains(impliedId)) matched.add(impliedId);
    }
  }
  return matched;
}
