# سجل الأصول — ترتيل

هذا السجل يوثّق كل أصل مرفق في التطبيق: المصدر، والترخيص، وتاريخ التحقق، والقرار.
الوسوم المذكورة أدناه مقروءة من داخل الملف نفسه بأمر `ffprobe` على نسخة المستودع، وليست منقولة من أي مصدر خارجي.

## قاعدة الاستخدام

قرار مالك المنتج (أحمد السنوسي) بتاريخ 9 ديسمبر 2026 (رسالته 85074685): ملفات الأصوات الموجودة في المستودع مرخَّصة ومسموح استخدامها في الاستخدام الشخصي والعام. لا يُستبدل أي ملف صوتي موجود، ولا يُحذف من المستودع.

القرار المنفصل عن الواجهة (9 ديسمبر 2026): المطر والمواج فقط هما اللذان يظهران في التطبيق، وباقي الأصوات تختفي من الواجهة مع بقاء ملفاتها في المستودع.

## أصوات الطبيعة (assets/audio)

| الملف | الحجم (بايت) | المدة (ثانية) | الوسوم الموجودة في الملف | الظهور في الواجهة | القرار | تاريخ التحقق |
| --- | --- | --- | --- | --- | --- | --- |
| rain.mp3 | 6,324,950 | 157.99 | title=«Rain and storm 2»، artist=«Sound Effects»، genre=«Blues»، bit_rate=320260 | يظهر (المطر) | يبقى ويعمل، بلا استبدال | 9 ديسمبر 2026 |
| beach.mp3 | 7,274,551 | 181.69 | title=«Beach Waves»، artist=«Sound Effects»، encoder=«Lavf58.76.100»، bit_rate=320307 | يظهر (المواج) | يبقى ويعمل، بلا استبدال | 9 ديسمبر 2026 |
| birds.mp3 | 927,893 | 33.06 | title=«Birds singing in a forest»، album=«Scottish Forest Sounds»، artist=«Chosic»، copyright=«BurghRecords»، encoded_by=«Switch © NCH Software»، encoder=«Sonny Fascia»، genre=«Abstract»، date=2019 | مخفي | يبقى في المستودع بلا ظهور في الواجهة | 9 ديسمبر 2026 |
| fire.mp3 | 2,049,338 | 50.93 | title=«Fire crackles»، artist=«Sound Effects»، date=2021-03-17؛ ومن XMP: CreatorTool=Adobe Premiere Pro 2019.1، والملفات المصدر «ES_Fire Crackles 1/2 - SFX Producer.wav»، وحقل الحقوق «2014 Pro Sound Effects (Blastwave FX) http://www.prosoundeffects.com» | مخفي | يبقى في المستودع بلا ظهور في الواجهة | 9 ديسمبر 2026 |
| thunder.mp3 | 740,544 | 18.41 | title=«thunder»، bit_rate=321779 | مخفي (وغير مذكور أصلًا في lib/consts/sounds.dart) | يبقى في المستودع بلا ظهور في الواجهة | 9 ديسمبر 2026 |

الأساس القانوني في هذا السجل هو تأكيد مالك المنتج، وليس تحليلًا مني للوسوم. الوسوم مسجَّلة كما هي لأنها الدليل المتاح داخل المستودع، وبعضها يحمل اسم منتج تجاري أو ناشر؛ ولذلك تُقرأ مع تأكيد المالك لا بدلًا منه.

## الخطوط (assets/fonts)

اتجاه «سكينة» المعتمد من أحمد في 9 ديسمبر 2026 يحدد خطين: Reem Kufi للعناوين وأسماء السور، وIBM Plex Sans Arabic للنصوص. الخطوط مضمّنة داخل التطبيق (لا تُحمَّل من الإنترنت وقت التشغيل).

