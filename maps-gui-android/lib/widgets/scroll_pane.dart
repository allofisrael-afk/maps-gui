// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'package:flutter/material.dart';

/// FR-D-313: אזור גלילה עם פס גלילה גלוי תמיד וניתן לגרירה — כדי שיהיה ברור שיש עוד פרמטרים למטה
/// (לבקשת המשתמש: "בתפריטי הכלים בצד נדרש פס גלילה כדי לראות את כל הפרמטרים").
/// לכל אזור בקר משלו — כמה אזורים על המסך לא מתנגשים ב-PrimaryScrollController.
class ScrollPane extends StatefulWidget {
  const ScrollPane({super.key, required this.child, this.reverse = false}); // בנאי
  final Widget child; // התוכן
  final bool reverse; // גלילה הפוכה (התחתון גלוי כברירת מחדל)

  @override
  State<ScrollPane> createState() => _ScrollPaneState();
}

class _ScrollPaneState extends State<ScrollPane> {
  final _ctrl = ScrollController(); // הבקר של האזור הזה

  @override
  void dispose() {
    _ctrl.dispose(); // שחרור
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
        controller: _ctrl, // אותו בקר כמו הגלילה
        thumbVisibility: true, // גלוי תמיד — לא רק בזמן גלילה
        interactive: true, // אפשר לגרור את הפס עצמו
        thickness: 6, // עבה מספיק כדי לראות ולגרור
        radius: const Radius.circular(3), // פינות מעוגלות
        child: SingleChildScrollView(
          controller: _ctrl, // הבקר
          reverse: widget.reverse, // כיוון
          padding: const EdgeInsetsDirectional.only(end: 10), // מקום לפס — התוכן לא מוסתר מתחתיו (בעברית: משמאל)
          child: widget.child, // התוכן
        ),
      );
}
