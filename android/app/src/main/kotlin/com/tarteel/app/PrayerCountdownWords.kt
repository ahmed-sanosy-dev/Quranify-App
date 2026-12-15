package com.tarteel.app

/**
 * العدّاد التنازلي بالكلام: «ساعة و٥٩ دقيقة»، وللأماكن الضيقة «ساعة و٥٩ د».
 *
 * قرار ١٥ ديسمبر ٢٠٢٦: الودجت ما بيعرضش عدّاد بشكل ساعة (`8:29:16` أو `01:59`
 * أو `٥٨:١٢` ممنوعين). الأرقام عربية-هندية في كل الحالات.
 */
object PrayerCountdownWords {

    /** [compact] = الشكل القصير «ساعة و٥٩ د». */
    fun words(remainingMillis: Long, compact: Boolean = false): String {
        if (remainingMillis < 0) return ""
        val totalMinutes = remainingMillis / 60_000
        val hours = (totalMinutes / 60).toInt()
        val minutes = (totalMinutes % 60).toInt()
        if (hours == 0 && minutes == 0) return "أقل من دقيقة"
        val parts = ArrayList<String>(2)
        if (hours > 0) parts.add(hoursWord(hours, compact))
        if (minutes > 0) parts.add(minutesWord(minutes, compact))
        return parts.joinToString(" و")
    }

    private fun hoursWord(hours: Int, compact: Boolean): String = when {
        hours == 1 -> "ساعة"
        hours == 2 -> "ساعتين"
        compact -> DailyVerseNative.arabicDigits(hours) + " س"
        hours in 3..10 -> DailyVerseNative.arabicDigits(hours) + " ساعات"
        else -> DailyVerseNative.arabicDigits(hours) + " ساعة"
    }

    private fun minutesWord(minutes: Int, compact: Boolean): String = when {
        compact -> DailyVerseNative.arabicDigits(minutes) + " د"
        minutes == 1 -> "دقيقة"
        minutes == 2 -> "دقيقتين"
        minutes in 3..10 -> DailyVerseNative.arabicDigits(minutes) + " دقايق"
        else -> DailyVerseNative.arabicDigits(minutes) + " دقيقة"
    }
}
