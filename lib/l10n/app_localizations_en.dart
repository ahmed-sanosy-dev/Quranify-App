// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Tarteel';

  @override
  String get tabListen => 'Listen';

  @override
  String get tabFavoritesNav => 'Favorites';

  @override
  String get tabFavorites => 'Favorites';

  @override
  String get tabSettings => 'Settings';

  @override
  String get tabPrayerTimes => 'Prayer times';

  @override
  String get tabMushaf => 'Quran';

  @override
  String get tabQibla => 'Qibla';

  @override
  String get searchHint => 'Search surah or reciter';

  @override
  String get allSurahs => 'All Surahs';

  @override
  String get recentlyPlayed => 'Recently Played';

  @override
  String get downloadsEmptyHint =>
      'Open a surah and tap the download icon in the player; it will appear here and play offline.';

  @override
  String get downloadSurah => 'Download surah';

  @override
  String downloadStarted(String surah) {
    return 'Downloading $surah';
  }

  @override
  String get resumeTitle => 'Continue where you stopped';

  @override
  String get noSurahsPlayed => 'No Surahs played yet';

  @override
  String get noFavoritesYet => 'No favorites yet';

  @override
  String get noFavoritesHint => 'Mark Surahs as favorite to find them here';

  @override
  String addedToPlaylist(String count) {
    return 'Added $count Surahs to Playlist';
  }

  @override
  String get surahAlreadyInPlaylist => 'Surah already in playlist';

  @override
  String get deleteAll => 'Delete All';

  @override
  String get sleepTimer => 'Sleep Timer';

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'Ok';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get defaultReciter => 'Default Reciter';

  @override
  String get shareApp => 'Share App with others';

  @override
  String get thanksForSharing => 'Thank you for sharing the app';

  @override
  String get shareMessage =>
      'Tarteel: calm Quran listening with nature sounds.';

  @override
  String get aboutApp => 'About';

  @override
  String get aboutIntro =>
      'Tarteel is a Quran listening app built on the open source Quranify project.';

  @override
  String get aboutLicenseTitle => 'MIT License';

  @override
  String get aboutLicenseBody =>
      'MIT License\n\nCopyright (c) 2025 Alperen Aksoy\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

  @override
  String get aboutClose => 'Close';

  @override
  String get searchSurah => 'Search for a surah';

  @override
  String get toggleView => 'Switch between list and grid';

  @override
  String get closeSearch => 'Close search';

  @override
  String get favoriteAdd => 'Add to favorites';

  @override
  String get favoriteRemove => 'Remove from favorites';

  @override
  String get aboutQuranSourceTitle => 'Quran text source';

  @override
  String get aboutQuranSourceBody =>
      'The Quran text comes from the Tanzil project (tanzil.net) and is used unmodified.';

  @override
  String get aboutSupportTitle => 'Support and contact';

  @override
  String get aboutSupportDev => 'Instagram: ADSY DEV';

  @override
  String get aboutSupportPersonal => 'Instagram: Ahmed_AL_Sanosy';

  @override
  String get aboutLinkFailed => 'Couldn\'t open the link.';

  @override
  String get surfaceEmptyFavoritesTitle => 'No surahs in favourites';

  @override
  String get surfaceEmptyFavoritesLine =>
      'Swipe a surah right, then choose “favourite”';

  @override
  String get surfaceLoadingTitle => 'Loading';

  @override
  String get surfaceErrorTitle => 'Could not prepare the surah list';

  @override
  String get surfaceErrorBody =>
      'We could not read the surah index bundled in the app.';

  @override
  String get surfaceErrorRetry => 'Try again';

  @override
  String get tourCardTitle => 'Three gestures on this screen';

  @override
  String get tourCardSubtitle => 'Everything you need to start reviewing';

  @override
  String get tourRow1Title => 'Tap the surah';

  @override
  String get tourRow1Sub => 'Open from where you stopped';

  @override
  String get tourRow2Title => 'Swipe the surah right';

  @override
  String get tourRow2Sub => 'Adds it to the play queue';

  @override
  String get tourRow3Title => 'Press and hold';

  @override
  String get tourRow3Sub =>
      'Choose several surahs to add to favourites or the queue';

  @override
  String get tourCardDone => 'Got it';

  @override
  String get tourListen => 'Tap to listen to Surah';

  @override
  String get tourSwipe => 'Swipe up for more actions';

  @override
  String get tourHold => 'Hold to choose more surahs at once';

  @override
  String get tourSearch => 'Search for Surah';

  @override
  String get tourLayout => 'Tap to change layout';

  @override
  String get natureSoundConsentTitle => 'Nature sound';

  @override
  String get natureSoundConsentBody =>
      'The nature sound plays together with the recitation. You can stop it or change its level from the player sound icon.';

  @override
  String get natureSoundConsentAllow => 'Allow';

  @override
  String get natureSoundConsentDeny => 'Not now';

  @override
  String get recitationVolume => 'Recitation level';

  @override
  String get natureVolume => 'Nature sound level';

  @override
  String get soundOff => 'No nature sound';

  @override
  String get soundRain => 'Rain';

  @override
  String get soundBeach => 'Waves';

  @override
  String get errorNetwork =>
      'No internet connection. Check your network and try again.';

  @override
  String get errorNotFound =>
      'This recitation is not available right now. Try another reciter.';

  @override
  String get errorServer =>
      'The server is not available right now. Try again shortly.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get retry => 'Try again';

  @override
  String get statusLoading => 'Loading…';

  @override
  String get statusPlaying => 'Playing';

  @override
  String get statusPaused => 'Paused';

  @override
  String get listShapeLabel => 'Surah list shape';

  @override
  String get playerShapeLabel => 'Player shape';

  @override
  String get shapeCurrent => 'Current';

  @override
  String get shapeListCurrent => 'Star cards';

  @override
  String get shapePlayerCurrent => 'Cover and controls';

  @override
  String get shapeCards => 'Quiet cards';

  @override
  String get shapeFlat => 'Flat list';

  @override
  String get shapeGrid => 'Compact grid';

  @override
  String get shapeFullCover => 'Full cover';

  @override
  String get shapeFloating => 'Floating card';

  @override
  String get shapeMinimal => 'Open minimal';

  @override
  String get downloads => 'Downloads';

  @override
  String get downloadsAndroidOnly =>
      'Downloads are Android only. The browser build does not keep recitations for offline listening.';

  @override
  String get downloadsEmpty => 'No downloads yet';

  @override
  String downloadsCount(int count, String n) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n surahs in the list',
      one: 'One surah in the list',
      zero: 'No surahs in the list',
    );
    return '$_temp0';
  }

  @override
  String get downloadQueued => 'Waiting';

  @override
  String get downloadRunning => 'Downloading';

  @override
  String get downloadPaused => 'Paused';

  @override
  String get downloadDone => 'Downloaded';

  @override
  String get downloadFailed => 'Download failed';

  @override
  String get downloadPause => 'Pause';

  @override
  String get downloadResume => 'Resume';

  @override
  String get downloadRetry => 'Retry';

  @override
  String get downloadCancel => 'Cancel download';

  @override
  String get downloadDelete => 'Delete download';

  @override
  String get deleteAllDownloads => 'Delete all downloads';

  @override
  String downloadSurahTitle(String number) {
    return 'Surah $number';
  }

  @override
  String downloadProgress(String done, String total) {
    return '$done of $total';
  }

  @override
  String get tasbih => 'Tasbih';

  @override
  String tasbihCycles(String count) {
    return 'Rounds: $count';
  }

  @override
  String get tasbihReset => 'Reset';

  @override
  String get tasbihResetAll => 'Reset all';

  @override
  String get tasbihTargetNone => 'No limit';

  @override
  String get tasbihTapHint => 'Tap to count';

  @override
  String get tasbihComplete => 'Target reached';

  @override
  String get reminder => 'Daily reminder';

  @override
  String get reminderOff => 'Off';

  @override
  String get reminderTimeTitle => 'Reminder time';

  @override
  String get aboutAzkarTitle => 'Tasbih adhkar credit';

  @override
  String get aboutAzkarBody =>
      'Tasbih adhkar texts come from OpenDua v0.0.4 (opendua.org); its editorial text and dataset structure are published under CC BY 4.0, and OpenDua makes no ownership claim over the underlying religious texts.';

  @override
  String get reminderPermissionDenied =>
      'Notification permission was not granted, so the reminder stays off.';

  @override
  String get aboutAzkarSectionsTitle => 'Azkar credit';

  @override
  String get aboutAzkarSectionsBody =>
      'The adhkar texts, transliterations and translations come from the «Duas & Azkar with Translation and Transliteration, SAKINA DevGroup» project under CC BY 4.0 and are shown unmodified. Section titles are translated into Arabic for meaning, with the original section name kept beneath each one. Repository: github.com/SakinaDevGroup/dua-azkar-translation-transliteration';

  @override
  String get aboutRecitationsTitle => 'Recitations credit';

  @override
  String get aboutRecitationsBody =>
      'Recitations are downloaded from mp3quran.net at request time. They are not bundled in the app, not redistributed and not modified. mp3quran.net publishes that its material is available to everyone for personal and commercial use.';

  @override
  String get openSurahFailed => 'Couldn\'t open the surah. Try again.';
}