| الملف | الحجم (بايت) | المصدر | الترخيص | القرار | تاريخ التحقق |
| --- | --- | --- | --- | --- | --- |
| ReemKufi-Regular.ttf | 89,104 | https://github.com/google/fonts/tree/main/ofl/reemkufi — نسخة ساكنة (wght=400) مولَّدة من الملف المتغير `ReemKufi[wght].ttf` بأداة fontTools 4.65.0 | OFL 1.1 — النص الكامل في assets/fonts/OFL-ReemKufi.txt. الاسم المحجوز في الرخصة هو «Josefin Sans» وليس «Reem Kufi»، والنسخ المولَّدة تبقى تحت OFL | مضمّن ويعمل: أوزان العناوين | 9 ديسمبر 2026 |
| ReemKufi-Medium.ttf | 89,280 | نفس المصدر — نسخة ساكنة (wght=500) | OFL 1.1 (نفس الملف) | مضمّن ويعمل | 9 ديسمبر 2026 |
| ReemKufi-Bold.ttf | 89,092 | نفس المصدر — نسخة ساكنة (wght=700) | OFL 1.1 (نفس الملف) | مضمّن ويعمل | 9 ديسمبر 2026 |
| IBMPlexSansArabic-Regular.ttf | 235,924 | https://github.com/google/fonts/tree/main/ofl/ibmplexsansarabic | OFL 1.1 — النص الكامل في assets/fonts/OFL-IBMPlexSansArabic.txt. الاسم المحجوز «Plex» والملف غير معدَّل | مضمّن ويعمل: النص الأساسي | 9 ديسمبر 2026 |
| IBMPlexSansArabic-Medium.ttf | 242,100 | نفس المصدر | OFL 1.1 (نفس الملف) | مضمّن ويعمل | 9 ديسمبر 2026 |
| IBMPlexSansArabic-SemiBold.ttf | 244,616 | نفس المصدر | OFL 1.1 (نفس الملف) | مضمّن ويعمل | 9 ديسمبر 2026 |

ملاحظة على التوليد: ملف Reem Kufi في مستودع Google Fonts متغير فقط، وFlutter لا يطبّق محور الوزن تلقائيًا، فتم توليد ثلاث نسخ ساكنة منه محليًا. الملف المتغير الأصلي لم يُرفق في المستودع، والنسخ الساكنة هي المضمّنة. مجموع الخطوط الستة = 990,116 بايت.

## الصور والرسوم المتحركة

قرار المرحلة 2 (9 ديسمبر 2026): لا يبقى في التطبيق أي أصل يحمل هوية Quranify القديمة أو صور تسويقية أو رسوم متحركة غير مستخدمة. الباقي الآن ملفان فقط، وكلاهما بلا مصدر موثَّق، ومسجَّل كبند مفتوح.

### أصول باقية

قرار أحمد في 9 ديسمبر 2026: «مفيش ترخيص موثق = مفيش أصل في التطبيق». لذلك استُبدل الأصلان المجهولان بأصلين من عندنا بنفس لوحة «سكينة»، والقرار مسجَّل هنا.

| الملف | الحجم (بايت) | مكان الاستخدام | المصدر | الترخيص | القرار | تاريخ التحقق |
| --- | --- | --- | --- | --- | --- | --- |
| `assets/images/tarteel-frame.png` | 6,732 | `lib/components/surah_shapes.dart` و`lib/components/surah_tile.dart` — إطار زخرفي حول رقم السورة في كل أشكال قائمة السور | تصميم داخلي: نجمة ثمانية مرسومة بأمر Python على شبكة 192×192 مع تصغير LANCZOS، والسكربت `gen.py` محفوظ في `/downloads/work/gen` | عمل أصلي لنا، لا طرف ثالث | بديل عن `frame.png` القديم. اللون يأتي من `TarteelTokens` عبر `ColorFilter` في الكود، فالملف أحادي اللون | 9 ديسمبر 2026 |
| `assets/images/tarteel-cover.jpg` | 74,783 | `lib/pages/surah_page.dart` و`lib/components/player_shapes.dart` و`lib/components/modal_sheet_player.dart` — غلاف المشغّل في كل أشكاله | تصميم داخلي: نجمة ثمانية متراكزة وتدرّج من `#0A1219` إلى `#123037`، 1024×1024، بلا أي نص أو رسم قرآني | عمل أصلي لنا، لا طرف ثالث | بديل عن `quran.jpg` القديم | 9 ديسمبر 2026 |

