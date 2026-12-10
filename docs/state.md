# حالة البناء (state)

## compileSdk = 37

| البند | القيمة |
| --- | --- |
| التاريخ | ١٠ ديسمبر ٢٠٢٦ |
| التغيير | `compileSdk` في `android/app/build.gradle.kts` من `flutter.compileSdkVersion` (36) إلى 37 |
| السبب | `flutter_local_notifications` (FR-31) يُترجم ضد Android SDK 37، وبناء APK كان يتوقف عليها |
| هل المنصة حقيقية | نعم: `platforms;android-37.0` إصدار مستقر (revision 2) في `sdkmanager --list`، وليست preview |
| الأثر | بناء الويب غير متأثر؛ بناء APK يحتاج تنزيل منصة 37 (يعمله الـworkflow) |

## بناء APK على GitHub Actions

| البند | القيمة |
| --- | --- |
| الملف | `.github/workflows/android.yml` |
| متى يعمل | عند push على أي فرع يبدأ بـ`tarteel/`، أو يدويًا |
| ما ينتج | `flutter test` ثم `app-debug.apk` مرفوعًا كـartifact باسم `tarteel-debug-apk` |
| سبب وجوده | جهاز التاسك لا يستطيع بناء APK (رام 2 جيجا، Gradle daemon يُقتل)، وتجربة الويدجت تحتاج جهازًا حقيقيًا |

## مصدر التنزيل الصوتي (FR-25 / FR-33)

| البند | القيمة |
| --- | --- |
| التاريخ | ١٠ ديسمبر ٢٠٢٦ |
| التغيير | `ContentSyncSource` (كان يرمي `DownloadUnavailable` لغياب مفاتيح Quran Foundation) استُبدل بـ`Mp3QuranSource`، وسُجّل في `service_locator.dart` |
| السبب | أحمد رفض أن تحتاج التنزيلات موافقة أو مفاتيح حساب؛ التنزيل يصير من mp3quran.net مباشرة |
| التحقق الحقيقي | `dart run tool/verify_mp3quran.dart` — فهرس القراء 200، خادم القارئ 163، الملف 200 بحجم ٢١٣٧٤٤ بايت وترويسة `ID3`، والمصدر نزّل نفس الحجم إلى القرص |
| الاختبارات | `test/mp3quran_source_test.dart` ٦ اختبارات: بناء الرابط، قراءة الفهرس، الخادم الاحتياطي، التنزيل الكامل مع التقدم، رمز غير ناجح، الإلغاء يحذف الملف |

## عناوين أقسام الأذكار بالعربية (FR-28)

| البند | القيمة |
| --- | --- |
| التاريخ | ١٠ ديسمبر ٢٠٢٦ |
| التغيير | `lib/consts/azkar_titles_ar.dart` (١٣٤ عنوانًا) + `AzkarSection.arabicTitle` و`displayTitle` + عرض العنوان العربي في القائمة وشاشة القسم، والاسم الإنجليزي الأصلي سطر إسناد صغير تحته |
| السبب | قرار أحمد: تُعرَّب العناوين ترجمة أمينة للمعنى، ويبقى اسم القسم الأصلي إسنادًا |
| ما لم يُلمس | نصوص الأذكار ونقلها وترجماتها كما هي حرفيًا من المصدر (CC BY 4.0) |
| الاختبارات | `test/azkar_repository_test.dart` +٣، `test/azkar_pages_test.dart` +٢ |

## إسنادات «عن التطبيق» (البند ٢٥)

| البند | القيمة |
| --- | --- |
| التاريخ | ١٠ ديسمبر ٢٠٢٦ |
| التغيير | فقرتان جديدتان: «إسناد الأذكار» (SakinaDevGroup) و«إسناد التلاوات» (mp3quran.net + رابط الشروط)، ورفع `kQuranTextFromTanzil` إلى `true` فظهرت فقرة إسناد تنزيل |
| السبب | سجل الأصول كان يذكر هذه الإسنادات، ولم تكن ظاهرة في الشاشة فعليًا؛ وسياسة mp3quran المنشورة تُقرأ في التطبيق نفسه |
| التحقق | `test/about_links_test.dart` ٤ اختبارات |
## حالة التسليم (١٠ ديسمبر ٢٠٢٦، ٣:٤٠ م)

أي وكيل جديد يكمّل من هنا. الفرع `tarteel/phase-0-baseline` على fork المستخدم
`https://github.com/ahmed-sanosy-dev/Quranify-App`. البيئة: `source /downloads/sdk/env.sh`،
والمشروع في `/downloads/work/Quranify-App`.

### ما خلص على الفرع

