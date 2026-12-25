<p align="right">
  <strong>العربية (الرئيسية)</strong> | <a href="README.en.md">English</a>
</p>

<p align="center">
  <a href="https://sammly.com/"><img src="assets/AppIcon-1024.png" width="120" alt="أيقونة تطبيق صمملي سبيس — Sammly Space"></a>
</p>

<h1 align="center">صمملي سبيس — Sammly Space</h1>

<p align="center"><strong>اعرف مساحتك بتروح فين.</strong></p>

<p align="center">
  تطبيق macOS أصلي (Swift / SwiftUI / AppKit / Swift Charts) مجاني ومفتوح المصدر لتحليل مساحة التخزين بوضوح وخصوصية كاملة — بدون Electron، بدون اتصال بالإنترنت، بدون تتبّع، وبدون أي حذف تلقائي للملفات.
</p>

<p align="center">
  <strong>منتج من صمملي — <a href="https://sammly.com">sammly.com</a></strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-0A84FF?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20Charts-F05138?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/badge/License-Apache--2.0-2EA44F?style=flat-square" alt="Apache-2.0">
  <img src="https://img.shields.io/badge/Privacy-100%25%20Local%20%26%20Private-16A34A?style=flat-square" alt="100% Local & Private">
</p>

---

## التحميل المباشر (الإصدار المستقر `v5.0.0`)

<p align="center">
  <a href="https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/Sammly-Space-5.0.0-macOS-Universal.dmg">
    <img src="https://img.shields.io/badge/⬇%20تحميل%20مباشر%20لـ%20macOS-(Sammly%20Space%20v5.0.0%20Universal%20DMG)-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="تحميل مباشر لـ Sammly Space">
  </a>
</p>

