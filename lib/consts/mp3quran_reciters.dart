/// قرّاء إضافيون من mp3quran.net (مصدر مجاني بلا مفتاح، بيانات الفهرس قرأناها
/// مباشرة من `https://mp3quran.net/api/v3/reciters?language=ar` في ١٠ ديسمبر ٢٠٢٦).
///
/// المعرّف هنا = ١٠٠٠ + معرّف القارئ في mp3quran، حتى لا يتعارض مع معرّفات
/// api.quran.com الموجودة في `recitations.dart`، ويُعرف القارئ أنه من mp3quran
/// بمجرد أن معرّفه ≥ ١٠٠٠.
class Mp3QuranReciter {
  const Mp3QuranReciter({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.server,
  });

  final int id;
  final String nameAr;
  final String nameEn;
  final String server;

  int get sourceId => id - mp3quranIdBase;
}

const int mp3quranIdBase = 1000;

const List<Mp3QuranReciter> mp3quranReciters = <Mp3QuranReciter>[
  Mp3QuranReciter(
    id: 1102,
    nameAr: 'ماهر المعيقلي',
    nameEn: 'Maher Al Muaiqly',
    server: 'https://cdn.mp3quran.net/audio/maher-muaiqly/r1/',
  ),
  Mp3QuranReciter(
    id: 1030,
    nameAr: 'سعد الغامدي',
    nameEn: 'Saad Al Ghamdi',
    server: 'https://cdn.mp3quran.net/audio/saad-ghamdi/r1/',
  ),
  Mp3QuranReciter(
    id: 1005,
    nameAr: 'أحمد بن علي العجمي',
    nameEn: 'Ahmad Al Ajmi',
    server: 'https://cdn.mp3quran.net/audio/ahmad-ajmi/r1/',
  ),
  Mp3QuranReciter(
    id: 1020,
    nameAr: 'خالد الجليل',
    nameEn: 'Khalid Al Jalil',
    server: 'https://cdn.mp3quran.net/audio/khalid-jalil/r1/',
  ),
  Mp3QuranReciter(
    id: 1081,
    nameAr: 'فارس عباد',
    nameEn: 'Fares Abbad',
    server: 'https://cdn.mp3quran.net/audio/fares-abbad/r1/',
  ),
  Mp3QuranReciter(
    id: 1080,
    nameAr: 'عمر القزابري',
    nameEn: 'Omar Al Kazabri',
    server: 'https://cdn.mp3quran.net/audio/omar-kazabri/r1/',
  ),
  Mp3QuranReciter(
    id: 1076,
    nameAr: 'علي جابر',
    nameEn: 'Ali Jaber',
    server: 'https://cdn.mp3quran.net/audio/ali-jaber/r1/',
  ),
  Mp3QuranReciter(
    id: 1012,
    nameAr: 'إدريس أبكر',
    nameEn: 'Idrees Abkar',
    server: 'https://cdn.mp3quran.net/audio/idrees-abkar/r1/',
  ),
  Mp3QuranReciter(
    id: 1109,
    nameAr: 'محمد أيوب',
    nameEn: 'Muhammad Ayyoub',
    server: 'https://cdn.mp3quran.net/audio/muhammad-ayyub/r1/',
  ),
  Mp3QuranReciter(
    id: 1107,
    nameAr: 'محمد اللحيدان',
    nameEn: 'Muhammad Al Luhaidan',
    server: 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/',
  ),
  Mp3QuranReciter(
    id: 1009,
    nameAr: 'أحمد نعينع',
    nameEn: 'Ahmad Naina',
    server: 'https://cdn.mp3quran.net/audio/ahmad-naina/r1/',
  ),
];

/// خادم القارئ إن كان من قائمة mp3quran، وإلا null.
String? mp3quranServerFor(int reciterId) {
  for (final reciter in mp3quranReciters) {
    if (reciter.id == reciterId) return reciter.server;
  }
  return null;
}
