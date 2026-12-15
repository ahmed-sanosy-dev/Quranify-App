package com.tarteel.app

import java.util.Calendar

// ملف مولَّد — متعدّلش فيه بإيدك.
//
// الجدول (سورة:آية) من lib/services/daily_verses.dart، والنص من نفس
// أصل صفحة القراءة: assets/quran/quran-uthmani.txt (نص تنزيل) بنفس
// قاعدة البسملة في QuranRepository.
// أداة التوليد: tool/sync_daily_verses.dart
// الاختبار: test/daily_verses_sync_test.dart (بيقارن كل آية حرف بحرف).
object DailyVerseNative {
    data class Verse(val surah: Int, val ayah: Int, val surahName: String, val text: String)

    /** بصمة نص الجدول: لو المحفوظ في الـprefs غيرها، بيتكتب من جديد. */
    const val TEXT_VERSION = "a9c8e239"

    val table: List<Verse> = listOf(
        Verse(1, 1, "الفاتحة", "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"),
        Verse(2, 152, "البقرة", "فَٱذْكُرُونِىٓ أَذْكُرْكُمْ وَٱشْكُرُوا۟ لِى وَلَا تَكْفُرُونِ"),
        Verse(3, 139, "آل عمران", "وَلَا تَهِنُوا۟ وَلَا تَحْزَنُوا۟ وَأَنتُمُ ٱلْأَعْلَوْنَ إِن كُنتُم مُّؤْمِنِينَ"),
        Verse(94, 5, "الشرح", "فَإِنَّ مَعَ ٱلْعُسْرِ يُسْرًا"),
        Verse(15, 49, "الحجر", "نَبِّئْ عِبَادِىٓ أَنِّىٓ أَنَا ٱلْغَفُورُ ٱلرَّحِيمُ"),
        Verse(51, 56, "الذاريات", "وَمَا خَلَقْتُ ٱلْجِنَّ وَٱلْإِنسَ إِلَّا لِيَعْبُدُونِ"),
        Verse(93, 5, "الضحى", "وَلَسَوْفَ يُعْطِيكَ رَبُّكَ فَتَرْضَىٰٓ"),
        Verse(36, 82, "يس", "إِنَّمَآ أَمْرُهُۥٓ إِذَآ أَرَادَ شَيْـًٔا أَن يَقُولَ لَهُۥ كُن فَيَكُونُ"),
        Verse(2, 45, "البقرة", "وَٱسْتَعِينُوا۟ بِٱلصَّبْرِ وَٱلصَّلَوٰةِ وَإِنَّهَا لَكَبِيرَةٌ إِلَّا عَلَى ٱلْخَٰشِعِينَ"),
        Verse(87, 14, "الأعلى", "قَدْ أَفْلَحَ مَن تَزَكَّىٰ"),
        Verse(55, 13, "الرحمن", "فَبِأَىِّ ءَالَآءِ رَبِّكُمَا تُكَذِّبَانِ"),
        Verse(20, 25, "طه", "قَالَ رَبِّ ٱشْرَحْ لِى صَدْرِى"),
        Verse(33, 41, "الأحزاب", "يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُوا۟ ٱذْكُرُوا۟ ٱللَّهَ ذِكْرًا كَثِيرًا"),
        Verse(53, 39, "النجم", "وَأَن لَّيْسَ لِلْإِنسَٰنِ إِلَّا مَا سَعَىٰ"),
        Verse(94, 6, "الشرح", "إِنَّ مَعَ ٱلْعُسْرِ يُسْرًا"),
        Verse(84, 6, "الإنشقاق", "يَٰٓأَيُّهَا ٱلْإِنسَٰنُ إِنَّكَ كَادِحٌ إِلَىٰ رَبِّكَ كَدْحًا فَمُلَٰقِيهِ"),
        Verse(16, 128, "النحل", "إِنَّ ٱللَّهَ مَعَ ٱلَّذِينَ ٱتَّقَوا۟ وَّٱلَّذِينَ هُم مُّحْسِنُونَ"),
        Verse(26, 80, "الشعراء", "وَإِذَا مَرِضْتُ فَهُوَ يَشْفِينِ"),
        Verse(71, 10, "نوح", "فَقُلْتُ ٱسْتَغْفِرُوا۟ رَبَّكُمْ إِنَّهُۥ كَانَ غَفَّارًا"),
        Verse(1, 5, "الفاتحة", "إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ"),
        Verse(89, 27, "الفجر", "يَٰٓأَيَّتُهَا ٱلنَّفْسُ ٱلْمُطْمَئِنَّةُ"),
        Verse(54, 17, "القمر", "وَلَقَدْ يَسَّرْنَا ٱلْقُرْءَانَ لِلذِّكْرِ فَهَلْ مِن مُّدَّكِرٍ"),
        Verse(92, 5, "الليل", "فَأَمَّا مَنْ أَعْطَىٰ وَٱتَّقَىٰ"),
        Verse(23, 1, "المؤمنون", "قَدْ أَفْلَحَ ٱلْمُؤْمِنُونَ"),
        Verse(42, 43, "الشورى", "وَلَمَن صَبَرَ وَغَفَرَ إِنَّ ذَٰلِكَ لَمِنْ عَزْمِ ٱلْأُمُورِ"),
        Verse(79, 40, "النازعات", "وَأَمَّا مَنْ خَافَ مَقَامَ رَبِّهِۦ وَنَهَى ٱلنَّفْسَ عَنِ ٱلْهَوَىٰ"),
        Verse(95, 4, "التين", "لَقَدْ خَلَقْنَا ٱلْإِنسَٰنَ فِىٓ أَحْسَنِ تَقْوِيمٍ"),
        Verse(21, 83, "الأنبياء", "وَأَيُّوبَ إِذْ نَادَىٰ رَبَّهُۥٓ أَنِّى مَسَّنِىَ ٱلضُّرُّ وَأَنتَ أَرْحَمُ ٱلرَّٰحِمِينَ"),
        Verse(91, 9, "الشمس", "قَدْ أَفْلَحَ مَن زَكَّىٰهَا"),
        Verse(68, 4, "القلم", "وَإِنَّكَ لَعَلَىٰ خُلُقٍ عَظِيمٍ"),
        Verse(14, 40, "ابراهيم", "رَبِّ ٱجْعَلْنِى مُقِيمَ ٱلصَّلَوٰةِ وَمِن ذُرِّيَّتِى رَبَّنَا وَتَقَبَّلْ دُعَآءِ"),
        Verse(76, 8, "الانسان", "وَيُطْعِمُونَ ٱلطَّعَامَ عَلَىٰ حُبِّهِۦ مِسْكِينًا وَيَتِيمًا وَأَسِيرًا"),
        Verse(99, 7, "الزلزلة", "فَمَن يَعْمَلْ مِثْقَالَ ذَرَّةٍ خَيْرًا يَرَهُۥ"),
        Verse(72, 18, "الجن", "وَأَنَّ ٱلْمَسَٰجِدَ لِلَّهِ فَلَا تَدْعُوا۟ مَعَ ٱللَّهِ أَحَدًا"),
        Verse(80, 34, "عبس", "يَوْمَ يَفِرُّ ٱلْمَرْءُ مِنْ أَخِيهِ"),
        Verse(93, 11, "الضحى", "وَأَمَّا بِنِعْمَةِ رَبِّكَ فَحَدِّثْ"),
        Verse(98, 7, "البينة", "إِنَّ ٱلَّذِينَ ءَامَنُوا۟ وَعَمِلُوا۟ ٱلصَّٰلِحَٰتِ أُو۟لَٰٓئِكَ هُمْ خَيْرُ ٱلْبَرِيَّةِ"),
        Verse(74, 3, "المدثر", "وَرَبَّكَ فَكَبِّرْ"),
        Verse(81, 29, "التكوير", "وَمَا تَشَآءُونَ إِلَّآ أَن يَشَآءَ ٱللَّهُ رَبُّ ٱلْعَٰلَمِينَ"),
        Verse(108, 1, "الكوثر", "إِنَّآ أَعْطَيْنَٰكَ ٱلْكَوْثَرَ"),
        Verse(90, 17, "البلد", "ثُمَّ كَانَ مِنَ ٱلَّذِينَ ءَامَنُوا۟ وَتَوَاصَوْا۟ بِٱلصَّبْرِ وَتَوَاصَوْا۟ بِٱلْمَرْحَمَةِ"),
        Verse(70, 5, "المعارج", "فَٱصْبِرْ صَبْرًا جَمِيلًا"),
        Verse(107, 4, "الماعون", "فَوَيْلٌ لِّلْمُصَلِّينَ"),
        Verse(73, 8, "المزمل", "وَٱذْكُرِ ٱسْمَ رَبِّكَ وَتَبَتَّلْ إِلَيْهِ تَبْتِيلًا"),
        Verse(105, 1, "الفيل", "أَلَمْ تَرَ كَيْفَ فَعَلَ رَبُّكَ بِأَصْحَٰبِ ٱلْفِيلِ"),
        Verse(96, 1, "العلق", "ٱقْرَأْ بِٱسْمِ رَبِّكَ ٱلَّذِى خَلَقَ"),
        Verse(82, 19, "الإنفطار", "يَوْمَ لَا تَمْلِكُ نَفْسٌ لِّنَفْسٍ شَيْـًٔا وَٱلْأَمْرُ يَوْمَئِذٍ لِّلَّهِ"),
        Verse(106, 3, "قريش", "فَلْيَعْبُدُوا۟ رَبَّ هَٰذَا ٱلْبَيْتِ"),
        Verse(97, 3, "القدر", "لَيْلَةُ ٱلْقَدْرِ خَيْرٌ مِّنْ أَلْفِ شَهْرٍ"),
        Verse(109, 1, "الكافرون", "قُلْ يَٰٓأَيُّهَا ٱلْكَٰفِرُونَ"),
        Verse(112, 1, "الإخلاص", "قُلْ هُوَ ٱللَّهُ أَحَدٌ"),
        Verse(113, 1, "الفلق", "قُلْ أَعُوذُ بِرَبِّ ٱلْفَلَقِ"),
        Verse(114, 1, "الناس", "قُلْ أَعُوذُ بِرَبِّ ٱلنَّاسِ"),
        Verse(104, 3, "الهمزة", "يَحْسَبُ أَنَّ مَالَهُۥٓ أَخْلَدَهُۥ"),
        Verse(110, 1, "النصر", "إِذَا جَآءَ نَصْرُ ٱللَّهِ وَٱلْفَتْحُ"),
    )