حمّل أحدث إصدار مستقر مباشرةً من صفحة [GitHub Release `v5.0.0`](https://github.com/SammlyCode/Sammly-Space/releases/tag/v5.0.0) (أو [آخر إصدار متاح](https://github.com/SammlyCode/Sammly-Space/releases/latest)):

| النظام | الحزمة | رابط التحميل المباشر | التحقق (SHA-256) |
| :--- | :--- | :--- | :--- |
| **macOS 14+** (Apple Silicon و Intel Universal) | صورة القرص `.dmg` | [`Sammly-Space-5.0.0-macOS-Universal.dmg`](https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/Sammly-Space-5.0.0-macOS-Universal.dmg) | [`.sha256`](https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/Sammly-Space-5.0.0-macOS-Universal.dmg.sha256) · [`SHA256SUMS.txt`](https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/SHA256SUMS.txt) |

> **إفصاح مهم حول التوقيع والتشغيل:**
> - هذه الحزمة مجانية ومفتوحة المصدر وموقّعة محليًا بتوقيع **ad-hoc (`-`)** وليست موثّقة سحابيًا لدى Apple (**Unnotarized**) لعدم استخدام حساب Apple Developer مدفوع.
> - **Apple Silicon (`arm64`):** تم البناء والاختبار والتحقق من جميع الاختبارات الـ 81 ولقطات Demo QA على Apple Silicon.
> - **Intel (`x86_64`):** تم تضمين معمارية `x86_64` داخل الملف الموحد (Universal Binary) وتأكيد سلامة الترجمة والدمج بـ `lipo`، **لكن لم يُختبر التشغيل الفعلي على جهاز Intel حقيقي.**

### خطوات التثبيت السريع والفتح لأول مرة على macOS

1. اضغط على رابط التحميل المباشر أعلاه لتنزيل ملف `Sammly-Space-5.0.0-macOS-Universal.dmg`.
2. *(اختياري وموصى به)* تحقق من سلامة الملف بمقارنة بصمة SHA-256 مع ملف `SHA256SUMS.txt`:
   ```bash
   shasum -a 256 ~/Downloads/Sammly-Space-5.0.0-macOS-Universal.dmg
   ```
3. افتح ملف الـ `.dmg` واسحب أيقونة **Sammly Space.app** إلى مجلد **Applications (التطبيقات)**.
4. **الفتح لأول مرة:** لأن التطبيق مفتوح المصدر وموقّع محليًا (غير موثّق من Apple)، يمنع macOS الحديث ظهور زر **Open Anyway** في رسالة التحذير الأولى. لفتحه بأمان بدون تعطيل حماية النظام، اختر أحد الخيارين التاليين:
   - **الخيار (1) — من إعدادات النظام:** اضغط **Done / تم** في الرسالة الأولى، ثم افتح **إعدادات النظام (System Settings) ← الخصوصية والأمان (Privacy & Security)** واضغط **Open Anyway / الفتح على أي حال** بجانب *Sammly Space.app* ثم أكّد الفتح.
   - **الخيار (2) — أمر Terminal السريع:** شغّل الأمر التالي مرة واحدة ثم افتح التطبيق كالمعتاد:
     ```bash
     xattr -dr com.apple.quarantine "/Applications/Sammly Space.app"
     ```
   - *تنبيه:* **لا** تعطّل Gatekeeper بالكامل، ولا يحتاج التطبيق إلى صلاحية `Full Disk Access`.

---

## نظرة على التطبيق

<p align="center">
  <img src="docs/screenshots/03-overview-arabic.png" alt="الشاشة الرئيسية بالعربية في صمملي سبيس" width="880">
</p>

<p align="center">
  <img src="docs/screenshots/02-overview-dark.png" alt="الشاشة الرئيسية بالوضع الداكن في صمملي سبيس" width="880">
</p>

> *جميع اللقطات مأخوذة من الوضع التجريبي (Demo Mode) ببيانات اصطناعية بالكامل ولا تحتوي على أي ملفات أو مسارات شخصية.*

---

## أبرز مميزات التطبيق

- **تنظيف آمن ومباشر (`Smart Clean` + `Trash` + `App Uninstaller` + `Startup Items`):** تنظيف الكاشات المؤكدة القابلة لإعادة التوليد وإزالة التطبيقات وبقاياها وإدارة `LaunchAgents` ونقل الملفات الكبيرة/المكررة إلى سلة المهملات بعد تأكيد صريح وقياس فعلي للمساحة المحرّرة.
- **محرك فحص Darwin متوازٍ (أسرع 13.5×):** يعتمد على POSIX `opendir`/`readdir` و`fts_open` و`lstat` بالتوازي عبر `DispatchQueue.concurrentPerform` (تقليص فحص 4,000 ملف من `1005.4 ms` إلى `74.6 ms`!).
- **الوضع الحقيقي افتراضيًا مع تبديل فوري:** يفتح التطبيق دائمًا على **الوضع الحقيقي (Real Mode)** لقراءة سعة قرص الماك الفعلية تلقائيًا وتفعيل زري `Quick Scan` و`Analyze Folder` فورًا، ويبقى الوضع التجريبي اختياريًا مع شارة قابلة للضغط وبانر واضح للعودة للفحص الحقيقي بضغطة واحدة.
- **تصميم زجاجي أصلي لـ macOS (Frosted Glass / Vibrancy):** واجهة `NSVisualEffectView` أصلية (`.behindWindow`) مع بطاقات `.regularMaterial` وحدود مضيئة رفيعة `1px` متباينة في الوضعين الداكن والفاتح، مع رجوع تلقائي لخلفية مصمتة عند تفعيل `Reduce Transparency` أو `Increase Contrast`.
- **تحليل APFS دقيق ومنفصل:** يقرأ بنية حاوية APFS مباشرةً عبر `diskutil apfs list -plist` لعرض بيانات القرص، وأحجام النظام، والمحجوز (`Overhead`)، والمساحة الحرة بدقة — بشكل منفصل تمامًا عن توزيع المجلدات المختارة.
- **أين ذهبت مساحتي؟ (Space Growth):** يقارن بين لقطتين متوافقتين فقط (نفس القرص والجذور والاستبعادات ونوع الفحص والعمق) مع توضيح المدة الزمنية الحقيقية، والفصل بين العناصر الجديدة والمختفية وغير المقاسة، وقائمة **أكبر التغييرات** مع خيار تجاهل قابل للتراجع.
- **هدف المساحة الذكي (Space Goal):** شريط تقدّم واضح لمتابعة هدفك للمساحة الحرة (مثلًا 120 GB) مع مؤشر حالة القرص وتوقّع محلي لمعدل التغيّر اليومي والأسبوعي.
- **مستكشف المساحة التفاعلي (Storage Explorer):** ثلاث طرق عرض متكاملة: خريطة مربعات (**Treemap**)، ومخطط حلقي من مستويين (**2-Level Sunburst** مع تسمية دقيقة عند وجود مستوى واحد)، وقائمة قابلة للفرز — مع لوحة تفاصيل فورية، ومسار تنقل (`Breadcrumbs`)، وزر رجوع، وإبقاء المسارات اللاتينية بترتيب LTR داخل الواجهة العربية RTL.
- **الملفات الكبيرة والمكررة (SHA-256):** يكتشف الملفات الكبيرة والنسخ المكررة بالتحقق الفعلي ببصمة `SHA-256` عند الطلب فقط، مع احتساب كل ملف مرة واحدة عبر `(st_dev, st_ino)` واحترام حدود الروابط الصلبة والملفات غير المحمّلة من iCloud.
- **حارس المشاريع وأدوات الذكاء الاصطناعي:**
  - يجمّع فروع العمل المرتبطة (`Git Worktrees`) تحت المشروع الأصلي بهوية `--git-common-dir` ويعرض معاينة فقط لاقتراحات تنظيم الملفات السائبة بدون أي تعديل.
  - يرصد أدوات الذكاء الاصطناعي المحلية (مثل Ollama وCodex وAntigravity وCursor وVS Code وLM Studio) ويفصل بين الكاش/النماذج القابلة لإعادة التنزيل وبين بيانات المستخدم المحمية، ويعرض الخدمات المحلية بوضوح بدون تشغيلها.
- **مخطط التنظيف الذكي (قراءة فقط):** يرتّب فرص التوفير المحتملة حسب درجة الأمان، مع حماية صارمة لحدود المسارات (`/tmp/App` لا يطابق `/tmp/Apple`) وحماية المجلدات التي تحتوي على عناصر حساسة، وبدون أي حذف تلقائي.
- **شريط القوائم (Menu Bar):** متابعة فورية للمساحة المتاحة عبر قراءة `statfs` خفيفة، مع أزرار سريعة لـ **فحص سريع** و**تحليل مجلد** واحد وفتح اللوحة الرئيسية.
- **الخصوصية والتصدير المنقّح والعمل المحلي 100%:**
  - كل التقارير القابلة للمشاركة (JSON وCSV) تمر عبر قائمة حقول مسموحة ومنقّحة افتراضيًا (`SanitizedExportReport`) حتى لو كان وضع إخفاء الشاشة مغلقًا.
  - التصدير غير المنقّح يتطلب إجراءً صريحًا وتأكيدًا بعد تحذير واضح.
  - سياسة استبعاد موحدة تمنع الدخول للمجلدات المستبعدة أو فتح الملفات الحساسة (مثل `.env` والمفاتيح الخاصة) قبل لمس محتواها.
  - واجهة ثنائية اللغة (عربي RTL / إنجليزي LTR) مع دعم الوضع الداكن والفاتح وتقليل الحركة (`Reduce Motion`).

---

## لقطات إضافية من التطبيق

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/05-storage-treemap.png" alt="مستكشف المساحة — Treemap"><br>
      <sub><b>مستكشف المساحة (Treemap)</b></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/06-storage-sunburst.png" alt="مستكشف المساحة — Sunburst"><br>
      <sub><b>مستكشف المساحة (2-Level Sunburst)</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/07-space-growth.png" alt="تتبع نمو المساحة"><br>
      <sub><b>المساحة راحت فين؟ (Space Growth)</b></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/08-ai-tools.png" alt="مراقب أدوات الذكاء الاصطناعي"><br>
      <sub><b>أدوات الذكاء الاصطناعي (AI Tools)</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/09-projects.png" alt="المشاريع وحارس بيئات العمل"><br>
      <sub><b>المشاريع وبيئات العمل (Projects &amp; Workspace Guard)</b></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/16-settings-about-arabic.png" alt="الإعدادات وحول التطبيق بالعربية"><br>
      <sub><b>الإعدادات وعن التطبيق (بالعربية)</b></sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="docs/screenshots/04-menubar-popover.png" alt="شريط القوائم في صمملي سبيس" width="380"><br>
  <sub><b>شريط القوائم السريع (Menu Bar Popover)</b></sub>
</p>

---

## كيفية الاستخدام والتعامل مع التطبيق

### 1. الإعداد الأول والوضع التجريبي (Demo Mode)
عند التشغيل لأول مرة، ستظهر لك شاشة ترحيب من 5 خطوات:
- اختر اللغة (**لغة النظام** / **العربية** / **English**).
- اختر أسلوب استخدامك للجهاز (يُخصّص الأقسام الظاهرة فقط ويمكن تغييره في أي وقت).
- أضف المجلدات التي ترغب في تحليلها فقط (لا يطلب التطبيق صلاحية Full Disk Access).
- يمكنك اختيار **تصفح ببيانات تجريبية (Demo Data)** لاستكشاف جميع الشاشات ببيانات وهمية معزولة تمامًا عن سجل فحوصاتك الحقيقية.

### 2. الفحص السريع مقابل الفحص الشامل
- **فحص سريع (Quick Scan):** يفحص المجلدات المختارة بسرعة لتحديث الإحصاءات الرئيسية وتغذية المستكشف بأقل مجهود.
- **فحص شامل (Full Scan):** ينفّذ مسحًا أعمق للشجرة الداخلية ويبحث عن الملفات الكبيرة لتقديم صورة تفصيلية لمقارنة النمو والتخطيط للتنظيف.

### 3. تحليل مجلد واحد من شريط القوائم (Menu Bar)
من أيقونة **صمملي سبيس** في شريط القوائم العلوي بالماك:
- اضغط **فحص سريع** لتحديث القراءة دون فتح النافذة الكاملة.
- اضغط **تحليل مجلد (Analyze Folder)** لاختيار أي مجلد منفرد وفحصه في جلسة فحص لمرة واحدة (One-Shot) آمنة وقابلة للإلغاء دون التأثير على جذورك الدائمة.

### 4. قراءة تقارير النمو والملفات المكررة
- من قسم **المساحة راحت فين؟ (Space Growth):** اختر فترة المقارنة (`Previous` / `24h` / `7d` / `30d`). سيقارن التطبيق فقط بين اللقطات المتوافقة، ويعرض **التوقعات المحلية** و**أكبر التغييرات** (مع زر لإخفاء/تجاهل أي عنصر والتراجع لاحقًا).
- من قسم **الملفات الكبيرة والمكررة:** اضغط لبدء فحص **SHA-256** عند الحاجة فقط؛ يتجاهل المحرك تلقائيًا المسارات المستبعدة والملفات الحساسة، ويوضح أن الكتل المشتركة (APFS CoW) قد تجعل التوفير الفعلي أقل من الحجم الظاهري عند الحذف.

### 5. تفعيل وضع المطورين (Developer Mode)
- الأقسام المتخصصة للمطورين (**أدوات الذكاء الاصطناعي**، **المشاريع وبيئات العمل**، **بيئات التطوير**، **الخدمات المحلية**) تظهر تلقائيًا إذا اخترت نمط استخدام برمجي أثناء الإعداد الأول، أو يمكنك تشغيل/إيقاف **وضع المطورين** في أي وقت من **الإعدادات (Settings)**.
- لتصدير تقرير للمشاركة: افتح **الإعدادات ← التصدير (Export)** واختر تصدير JSON أو CSV المنقّح افتراضيًا.

---

## الخصوصية والأمان

- **صفر** طلبات شبكة أو اتصال سحابي.
- **صفر** تتبّع أو تحليلات (Telemetry) أو إعلانات أو حسابات.
- **صفر** حذف أو تعديل تلقائي لملفاتك أو مستودعات Git.
- تخزين محلي محدود داخل `~/Library/Application Support/Sammly Space/` (بصلاحيات `0600`) ويمكن مسحه بالكامل في أي وقت من الإعدادات.
- راجع [سياسة الخصوصية](PRIVACY.md) و[سياسة الأمان](SECURITY.md) و[مصفوفة الدعم](docs/SUPPORT-MATRIX.md).

---

## البناء من السورس (للمطورين)

لا يحتاج التطبيق إلى Xcode الكامل أو أي مكتبات خارجية (`npm`/`pip`/Swift Packages) — فقط macOS 14+ وApple Command Line Tools:

```bash
# البناء الآمن داخل .build/ فقط (لا يلمس أي تطبيق مثبت)
./scripts/build.sh

# تشغيل اختبارات الـ Regression الـ 81
# (راجع docs/TESTING.md للتفاصيل الكاملة)

# بناء حزمة التوزيع الكاملة Universal DMG + SHA256SUMS.txt داخل dist/
./scripts/package-release.sh
```

## الوثائق

- [النسخة الإنجليزية (English README)](README.en.md)
- [دليل البناء من المصدر](docs/BUILDING.md)
- [دليل الاختبارات](docs/TESTING.md)
- [مصفوفة الدعم](docs/SUPPORT-MATRIX.md)
- [البنية الهندسية](docs/ARCHITECTURE.md)
- [سجل التغييرات](CHANGELOG.md)
- [سياسة الخصوصية](PRIVACY.md)
- [سياسة الأمان](SECURITY.md)
- [الرخصة (Apache-2.0)](LICENSE)

---

<p align="center">
  <strong>منتج من صمملي لحلول الأعمال التقنية — <a href="https://sammly.com">sammly.com</a></strong><br>
  <sub>متاح مجانًا ومفتوح المصدر تحت رخصة Apache-2.0.</sub>
</p>
