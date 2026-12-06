// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
// דיאלוג "אודות ורישיונות" + רישום רישיונות של רכיבים שנארזים ב-APK אך אינם חבילות Dart
// (ולכן לא נאספים אוטומטית ע"י Flutter ל-LicenseRegistry). נוצר מתוך טקסטי-רישיון מקוריים (ביקורת רישוי).
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../version.dart';

/// Owner copyright notice shown in the About dialog.
const String kCopyrightNotice = 'Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.';

/// T1 (F-036): disclaimer for the built-in radar profiles named after real products.
const String kProductNamesDisclaimer = 'ℹ️ שמות המוצרים בספריית המכ"מים שייכים לבעליהם; אין קשר ליצרנים ואין אישור מהם. ' // T1: סימני מסחר
    'הערכים בפרופילים משוערים מנתונים פומביים, ואינם מפרט רשמי. הכלי מיועד להערכה וללימוד בלבד.'; // T1: ערכים משוערים

/// FR-D-314: מה נוסף בגרסה הזו לעומת ה-APK הקודם שנמסר — מוצג במסך "אודות" (הדיאלוג נגלל).
/// FR-D-325: עודכן ל-2.2.0 (לעומת 2.1.0 מ-29/11/2026) — השינויים FR-D-318..324 שנוגעים לאנדרואיד + המדריך המלא.
const String kWhatsNewTitle = '🆕 מה חדש בגרסה 2.2.0 (לעומת 2.1.0 מ-29/11/2026)'; // FR-D-325: הכותרת לגרסה החדשה
const String kWhatsNew = // FR-D-325: הרשימה — רק מה שהמשתמש באנדרואיד רואה
    '• מצב שלישי "לא ידוע" (סגול-ורוד) כשחסרים נתוני גובה — בקו ראייה, ברדיוס ראייה, בדופלר, בהערכת מסלול, בבדיקת מעקב ובמאזור לאזור. קודם הוצג כחסום או כגלוי.\n' // FR-D-324
    '• רדיוס ראייה: טווח מינימלי 0 כברירת מחדל (קודם 5, ונבדקה רצועה ריקה).\n' // FR-D-318
    '• רדיוס ראייה ודופלר: רכס בתוך הטווח המינימלי חוסם עכשיו את מה שמאחוריו.\n' // FR-D-323
    '• NOTAM: סיווג רחב יותר (צורות רבים, קודי אזור), ושורה שמראה כמה פריטים לא סווגו.\n' // FR-D-322
    '• שורת הקרדיט למפות גלויה במלואה גם כשהמסך לאורך.\n' // FR-D-319
    '• כלי בליסטי: ערכים קיצוניים של צעד זמן ורזולוציה מוגבלים, כדי שהחישוב לא ייתקע.\n' // FR-D-320
    '• המדריך המלא (Word, עם הדוגמאות והצילומים) בתוך האפליקציה: במסך "📖 מדריך הפעלה", כפתור 📄.'; // FR-D-325

/// Opens the About dialog; its "View licenses" button shows every third-party license.
void showAppAbout(BuildContext context) {
  showAboutDialog( // דיאלוג אודות סטנדרטי של Flutter, כולל כפתור "הצג רישיונות"
    context: context, // ההקשר שממנו נפתח הדיאלוג
    applicationName: 'מפה אינטראקטיבית', // שם האפליקציה (תואם ל-android:label)
    applicationVersion: kAppVersion, // גרסה ממקור-האמת היחיד (version.dart)
    applicationLegalese: '$kCopyrightNotice\nisraelalaluf.com', // הודעת זכויות היוצרים + אתר יצירת קשר
    children: const [ // T1 (F-036, Q-R5-2): הבהרה על שמות מוצרים וערכים משוערים במסך אודות
      Padding(padding: EdgeInsets.only(top: 12), // FR-D-314: ריווח מעל "מה חדש"
        child: Text(kWhatsNewTitle, textDirection: TextDirection.rtl, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))), // FR-D-314: כותרת
      Padding(padding: EdgeInsets.only(top: 4), // FR-D-314: ריווח
        child: Text(kWhatsNew, textDirection: TextDirection.rtl, style: TextStyle(fontSize: 12, height: 1.35))), // FR-D-314: מה נוסף מאז 2.0.0
      Padding(padding: EdgeInsets.only(top: 12), // T1: ריווח מעל ההבהרה
        child: Text(kProductNamesDisclaimer, textDirection: TextDirection.rtl, style: TextStyle(fontSize: 12))), // T1: הנוסח המשותף
    ],
  );
}