    /** رقم اليوم في السنة (١..٣٦٦) — نفس صيغة DailyVerses.dayOfYear. */
    fun dayOfYear(date: Calendar): Int = date.get(Calendar.DAY_OF_YEAR)

    /** نفس اختيار Dart: (رقم اليوم - ١) باقي القسمة على عدد الآيات. */
    fun pickForDate(date: Calendar): Verse {
        val index = (dayOfYear(date) - 1) % table.size
        return table[index]
    }

    /** أرقام عربية هندية — نفس arabicDigits في Dart. */
    /**
     * مفتاح اليوم `yyyy-mm-dd` بنفس صيغة `WidgetPrayerData.dayKey` في Dart.
     * الودجت بيقارنه بتاريخ الجهاز ويعرف إن بيانات المواقيت قديمة.
     */
    fun dayKey(calendar: Calendar): String {
        val year = calendar.get(Calendar.YEAR).toString().padStart(4, '0')
        val month = (calendar.get(Calendar.MONTH) + 1).toString().padStart(2, '0')
        val day = calendar.get(Calendar.DAY_OF_MONTH).toString().padStart(2, '0')
        return year + "-" + month + "-" + day
    }

    fun arabicDigits(value: Int): String {
        val latin = value.toString()
        val out = StringBuilder(latin.length)
        for (c in latin) out.append(ARABIC_DIGITS[c - '0'])
        return out.toString()
    }

