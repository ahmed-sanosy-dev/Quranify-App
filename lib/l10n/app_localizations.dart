import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'ترتيل'**
  String get appTitle;

  /// No description provided for @tabListen.
  ///
  /// In ar, this message translates to:
  /// **'الإنصات'**
  String get tabListen;

  /// No description provided for @tabFavoritesNav.
  ///
  /// In ar, this message translates to:
  /// **'مفضلة'**
  String get tabFavoritesNav;

  /// No description provided for @tabFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get tabFavorites;

  /// No description provided for @tabSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get tabSettings;

  /// No description provided for @tabPrayerTimes.
  ///
  /// In ar, this message translates to:
  /// **'المواقيت'**
  String get tabPrayerTimes;

  /// No description provided for @tabMushaf.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get tabMushaf;

  /// No description provided for @tabQibla.
  ///
  /// In ar, this message translates to:
  /// **'القبلة'**
  String get tabQibla;

  /// No description provided for @searchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم السورة أو القارئ'**
  String get searchHint;

  /// No description provided for @allSurahs.
  ///
  /// In ar, this message translates to:
  /// **'كل السور'**
  String get allSurahs;

  /// No description provided for @recentlyPlayed.
  ///
  /// In ar, this message translates to:
  /// **'آخر ما شغّلت'**
  String get recentlyPlayed;

  /// No description provided for @downloadsEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'افتح سورة من الرئيسية واضغط أيقونة التنزيل في المشغل، وهتلاقيها هنا تشتغل بلا إنترنت.'**
  String get downloadsEmptyHint;

  /// No description provided for @downloadSurah.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل السورة'**
  String get downloadSurah;

  /// No description provided for @downloadStarted.
  ///
  /// In ar, this message translates to:
  /// **'بدأ تنزيل «{surah}»'**
  String downloadStarted(String surah);

  /// No description provided for @resumeTitle.
  ///
  /// In ar, this message translates to:
  /// **'كمّل من حيث وقفت'**
  String get resumeTitle;

  /// No description provided for @noSurahsPlayed.
  ///
  /// In ar, this message translates to:
  /// **'لم تشغّل سورة بعد'**
  String get noSurahsPlayed;

  /// No description provided for @noFavoritesYet.
  ///
  /// In ar, this message translates to:
  /// **'لا مفضلة بعد'**
  String get noFavoritesYet;

  /// No description provided for @noFavoritesHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف السور إلى المفضلة لتجدها هنا'**
  String get noFavoritesHint;

  /// No description provided for @addedToPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت {count} سورة إلى قائمة التشغيل'**
  String addedToPlaylist(String count);

  /// No description provided for @surahAlreadyInPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'السورة موجودة في قائمة التشغيل'**
  String get surahAlreadyInPlaylist;

  /// No description provided for @deleteAll.
  ///
  /// In ar, this message translates to:
  /// **'حذف الكل'**
  String get deleteAll;

  /// No description provided for @sleepTimer.
  ///
  /// In ar, this message translates to:
  /// **'مؤقّت النوم'**
  String get sleepTimer;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In ar, this message translates to:
  /// **'حسنًا'**
  String get ok;

  /// No description provided for @darkMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الليلي'**
  String get darkMode;

  /// No description provided for @defaultReciter.
  ///
  /// In ar, this message translates to:
  /// **'القارئ الافتراضي'**
  String get defaultReciter;

  /// No description provided for @shareApp.
  ///
  /// In ar, this message translates to:
  /// **'شارك التطبيق'**
  String get shareApp;

  /// No description provided for @thanksForSharing.
  ///
  /// In ar, this message translates to:
  /// **'شكرًا لمشاركتك التطبيق'**
  String get thanksForSharing;

  /// No description provided for @shareMessage.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق ترتيل: استماع هادئ للقرآن الكريم مع أصوات الطبيعة.'**
  String get shareMessage;

  /// No description provided for @aboutApp.
  ///
  /// In ar, this message translates to:
  /// **'عن التطبيق'**
  String get aboutApp;

  /// No description provided for @aboutIntro.
  ///
  /// In ar, this message translates to:
  /// **'ترتيل تطبيق استماع للقرآن الكريم، مبني على مشروع Quranify مفتوح المصدر.'**
  String get aboutIntro;

  /// No description provided for @aboutLicenseTitle.
  ///
  /// In ar, this message translates to:
  /// **'رخصة MIT'**
  String get aboutLicenseTitle;

  /// No description provided for @aboutLicenseBody.
  ///
  /// In ar, this message translates to:
  /// **'MIT License\n\nCopyright (c) 2025 Alperen Aksoy\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.'**
  String get aboutLicenseBody;

  /// No description provided for @aboutClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get aboutClose;

  /// No description provided for @searchSurah.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن سورة'**
  String get searchSurah;

  /// No description provided for @toggleView.
  ///
  /// In ar, this message translates to:
  /// **'تبديل العرض بين قائمة وشبكة'**
  String get toggleView;

  /// No description provided for @closeSearch.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق البحث'**
  String get closeSearch;

  /// No description provided for @favoriteAdd.
  ///
  /// In ar, this message translates to:
  /// **'أضف إلى المفضلة'**
  String get favoriteAdd;

  /// No description provided for @favoriteRemove.
  ///
  /// In ar, this message translates to:
  /// **'أزل من المفضلة'**
  String get favoriteRemove;

  /// No description provided for @aboutQuranSourceTitle.
  ///
  /// In ar, this message translates to:
  /// **'مصدر نص القرآن'**
  String get aboutQuranSourceTitle;

  /// No description provided for @aboutQuranSourceBody.
  ///
  /// In ar, this message translates to:
  /// **'نص القرآن الكريم من مشروع تنزيل (tanzil.net)، ويُستخدم كما هو دون أي تعديل.'**
  String get aboutQuranSourceBody;

  /// No description provided for @aboutSupportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تواصل ودعم'**
  String get aboutSupportTitle;

  /// No description provided for @aboutSupportDev.
  ///
  /// In ar, this message translates to:
  /// **'إنستجرام: ADSY DEV'**
  String get aboutSupportDev;

  /// No description provided for @aboutSupportPersonal.
  ///
  /// In ar, this message translates to:
  /// **'إنستجرام: Ahmed_AL_Sanosy'**
  String get aboutSupportPersonal;

  /// No description provided for @aboutLinkFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الرابط.'**
  String get aboutLinkFailed;

  /// No description provided for @surfaceEmptyFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سور في المفضلة'**
  String get surfaceEmptyFavoritesTitle;

  /// No description provided for @surfaceEmptyFavoritesLine.
  ///
  /// In ar, this message translates to:
  /// **'اسحب السورة يمينًا ثم اختر «مفضلة»'**
  String get surfaceEmptyFavoritesLine;

  /// No description provided for @surfaceLoadingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جار التحميل'**
  String get surfaceLoadingTitle;

  /// No description provided for @surfaceErrorTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز قائمة السور'**
  String get surfaceErrorTitle;

  /// No description provided for @surfaceErrorBody.
  ///
  /// In ar, this message translates to:
  /// **'لم نستطع قراءة فهرس السور المضمَّن في التطبيق.'**
  String get surfaceErrorBody;

  /// No description provided for @surfaceErrorRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get surfaceErrorRetry;

  /// No description provided for @tourCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'ثلاث إيماءات على هذه الشاشة'**
  String get tourCardTitle;

  /// No description provided for @tourCardSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'كل ما تحتاجه لبدء المراجعة'**
  String get tourCardSubtitle;

  /// No description provided for @tourRow1Title.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على السورة'**
  String get tourRow1Title;

  /// No description provided for @tourRow1Sub.
  ///
  /// In ar, this message translates to:
  /// **'افتح من حيث توقفت'**
  String get tourRow1Sub;

  /// No description provided for @tourRow2Title.
  ///
  /// In ar, this message translates to:
  /// **'اسحب السورة يمينًا'**
  String get tourRow2Title;

  /// No description provided for @tourRow2Sub.
  ///
  /// In ar, this message translates to:
  /// **'أضفها إلى قائمة التشغيل'**
  String get tourRow2Sub;

  /// No description provided for @tourRow3Title.
  ///
  /// In ar, this message translates to:
  /// **'اضغط مطولًا'**
  String get tourRow3Title;

  /// No description provided for @tourRow3Sub.
  ///
  /// In ar, this message translates to:
  /// **'اختر عدة سور لإضافتها للمفضلة أو القائمة'**
  String get tourRow3Sub;

  /// No description provided for @tourCardDone.
  ///
  /// In ar, this message translates to:
  /// **'فهمت'**
  String get tourCardDone;

  /// No description provided for @tourListen.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للاستماع إلى السورة'**
  String get tourListen;

  /// No description provided for @tourSwipe.
  ///
  /// In ar, this message translates to:
  /// **'اسحب لأعلى لمزيد من الخيارات'**
  String get tourSwipe;

  /// No description provided for @tourHold.
  ///
  /// In ar, this message translates to:
  /// **'اضغط مطولًا لاختيار أكثر من سورة'**
  String get tourHold;

  /// No description provided for @tourSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن سورة'**
  String get tourSearch;

  /// No description provided for @tourLayout.
  ///
  /// In ar, this message translates to:
  /// **'غيّر طريقة العرض'**
  String get tourLayout;

  /// No description provided for @natureSoundConsentTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوت الطبيعة'**
  String get natureSoundConsentTitle;

  /// No description provided for @natureSoundConsentBody.
  ///
  /// In ar, this message translates to:
  /// **'صوت الطبيعة بيشتغل مع التلاوة في نفس الوقت، وتقدر توقفه أو تظبط مستواه من أيقونة الصوت في المشغّل.'**
  String get natureSoundConsentBody;

  /// No description provided for @natureSoundConsentAllow.
  ///
  /// In ar, this message translates to:
  /// **'موافق'**
  String get natureSoundConsentAllow;

  /// No description provided for @natureSoundConsentDeny.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get natureSoundConsentDeny;

  /// No description provided for @recitationVolume.
  ///
  /// In ar, this message translates to:
  /// **'مستوى التلاوة'**
  String get recitationVolume;

  /// No description provided for @natureVolume.
  ///
  /// In ar, this message translates to:
  /// **'مستوى صوت الطبيعة'**
  String get natureVolume;

  /// No description provided for @soundOff.
  ///
  /// In ar, this message translates to:
  /// **'بدون صوت طبيعة'**
  String get soundOff;

  /// No description provided for @soundRain.
  ///
  /// In ar, this message translates to:
  /// **'مطر'**
  String get soundRain;

  /// No description provided for @soundBeach.
  ///
  /// In ar, this message translates to:
  /// **'مواج'**
  String get soundBeach;

  /// No description provided for @errorNetwork.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اتصال بالإنترنت. اتأكد من الشبكة وجرب تاني.'**
  String get errorNetwork;

  /// No description provided for @errorNotFound.
  ///
  /// In ar, this message translates to:
  /// **'التلاوة دي مش متاحة دلوقتي. جرب قارئ تاني.'**
  String get errorNotFound;

  /// No description provided for @errorServer.
  ///
  /// In ar, this message translates to:
  /// **'السيرفر مش متاح دلوقتي. جرب بعد شوية.'**
  String get errorServer;

  /// No description provided for @errorUnknown.
  ///
  /// In ar, this message translates to:
  /// **'حصلت مشكلة غير متوقعة. جرب تاني.'**
  String get errorUnknown;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get retry;

  /// No description provided for @statusLoading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحميل…'**
  String get statusLoading;

  /// No description provided for @statusPlaying.
  ///
  /// In ar, this message translates to:
  /// **'شغّال'**
  String get statusPlaying;

  /// No description provided for @statusPaused.
  ///
  /// In ar, this message translates to:
  /// **'متوقف'**
  String get statusPaused;

  /// No description provided for @listShapeLabel.
  ///
  /// In ar, this message translates to:
  /// **'شكل قائمة السور'**
  String get listShapeLabel;

  /// No description provided for @playerShapeLabel.
  ///
  /// In ar, this message translates to:
  /// **'شكل المشغّل'**
  String get playerShapeLabel;

  /// No description provided for @shapeCurrent.
  ///
  /// In ar, this message translates to:
  /// **'الشكل الحالي'**
  String get shapeCurrent;

  /// No description provided for @shapeListCurrent.
  ///
  /// In ar, this message translates to:
  /// **'بطاقات بنجمة'**
  String get shapeListCurrent;

  /// No description provided for @shapePlayerCurrent.
  ///
  /// In ar, this message translates to:
  /// **'غلاف وأزرار'**
  String get shapePlayerCurrent;

  /// No description provided for @shapeCards.
  ///
  /// In ar, this message translates to:
  /// **'بطاقات هادئة'**
  String get shapeCards;

  /// No description provided for @shapeFlat.
  ///
  /// In ar, this message translates to:
  /// **'قائمة مسطّرة'**
  String get shapeFlat;

  /// No description provided for @shapeGrid.
  ///
  /// In ar, this message translates to:
  /// **'شبكة مصغّرة'**
  String get shapeGrid;

  /// No description provided for @shapeFullCover.
  ///
  /// In ar, this message translates to:
  /// **'غلاف كامل'**
  String get shapeFullCover;

  /// No description provided for @shapeFloating.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة عائمة'**
  String get shapeFloating;

  /// No description provided for @shapeMinimal.
  ///
  /// In ar, this message translates to:
  /// **'بسيط مفتوح'**
  String get shapeMinimal;

  /// No description provided for @downloads.
  ///
  /// In ar, this message translates to:
  /// **'التنزيلات'**
  String get downloads;

  /// No description provided for @downloadsAndroidOnly.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل متاح على أندرويد فقط. المتصفح لا يحفظ تلاوات للاستماع بدون إنترنت.'**
  String get downloadsAndroidOnly;

  /// No description provided for @downloadsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا تنزيلات بعد'**
  String get downloadsEmpty;

  /// No description provided for @downloadsCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لا سور في القائمة} one{سورة واحدة في القائمة} two{سورتان في القائمة} few{{n} سور في القائمة} many{{n} سورة في القائمة} other{{n} سورة في القائمة}}'**
  String downloadsCount(int count, String n);

  /// No description provided for @downloadQueued.
  ///
  /// In ar, this message translates to:
  /// **'في الانتظار'**
  String get downloadQueued;

  /// No description provided for @downloadRunning.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التنزيل'**
  String get downloadRunning;

  /// No description provided for @downloadPaused.
  ///
  /// In ar, this message translates to:
  /// **'موقوف'**
  String get downloadPaused;

  /// No description provided for @downloadDone.
  ///
  /// In ar, this message translates to:
  /// **'تم التنزيل'**
  String get downloadDone;

  /// No description provided for @downloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل التنزيل'**
  String get downloadFailed;

  /// No description provided for @downloadPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get downloadPause;

  /// No description provided for @downloadResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get downloadResume;

  /// No description provided for @downloadRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get downloadRetry;

  /// No description provided for @downloadCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التنزيل'**
  String get downloadCancel;

  /// No description provided for @downloadDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف التنزيل'**
  String get downloadDelete;

  /// No description provided for @deleteAllDownloads.
  ///
  /// In ar, this message translates to:
  /// **'حذف كل التنزيلات'**
  String get deleteAllDownloads;

  /// No description provided for @downloadSurahTitle.
  ///
  /// In ar, this message translates to:
  /// **'سورة رقم {number}'**
  String downloadSurahTitle(String number);

  /// No description provided for @downloadProgress.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String downloadProgress(String done, String total);

  /// No description provided for @tasbih.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get tasbih;

  /// No description provided for @tasbihCycles.
  ///
  /// In ar, this message translates to:
  /// **'الدورات: {count}'**
  String tasbihCycles(String count);

  /// No description provided for @tasbihReset.
  ///
  /// In ar, this message translates to:
  /// **'تصفير'**
  String get tasbihReset;

  /// No description provided for @tasbihResetAll.
  ///
  /// In ar, this message translates to:
  /// **'تصفير الكل'**
  String get tasbihResetAll;

  /// No description provided for @tasbihTargetNone.
  ///
  /// In ar, this message translates to:
  /// **'بلا حد'**
  String get tasbihTargetNone;

  /// No description provided for @tasbihTapHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للتسبيح'**
  String get tasbihTapHint;

  /// No description provided for @tasbihComplete.
  ///
  /// In ar, this message translates to:
  /// **'أكملت الهدف'**
  String get tasbihComplete;

  /// No description provided for @reminder.
  ///
  /// In ar, this message translates to:
  /// **'تذكير الورد'**
  String get reminder;

  /// No description provided for @reminderOff.
  ///
  /// In ar, this message translates to:
  /// **'مقفول'**
  String get reminderOff;

  /// No description provided for @reminderTimeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت تذكير الورد'**
  String get reminderTimeTitle;

  /// No description provided for @aboutAzkarTitle.
  ///
  /// In ar, this message translates to:
  /// **'إسناد أذكار السبحة'**
  String get aboutAzkarTitle;

  /// No description provided for @aboutAzkarBody.
  ///
  /// In ar, this message translates to:
  /// **'نصوص أذكار السبحة مأخوذة من مشروع OpenDua. الإصدار 0.0.4 على opendua.org. بياناته التحريرية منشورة تحت رخصة CC BY 4.0. ولا يدّعي المشروع ملكية النصوص الدينية الأصلية.'**
  String get aboutAzkarBody;

  /// No description provided for @reminderPermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'لم يُمنح إذن الإشعارات، فالتذكير باقٍ مقفولًا.'**
  String get reminderPermissionDenied;

  /// No description provided for @aboutAzkarSectionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إسناد الأذكار'**
  String get aboutAzkarSectionsTitle;

  /// No description provided for @aboutAzkarSectionsBody.
  ///
  /// In ar, this message translates to:
  /// **'نصوص الأذكار ونقلها اللاتيني وترجماتها من مشروع SAKINA DevGroup. منشورة تحت رخصة CC BY 4.0. وتُعرض كما هي بلا تعديل. عناوين الأقسام معرَّبة للدلالة، واسم القسم الأصلي يظهر تحتها. الرابط: github.com/SakinaDevGroup/dua-azkar-translation-transliteration'**
  String get aboutAzkarSectionsBody;

  /// No description provided for @aboutRecitationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إسناد التلاوات'**
  String get aboutRecitationsTitle;

  /// No description provided for @aboutRecitationsBody.
  ///
  /// In ar, this message translates to:
  /// **'ملفات التلاوة الصوتية من mp3quran.net: تُنزَّل مباشرة وقت الطلب وتُستخدم داخل التطبيق، ولا تُضمَّن فيه ولا يُعاد توزيعها ولا تُعدَّل. والموقع ينشر إتاحة مواده للجميع للاستخدام الشخصي والتجاري.'**
  String get aboutRecitationsBody;

  /// No description provided for @openSurahFailed.
  ///
  /// In ar, this message translates to:
  /// **'مش قادرين نفتح السورة. جرّب تاني.'**
  String get openSurahFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