`quran.jpg` و`frame.png` حُذفا من المستودع في 9 ديسمبر 2026 بناءً على قرار أحمد، ولم يبقَ في التطبيق أي أصل مجهول المصدر.

### أصول محذوفة في المرحلة 2

| الملف | الحجم (بايت) | المسار قبل الحذف |
| --- | --- | --- |
| `rain_animation.gif` | 7,589,848 | assets/animations/rain_animation.gif |
| `Quranify Banner.png` | 128,781 | assets/images/Quranify Banner.png |
| `mosque.jpg` | 1,543,587 | assets/images/mosque.jpg |
| `1.png` | 1,411,101 | assets/images/play_store_screenshots/1.png |
| `2.png` | 1,320,723 | assets/images/play_store_screenshots/2.png |
| `3.png` | 1,421,678 | assets/images/play_store_screenshots/3.png |
| `4.png` | 840,730 | assets/images/play_store_screenshots/4.png |
| `5.png` | 771,868 | assets/images/play_store_screenshots/5.png |
| `1.png` | 1,337,795 | assets/images/play_store_screenshots/Quranify Play Store/1.png |
| `4.png` | 840,730 | assets/images/play_store_screenshots/Quranify Play Store/4.png |
| `5.png` | 771,868 | assets/images/play_store_screenshots/Quranify Play Store/5.png |

حُذف كذلك مجلد `assets/icons/` بالكامل: 13 ملفًا بمجموع 906,694 بايت، كلها أيقونات الهوية القديمة (whiteOnPurple / greenOnWhite / purpleOnWhite / heart) ولا شيء منها مُشار إليه في `lib/` بعد استبدال الأيقونة والشاشة الافتتاحية. أُزيل معه سطر `assets/icons/` من `pubspec.yaml`، وحُذفت حزمتان لم تعودا مستخدمتين: `flutter_launcher_icons` و`flutter_donation_buttons`. ملف `lib/pages/sound_page.dart` (0 بايت) حُذف أيضًا لأنه ملف فارغ بلا مُشار إليه.

حجم `assets/` بعد المرحلة 2: 21 ميجابايت (منها 17 ميجابايت أصوات، 996 كيلوبايت خطوط، 1.6 ميجابايت صور، 428 كيلوبايت شاشة البداية).

## أيقونة التطبيق وشاشة البداية

حُدِّث هذا القسم في المرحلة 2. في المرحلة 1 لم تُلمس الأيقونة بطلب صريح من أحمد (9 ديسمبر 2026) لأنه كان يجهّز خيارات. ثم سلَّم حزمة «مَدّ» الجاهزة (`tarteel-madd-code-ready-f9776a39.zip`، 57 ملفًا: README وASSETS.md ومصادر SVG/PDF)، وطلب تركيبها دون انتظار موافقة، مع إصلاح الوضع النهاري في نفس الدورة.

| الأصل | المصدر | القرار | تاريخ التحقق |
| --- | --- | --- | --- |
| أيقونة أندرويد (`android/app/src/main/res/mipmap-*/`, `mipmap-anydpi-v26/`, `values/colors.xml`) | حزمة «مَدّ» المسلَّمة من أحمد، من داخل المستودع بعد فكّ الضغط | مركَّبة: الأيقونة العادية والتكيفية وطبقة أحادية اللون، ولون الخلفية في `colors.xml` | 9 ديسمبر 2026 |
| أيقونة iOS (`ios/Runner/Assets.xcassets/AppIcon.appiconset/`) | نفس الحزمة | مركَّبة بكل المقاسات المطلوبة | 9 ديسمبر 2026 |
| شاشة البداية (`assets/splash/splash-light-*`, `splash-dark-*`, `splash_icon_1152.png`) | نفس الحزمة، مولَّدة بأمر `dart run flutter_native_splash:create` | مركَّبة للوضعين: نهاري `#F1EADC` وليلي كما في الحزمة، ولون أندرويد/iOS في `pubspec.yaml` | 9 ديسمبر 2026 |