/// Registers licenses for Android-side components bundled in the APK that Flutter does not collect itself.
void registerThirdPartyLicenses() {
  LicenseRegistry.addLicense(() async* { // רישום עצל — נטען רק כשנפתח דף הרישיונות
    yield const LicenseEntryWithLineBreaks(['Data sources (maps, weather, flights)'], _dataSources); // קרדיט מקורות נתונים ושירותים
    yield const LicenseEntryWithLineBreaks(['CPython (via Chaquopy)'], _psf); // מפרש Python המוטמע ב-APK (PSF-2.0)
    yield const LicenseEntryWithLineBreaks(['Chaquopy'], _mitChaquopy); // Chaquopy (MIT)
    yield const LicenseEntryWithLineBreaks( // ספריות Android ב-Apache-2.0
      ['AndroidX', 'Kotlin standard library', 'ReLinker (KeepSafe)'], _apache2);
    yield const LicenseEntryWithLineBreaks(['Google Play services (location)'], _playServices); // SDK קנייני של Google
  });
}

const String _dataSources = r'''Map tiles and data services used by this app:

- OpenStreetMap tiles and Nominatim geocoding: (c) OpenStreetMap contributors,
  data available under the Open Database License (ODbL),
  https://www.openstreetmap.org/copyright
- Satellite imagery: Source: Esri, Vantor, Earthstar Geographics, and the GIS
  User Community. Used under the Esri Master License Agreement.
- Dark basemap: (c) CARTO, (c) OpenStreetMap contributors.
- Elevation and weather data: Open-Meteo.com, licensed under CC BY 4.0,
  https://open-meteo.com/
- Local elevation tiles: SRTM data courtesy of the U.S. Geological Survey
  (public domain), via the AWS Registry of Open Data "Terrain Tiles",
  https://registry.opendata.aws/terrain-tiles/
- Flight data: FlightRadar24 and The OpenSky Network.
- NOTAM data: Israel Airports Authority (brin.iaa.gov.il).
- Airport CTR boundaries: Israel eAIP (AD 2.17).''';

const String _psf = r'''PYTHON SOFTWARE FOUNDATION LICENSE VERSION 2
--------------------------------------------

1. This LICENSE AGREEMENT is between the Python Software Foundation
("PSF"), and the Individual or Organization ("Licensee") accessing and
otherwise using this software ("Python") in source or binary form and
its associated documentation.

2. Subject to the terms and conditions of this License Agreement, PSF hereby
grants Licensee a nonexclusive, royalty-free, world-wide license to reproduce,
analyze, test, perform and/or display publicly, prepare derivative works,
distribute, and otherwise use Python alone or in any derivative version,
provided, however, that PSF's License Agreement and PSF's notice of copyright,
i.e., "Copyright (c) 2001 Python Software Foundation; All Rights Reserved"
are retained in Python alone or in any derivative version prepared by Licensee.

3. In the event Licensee prepares a derivative work that is based on
or incorporates Python or any part thereof, and wants to make
the derivative work available to others as provided herein, then
Licensee hereby agrees to include in any such work a brief summary of
the changes made to Python.

4. PSF is making Python available to Licensee on an "AS IS"
basis.  PSF MAKES NO REPRESENTATIONS OR WARRANTIES, EXPRESS OR
IMPLIED.  BY WAY OF EXAMPLE, BUT NOT LIMITATION, PSF MAKES NO AND
DISCLAIMS ANY REPRESENTATION OR WARRANTY OF MERCHANTABILITY OR FITNESS
FOR ANY PARTICULAR PURPOSE OR THAT THE USE OF PYTHON WILL NOT
INFRINGE ANY THIRD PARTY RIGHTS.

5. PSF SHALL NOT BE LIABLE TO LICENSEE OR ANY OTHER USERS OF PYTHON
FOR ANY INCIDENTAL, SPECIAL, OR CONSEQUENTIAL DAMAGES OR LOSS AS
A RESULT OF MODIFYING, DISTRIBUTING, OR OTHERWISE USING PYTHON,
OR ANY DERIVATIVE THEREOF, EVEN IF ADVISED OF THE POSSIBILITY THEREOF.

6. This License Agreement will automatically terminate upon a material
breach of its terms and conditions.

7. Nothing in this License Agreement shall be deemed to create any
relationship of agency, partnership, or joint venture between PSF and
Licensee.  This License Agreement does not grant permission to use PSF
trademarks or trade name in a trademark sense to endorse or promote
products or services of Licensee, or any third party.

8. By copying, installing or otherwise using Python, Licensee
agrees to be bound by the terms and conditions of this License
Agreement.''';

