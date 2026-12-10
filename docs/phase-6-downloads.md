# المرحلة ٦ — التنزيل (FR-25 وFR-33)

## ما بُني

| الملف | الدور |
| --- | --- |
| `lib/services/download_source.dart` | عقد المصدر: `DownloadSource`، `DownloadProgress`، `DownloadUnavailable`، و`LocalFileDownloadSource` (مصدر يعرف مكان الملف المنزَّل) |
| `lib/services/mp3quran_source.dart` | المصدر الفعلي: mp3quran.net، بلا مفاتيح ولا مصادقة |
| `lib/services/download_manager.dart` | الطابور والحالات: `queued`/`running`/`paused`/`done`/`failed`، الحفظ في `SharedPreferences` تحت `downloads`، و`localPathFor`/`isDownloaded` |
| `lib/pages/downloads_page.dart` | شاشة الحالة: عدد المهام، حذف الكل، ولكل مهمة اسم السورة بالعربي ونسبتها وأزرارها، وشرح في الحالة الفاضية |
| `lib/pages/surah_page.dart` | زر التنزيل في المشغل للسورة والقارئ الحاليين، بحالاته الثلاث |
| `lib/page_manager.dart` | `_urlFor`: بيقرا الملف المنزَّل بدل الشبكة لما يكون موجود |

## المصدر: mp3quran.net

قرار مالك المشروع (١٠ ديسمبر ٢٠٢٦): **لا Quran Foundation ولا مفاتيح حساب**.
فهرس القراء `https://www.mp3quran.net/api/v3/reciters?language=ar`، وملف
السورة `<server><رقم بثلاثة أرقام>.mp3`. النداء الحقيقي المقيس: سورة الإخلاص
للقارئ مشاري العفاسي = 301 إلى `cdn.mp3quran.net` ثم 200، `audio/mpeg`،
354,155 بايت، وأول بايتات الملف `ID3`.

التخزين: `<مجلد التطبيق>/audio/<قارئ>/<سورة>.mp3` — داخل مخزن التطبيق الخاص،
ما بيتشاركش مع تطبيقات تانية.

## التشغيل بلا إنترنت

`PageManager._urlFor` بيسأل `DownloadManager.localPathFor` الأول: لو السورة
منزَّلة لنفس القارئ بيرجّع `Uri.file(...)`، وإلا بيروح للشبكة. يعني التنزيل
بقى معناه سماع فعلي بلا إنترنت، مش ملفات متخزنة بلا استعمال.

## إزاي المستخدم ينزّل

من المشغل: أيقونة التنزيل في الشريط العلوي. وهي بتوضّح الحالة (مش منزّلة،
دائرة تقدّم، أو علامة تم اللي بتفتح شاشة التنزيلات). الشاشة نفسها فيها شرح
ده في الحالة الفاضية.

## القيود

- التنزيل لأندرويد فقط (`DownloadManager.isSupported`): على الويب مفيش مخزن
  تطبيق خاص، فالشاشة تعرض ملاحظة بدل أزرار لا تعمل.
- مهمة واحدة شغالة في كل مرة حتى لا تزاحم الشبكة التشغيل.
- الاختبارات: `test/download_manager_test.dart` (الطابور والحالات)،
  `test/downloads_page_test.dart` (الشاشة)، و`test/download_offline_test.dart`
  (المسار المحلي وربطه بالتشغيل).