حُذفت آثار الأيقونة القديمة من `assets/icons/` (انظر القسم السابق)، وأصبحت أيقونة الإشعارات `drawable/ic_launcher_monochrome` بدل ملفات الهوية القديمة.

## أذكار السبحة (FR-29)

| البند | القيمة |
| --- | --- |
| المصدر | OpenDua v0.0.5، `https://opendua.org/v0.0.5/catalogue.json` |
| البنود | `entry-000069` (سُبْحَانَ اللَّهِ)، `entry-000106` (الْحَمْدُ لِلَّهِ و اللَّهُ أَكْبَرُ)، `entry-000153` و`entry-000264` (لاَ إِلَهَ إِلاَّ اللَّهُ) |
| الترخيص | «OpenDua's own editorial material and dataset structure are published under CC BY 4.0. The underlying religious text is not claimed.» — https://opendua.org/licence/data |
| تاريخ التحقق | ١٠ ديسمبر ٢٠٢٦: النصوص الأربعة طوبقت حرفيًا مع ملف الكتالوج، وكل نص محفوظ في الكود مع رقم بنده |
| القرار | تُستخدم في السبحة فقط، وليست بديلًا عن SakinaDevGroup لمصدر شاشة الأذكار (FR-28) |
| الإسناد | سطر في «عن التطبيق»: OpenDua مع لينك opendua.org، بجوار إسناد Tanzil |

## ملف الأذكار (FR-28)

| البند | القيمة |
| --- | --- |
| الملف | `assets/azkar/azkar-en.json` |
| المصدر | `SakinaDevGroup/dua-azkar-translation-transliteration`، ملف `data/english/azkar-english-translation-transliteration.json` (نسخة 1.0.0) |
| البصمة | sha256 `b2f51d8ab0142c23840fbdd7b685ef2e89522829e2bc75fa15bc90a8c8c91831` |
| الترخيص | CC BY 4.0 للترجمات والنقل اللاتيني والأوصاف |
| تاريخ التحقق | ١٠ ديسمبر ٢٠٢٦: الملف منسوخ حرفيًا بلا أي تعديل؛ ١٣٤ قسمًا و٢٩٣ بندًا، منها ٢٤٤ بنص عربي و٤٩ بندًا إرشاديًا بلا نص عربي |
| القرار | لا يُكتب نص عربي لغير البنود التي فيها نص، ولا يُعدَّل حرف |
| الإسناد | «Duas & Azkar with Translation and Transliteration, SAKINA DevGroup» + رابط المستودع في «عن التطبيق» |
## نص المصحف (FR-26)

| البند | القيمة |
| --- | --- |
| الملفات | `assets/quran/quran-uthmani.txt`، `assets/quran/quran-simple-clean.txt`، `assets/quran/surah-metadata.json` |
| المصدر | tanzil.net: نص عثماني ونص نظيف (simple-clean) وفهرس السور `quran-data.xml`، من `https://tanzil.net/download/` و`https://tanzil.net/res/text/metadata/quran-data.xml` |
| البصمات | sha256 عثماني `bf4f57b968d03f4131c070b1e285da9be0e0a108a21c910e872801ca273312c8` · نظيف `228df2a717671aeb9d2ff573002bd28d6b3f973f4bc7153554e3a81663d67610` · الفهرس `9340aecea98009951ec47fa8ffc9c4f5bbbb1bfc6ae31318cb2dda3c9c54411c` |
| الترخيص | CC BY 3.0 لنص تنزيل وفهرسه |
| تاريخ التحقق | ١٠ ديسمبر ٢٠٢٦: ٦٢٣٦ آية في ١١٤ سورة، بلا تكرار وبلا فجوة، ومجموع آيات الفهرس ٦٢٣٦ |
| القرار | الملفات منسوخة كما نُزّلت بلا تعديل حرف. بسملة مطلع السورة تُفصل في القراءة فقط وتُعرض سطرًا مستقلًا، ونصها يُؤخذ من الأصل نفسه لكل سورة (رسمها يختلف: التين والقدر فيهما شدّة على الباء)، وإعادة الوصل تعطي نص تنزيل بالحرف — مفحوص في `test/quran_repository_test.dart` |
| الإسناد | «نص القرآن الكريم: Tanzil.net» بجوار إسناد OpenDua في «عن التطبيق» |