const String _mitChaquopy = r'''Copyright (c) 2017-2025 Chaquo Ltd and contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';

const String _apache2 = r'''Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship, whether in Source or
      Object form, made available under the License, as indicated by a
      copyright notice that is included in or attached to the work
      (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean any work of authorship, including
      the original version of the Work and any modifications or additions
      to that Work or Derivative Works thereof, that is intentionally
      submitted to Licensor for inclusion in the Work by the copyright owner
      or by an individual or Legal Entity authorized to submit on behalf of
      the copyright owner. For the purposes of this definition, "submitted"
      means any form of electronic, verbal, or written communication sent
      to the Licensor or its representatives, including but not limited to
      communication on electronic mailing lists, source code control systems,
      and issue tracking systems that are managed by, or on behalf of, the
      Licensor for the purpose of discussing and improving the Work, but
      excluding communication that is conspicuously marked or otherwise
      designated in writing by the copyright owner as "Not a Contribution."

      "Contributor" shall mean Licensor and any individual or Legal Entity
      on behalf of whom a Contribution has been received by Licensor and
      subsequently incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a
      cross-claim or counterclaim in a lawsuit) alleging that the Work
      or a Contribution incorporated within the Work constitutes direct
      or contributory patent infringement, then any patent licenses
      granted to You under this License for that Work shall terminate
      as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or
          Derivative Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, then any Derivative Works that You distribute must
          include a readable copy of the attribution notices contained
          within such NOTICE file, excluding those notices that do not
          pertain to any part of the Derivative Works, in at least one
          of the following places: within a NOTICE text file distributed
          as part of the Derivative Works; within the Source form or
          documentation, if provided along with the Derivative Works; or,
          within a display generated by the Derivative Works, if and
          wherever such third-party notices normally appear. The contents
          of the NOTICE file are for informational purposes only and
          do not modify the License. You may add Your own attribution
          notices within Derivative Works that You distribute, alongside
          or as an addendum to the NOTICE text from the Work, provided
          that such additional attribution notices cannot be construed
          as modifying the License.

      You may add Your own copyright statement to Your modifications and
      may provide additional or different license terms and conditions
      for use, reproduction, or distribution of Your modifications, or
      for any such Derivative Works as a whole, provided Your use,
      reproduction, and distribution of the Work otherwise complies with
      the conditions stated in this License.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein shall supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or redistributing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or consequential damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or any and all
      other commercial damages or losses), even if such Contributor
      has been advised of the possibility of such damages.

   9. Accepting Warranty or Additional Liability. While redistributing
      the Work or Derivative Works thereof, You may choose to offer,
      and charge a fee for, acceptance of support, warranty, indemnity,
      or other liability obligations and/or rights consistent with this
      License. However, in accepting such obligations, You may act only
      on Your own behalf and on Your sole responsibility, not on behalf
      of any other Contributor, and only if You agree to indemnify,
      defend, and hold each Contributor harmless for any liability
      incurred by, or claims asserted against, such Contributor by reason
      of your accepting any such warranty or additional liability.

   END OF TERMS AND CONDITIONS''';

const String _playServices = r'''Google Play services client libraries are provided by Google LLC under the
Android Software Development Kit License: https://developer.android.com/studio/terms''';
