# FR-36 — سجل مفاتيح التخزين المحلي

كل ما يُحفظ على جهاز المستخدم يمر من `lib/services/shared_prefs.dart`. هذا هو السجل
الكامل للمفاتيح، ومن يكتبها ومن يقرأها. أي مفتاح جديد يُضاف هنا في نفس الالتزام
الذي يضيفه.

تاريخ التحقق: 9 ديسمبر 2026.

| المفتاح | النوع | القيمة الافتراضية | مكتوب في | مقروء في | الغرض |
| --- | --- | --- | --- | --- | --- |
| `recitator` | int | 7 (مشاري راشد العفاسي) | `setDefaultRecitator` من الإعدادات | `getDefaultRecitator` عند بدء التشغيل | القارئ الافتراضي |
| `isDarkTheme` | bool | `true` | `setIsDarkMode` من مفتاح الوضع الليلي | `getIsDarkMode` في `ThemeProvider` | الوضع الليلي/النهاري |
| `isFirstTime` | bool | `true` | `setIsFirstTime` عند إكمال الجولة التعريفية | `getIsFirstTime` عند فتح الشاشة الرئيسية | إظهار الجولة التعريفية مرة واحدة |
| `favorites` | List\<String\> | `[]` | `setFavorites` عند ضغط القلب | `getFavorites` عند بدء التشغيل | السور المفضلة |
| `recentlyPlayed` | List\<String\> | `[]` | `setRecentlyPlayed` عند تشغيل سورة | `getRecentlyPlayed` | شريط «آخر ما شغّلت» |
| `position_<surahId>` | int | 0 | `setSurahPosition` كل ٥ ثوانٍ أثناء التلاوة (FR-18) | `getSurahPosition` عند فتح السورة | موضع الاستماع لكل سورة بالمللي ثانية |
| `soundConsent` | bool | `false` | `setSoundConsent` بعد حوار الموافقة (FR-15) | `getSoundConsent` قبل تشغيل صوت الطبيعة | موافقة المستخدم على صوت الطبيعة |
| `surahListShape` | String | `current` | `ViewShapeProvider.setListShape` من الإعدادات | `ViewShapeProvider.load` | شكل قائمة السور (قرار 9 ديسمبر 2026) |
| `playerShape` | String | `current` | `ViewShapeProvider.setPlayerShape` من الإعدادات | `ViewShapeProvider.load` | شكل بطاقة المشغّل (قرار 9 ديسمبر 2026) |

## قواعد

- قيمة `position_<surahId>` تُحذف بـ`clearSurahPosition` عند إعادة السورة من البداية.
- قيمتا الشكلين تُحفظان كأسماء التعداد (`SurahListShape.name` و`PlayerShape.name`)،
  وأي قيمة غير معروفة ترجع للشكل الحالي بدل أن تُعطّل الشاشة.
- لا يُحفظ أي شيء حساس في التخزين المحلي: لا رموز، ولا كلمات سر، ولا بيانات حساب.
- مسح بيانات التطبيق يعيد كل القيم لافتراضياتها، وهذا سلوك مقبول ومقصود.