    fun footerFor(verse: Verse): String = verse.surahName + " · آية " + arabicDigits(verse.ayah)

    data class Payload(
        val title: String,
        val body: String,
        val footer: String,
        val surah: Int,
        val ayah: Int,
    )

    /** نتيجة القرار: المحتوى، وهل لازم يتكتب في الـprefs. */
    data class Choice(val payload: Payload, val needsWrite: Boolean)

    /**
     * يقرر محتوى الودجت: المحفوظ لو موجود وبنفس بصمة النص، وإلا آية اليوم
     * المحسوبة هنا (ولازم تتكتب). الدالة pure عشان تتختبر من غير أندرويد.
     */
    fun choose(
        savedTitle: String?,
        savedBody: String?,
        savedFooter: String?,
        savedSurah: Int,
        savedAyah: Int,
        savedTextVersion: String?,
        date: Calendar,
        defaultTitle: String,
        defaultBody: String,
        defaultFooter: String,
        defaultSurah: Int,
        defaultAyah: Int,
    ): Choice {
        val daily = pickForDate(date)
        val stale = savedTextVersion != TEXT_VERSION
        if (savedBody.isNullOrBlank() || stale) {
            if (table.isEmpty()) {
                return Choice(
                    Payload(defaultTitle, defaultBody, defaultFooter, defaultSurah, defaultAyah),
                    needsWrite = false,
                )
            }
            return Choice(
                Payload(
                    "آية اليوم",
                    daily.text,
                    footerFor(daily),
                    daily.surah,
                    daily.ayah,
                ),
                needsWrite = true,
            )
        }
        val surah = if (savedSurah > 0) savedSurah else daily.surah
        val ayah = if (savedAyah > 0) savedAyah else daily.ayah
        return Choice(
            Payload(
                savedTitle?.takeIf { it.isNotBlank() } ?: "آية اليوم",
                savedBody,
                savedFooter?.takeIf { it.isNotBlank() } ?: footerFor(daily),
                surah,
                ayah,
            ),
            needsWrite = false,
        )
    }

    private val ARABIC_DIGITS =
        charArrayOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')
}