## حدود الأجزاء والصفحات (FR-30)

| البند | القيمة |
| --- | --- |
| الملف | `assets/quran/divisions.json` |
| المصدر | `quran-data.xml` من tanzil.net، نفس أصل نص المصحف (CC BY 3.0) |
| البصمة | sha256 `23c7aec8251cf5ca9e89993df5f74cf9737d16bd95d33c35bfe78fc570d6a096` |
| المحتوى | ٣٠ جزءًا (أولها ١:١، آخرها ٧٨:١) و٦٠٤ صفحات (أولها ١:١، آخرها ١١٢:١) كمواضع بداية فقط |
| تاريخ التحقق | ١٠ ديسمبر ٢٠٢٦: العدد ٣٠ و٦٠٤، والبدايات مطابقة للمصحف المتعارف عليه (الجزء ٢ عند ٢:١٤٢) |
| القرار | تُستعمل لحساب تقدّم الختمة بوحدات الجزء والصفحة والآية كما قرر أحمد |

## التلاوات الصوتية (FR-25 وFR-33)

| البند | القيمة |
| --- | --- |
| المصدر النهائي | mp3quran.net مباشرة، بلا أي بيانات اعتماد أو مفاتيح حساب |
| فهرس القراء | `https://www.mp3quran.net/api/v3/reciters?language=ar` (يُعيد 301 ثم 200، ١٦٧٦٤٠ بايت، وفيه لكل قارئ `moshaf[0].server`) |
| فهرس السور | `https://www.mp3quran.net/api/v3/suwar` (200، ١٢١٥٨ بايت) |
| رابط الملف | `<server><رقم السورة بثلاثة أرقام>.mp3`، مثل `https://cdn.mp3quran.net/audio/hatem-waer/r1/112.mp3` |
| تاريخ التحقق | ١٠ ديسمبر ٢٠٢٦، نداء حقيقي بلا مصادقة: سورة الإخلاص للقارئ حاتم واعر (163) = HTTP 200، `content-type: audio/mpeg`، `content-length: 213744`، بايتات مستلمة ٢١٣٧٤٤، أول ٤ بايتات `49 44 33 03` أي `ID3` (ملف MP3 صحيح). ونفس الملف نزّله `Mp3QuranSource` إلى القرص بحجم مطابق ٢١٣٧٤٤ بايت |
| الشروط | mp3quran.net لا ينشر ترخيصًا مكتوبًا لإعادة التوزيع؛ الملفات تُبَثّ من خوادمهم وقت الطلب ولا تُضمَّن في التطبيق ولا يُعاد توزيعها. أحمد قرر أن التطبيق ينزّل من المصدر مباشرة بلا موافقة مستخدم ولا مفاتيح |
| القرار | `lib/services/mp3quran_source.dart` هو مصدر التنزيل الوحيد بعد استبعاد Content Sync (كان يحتاج بيانات اعتماد Quran Foundation). الفهرس يُقرأ مرة ويُخزَّن لكل قارئ، والخادم الاحتياطي `cdn.mp3quran.net/audio/mishary-alafasy/r1/` لو تعذّر الفهرس. الإلغاء يحذف الملف الناقص |
| الإسناد | يُذكر «التلاوات: mp3quran.net» في «عن التطبيق» بجوار بقية الإسنادات |