| البند | الحالة | الملفات |
| --- | --- | --- |
| FR-26 المصحف | خلص | `lib/pages/mushaf_page.dart`، `mushaf_surah_page.dart`، `assets/quran/*` |
| FR-27 البحث | خلص | بحث في `lib/pages/surahs_page.dart`، أرقام عربية في `lib/helper/arabic_numbers.dart` |
| FR-28 الأذكار | خلص: عناوين الأقسام معرّبة مع سطر الإسناد الإنجليزي (كوميت `dd4a99a`) | `lib/pages/azkar_page.dart`، `lib/consts/azkar_titles_ar.dart`، `assets/azkar/*` |
| FR-29 السبحة | خلص | `lib/pages/tasbih_page.dart`، `lib/services/tasbih_state.dart` |
| FR-30 الختمة | خلص | `lib/services/khatma_plan.dart`، `lib/pages/khatma_page.dart`، `assets/quran/divisions.json` |
| FR-31 تذكير الورد | خلص (تصحيح تباين منتقي الوقت اتعمل) | `lib/services/reminder_*.dart` |
| FR-33 التنزيلات | المصدر اتحوّل لـmp3quran واتحقّق بنداء حقيقي | `lib/services/mp3quran_source.dart`، `tool/verify_mp3quran.dart` |
| FR-25 حالة التنزيل | خلص: شروط إعادة التوزيع ومصدر الصوت موثّقين في سجل الأصول (كوميت `e41bec0`) | `docs/asset-register.md`، `docs/state.md` |
| FR-34 الودجت | الكود خلص، **محتاج تحقق على جهاز حقيقي** | `android/app/src/main/.../TarteelWidgetProvider.kt`، `res/layout/tarteel_widget.xml` |
| FR-32 | **مستبعد بقرار أحمد: ما يتبناش نهائي** | — |

آخر كوميت قبل كتابة القسم: `1f23e0b` (بعد `e41bec0` و`dd4a99a` اللي دفعهم وكيل تاني على نفس الفرع). بوابات آخر تشغيل: `flutter test` → exit 0،
`00:37 +125: All tests passed!`؛ `flutter analyze` → exit 1، ٤٩ ملاحظة كلها info
(ترحيل `material_ui` المؤجّل + `avoid_print` في سكربت التحقق).

### القرارات اللي اتنفذت (لا يُعاد السؤال عنها)

1. **الختمة**: وحدات جزء/صفحة/آية بأهداف ٣٠/٦٠٤/٦٢٣٦ (قرار أحمد، منقول عبر الأم في الرسالة 90543616).
2. **التنزيلات**: mp3quran.net مباشرة، بلا بيانات اعتماد ولا موافقة مستخدم، بدل Content Sync
   اللي كان محتاج مفاتيح Quran Foundation. التوثيق في `docs/asset-register.md` قسم «التلاوات الصوتية».
3. **عناوين أقسام الأذكار**: تتعرب بترجمة أمينة للمعنى، واسم القسم الإنجليزي الأصلي يفضل
   سطرًا صغيرًا تحت العنوان أو في «عن التطبيق» كإسناد. (قرار الأم ١٥:١٩، بدل سؤال أحمد)
4. **شروط إعادة توزيع التلاوات**: التوثيق شغل الوكيل نفسه — يدوّر على الشروط، يوثّقها في سجل
   الأصول، ويحدد مصدر الصوت النهائي بقراره.
5. **النسخة النهائية**: release split-per-abi آخر خطوة، مع حجم كل ملف ولينك الـartifact.
   مطلوب بناء release واحد فقط؛ النسخة الحالية للتجربة مش مطلوبة من أحمد.

### اللي لسه

- مفيش بند محتوى متبقّي: ٢٥ و٢٨ خلصوا على الفرع في `e41bec0` و`dd4a99a`.
- FR-34: تحقق الودجت على جهاز حقيقي بعد بناء release.
- النسخة النهائية: `flutter build apk --release --split-per-abi` على GitHub Actions (الجهاز المحلي
  ما يقدرش: Gradle daemon بيتقتل عند ٢ جيجا رام)، ونشر الأحجام واللينك.

### قواعد ثابتة للشغل

- كل رقم في تقرير لازم يطلع من أمر اتشغّل فعلًا، وكل بوابة تُقال «نجحت» لازم معاها exit code.
- لا مفاتيح ولا كلمات مرور في أي ملف أو رسالة.
- الكتابة على GitHub من الـfork بس.
- نص القرآن والأذكار يُنسخ حرفيًا من مصدر موثّق، ممنوع أي صياغة من عند الوكيل.
- الصور بـDPR 3، والأرقام المقيسة تتبعت معاها.

## خط العناوين: Reem Kufi كان يرسم خطًا قاطعًا (١٠ ديسمبر ٢٠٢٦)

| البند | القيمة |
| --- | --- |
| العيب | كل عنوان عربي كان يُعرض بخط أفقي رفيع يقطع الكلمة، في الشريط وفي عناوين الأقسام |
| التشخيص | ليس من الكود: لا يوجد `TextDecoration` في المشروع غير underline. ظهر في مسارين مستقلين (بناء الويب وFlutter). وعند عرض النص بملف `ReemKufi[wght].ttf` الأصلي من Google Fonts في Chrome ظهر نفس الخط، وبخط IBM Plex Sans Arabic لم يظهر — فالعيب في ملفات Reem Kufi نفسها لا في توليدنا للنسخ الثابتة ولا في الثيم |
| الإصلاح | `TarteelTokens.headingFontFamily` من `ReemKufi` إلى `IBMPlexSansArabic` (SemiBold). ملفات Reem Kufi باقية في `assets/fonts` ولم تُحذف |
| التحقق | صورة قائمة الأذكار بكثافة ٣ بعد الإصلاح: العناوين نظيفة بلا خط (`/downloads/shots/azkar-list.png`) |
| الأثر | شكل العناوين تغيّر: خط النصوص نفسه بوزن أثقل. يُعاد النظر لو وصلت نسخة سليمة من Reem Kufi |

## نسخة التوزيع والتوقيع (لازم تُقال لأحمد مع الـAPK)

| البند | القيمة |
| --- | --- |
| الـworkflow | `.github/workflows/android.yml` — job `release-apk` يبني `flutter build apk --release --split-per-abi` ويرفع `tarteel-release-apk` |
| الملفات الناتجة | `app-armeabi-v7a-release.apk`، `app-arm64-v8a-release.apk`، `app-x86_64-release.apk` (أحجامها في ملخص التشغيل على Actions) |
| التوقيع | مفتاح **debug**: لا يوجد keystore في الريبو ولا في أسرار Actions (ممنوع أي مفتاح في ملف). النسخة تُثبَّت وتعمل، وغير صالحة للنشر على Google Play |
| قبل التثبيت | يمسح أي نسخة قديمة مثبَّتة، لأن توقيع CI يتغيّر مع كل بناء (مفتاح debug يُولَّد جديدًا على كل runner) فالتحديث فوق القديم يفشل |
| الجهاز | arm64-v8a هو المناسب لأغلب هواتف أندرويد الحديثة؛ armeabi-v7a للأجهزة القديمة 32-بت |

## نسخة ١.٠.١ — ما تغيّر (١٠ ديسمبر ٢٠٢٦)

| البند | القيمة |
| --- | --- |
| تعليق فتح التطبيق | `lib/services/boot.dart` `safeInitAudioService`: مهلة ٨ ثوانٍ وtry/catch وبديل `BaseAudioHandler`، و`main.dart` ينادي `WidgetsFlutterBinding.ensureInitialized()` قبل التهيئة. الملف: `050008d` |
| رسالة الويدجت | رسالة الإعدادات تُبنى على `defaultTargetPlatform == TargetPlatform.android` بدل خاصية مدعومة في Web فقط |
| أصوات المشغّل | أربعة أصوات ظاهرة: مطر، مواج، نار، طيور (`lib/consts/sounds.dart`). thunder.mp3 باقٍ غير مستعمل |
| عدّاد الأذكار | `lib/services/azkar_progress.dart` (مفتاح `azkarProgress`): عدّاد لكل ذكر وعلامة «تم»، يُحفظ على الجهاز مثل التسبيح. الواجهة في `lib/pages/azkar_page.dart` |
| مدخل الختمة | بطاقة «الختمة» أعلى الرئيسية تحت «آخر ما شغّلت» تفتح شاشة الختمة، ومعها مسار إنشاء من ثلاثة خطوات (الوحدة ← الهدف ← البداية) وزر «إنشاء ختمة» |
| الصور | `test/shots/shots_test.dart` يولّد `home-khatma.png` و`azkar-counter.png` و`khatma-create.png` بمقاس ٣٩٠×٨٤٤ منطقي |

## المصحف بالصفحات (١٠ ديسمبر ٢٠٢٦)

| البند | القيمة |
| --- | --- |
| التقسيم | `lib/services/mushaf_pages.dart` يبني ٦٠٤ صفحة من `assets/quran/divisions.json` (مواضع بداية كل صفحة من Tanzil). كل آية تظهر في صفحة واحدة، ولكل صفحة رقم الجزء، واسم السورة وبسملتها من الأصل نفسه |
| الشاشة | `lib/pages/mushaf_pages_page.dart`: `PageView` بالصفحات، عنوان السورة عند مطلعها، أرقام الآيات بالأرقام العربية، شريط سفلي فيه الجزء والصفحة |
| التنقل | قفز برقم الصفحة (يقبل الأرقام العربية) وقفز بشبكة الأجزاء الـ٣٠، والقلب بين الصفحات بالسحب (يمين = الصفحة التالية في RTL) |
| المدخل | زر «صفحات» في شريط فهرس المصحف (`mushaf_page.dart`) |
| الاختبارات | `mushaf_pages_service_test.dart` (٦) و`mushaf_pages_page_test.dart` (٤): ٦٠٤ صفحة بلا نقص أو تكرار، آية الكرسي صفحة ٤٢، القلب للصفحة ٢، القفز بالجزء ٣٠ وبالصفحة ٤٢ |
| الصورة | `test/shots/mushaf-page42.png` بمقاس ٣٩٠×٨٤٤ |

