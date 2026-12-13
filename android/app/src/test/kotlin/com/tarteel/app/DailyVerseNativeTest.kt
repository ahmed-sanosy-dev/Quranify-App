package com.tarteel.app

import java.util.Calendar
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * اختبار الـnative لجدول آية اليوم (منطق pure، من غير أندرويد).
 *
 * العيب (١٣ ديسمبر ٢٠٢٦، مقاس): `tarteel_widget.xml` كان ٠ بايت والودجت على
 * النص الافتراضي، لأن كل الكتابة كانت من Dart وقناة `tarteel/widget` ما كانتش
 * موجودة. الودجت بقى يحسب آية اليوم بنفسه ويكتبها، والاختبار ده بيثبت القرار.
 *
 * ملاحظة: مفيش خطوة `gradlew test` في الـCI لحد دلوقتي، فالاختبار ده لسه ما
 * اشتغلش في أي مكان.
 */
class DailyVerseNativeTest {

    private fun day(year: Int, month: Int, dayOfMonth: Int): Calendar =
        Calendar.getInstance().apply {
            clear()
            set(year, month, dayOfMonth)
        }

    @Test
    fun tableHasFiftyFiveVersesWithoutDuplicates() {
        assertEquals(55L, DailyVerseNative.table.size.toLong())
        val keys = HashSet<String>()
        for (verse in DailyVerseNative.table) {
            assertTrue("سورة خارج النطاق: ${verse.surah}", verse.surah in 1..114)
            assertTrue("آية غير صالحة: ${verse.surah}:${verse.ayah}", verse.ayah > 0)
            assertTrue("نص فاضي: ${verse.surah}:${verse.ayah}", verse.text.isNotBlank())
            assertTrue("اسم سورة فاضي: ${verse.surah}", verse.surahName.isNotBlank())
            assertTrue(
                "آية مكرّرة: ${verse.surah}:${verse.ayah}",
                keys.add("${verse.surah}:${verse.ayah}"),
            )
        }
    }

    @Test
    fun sameDayGivesSameVerse() {
        val first = DailyVerseNative.pickForDate(day(2026, Calendar.DECEMBER, 13))
        val second = DailyVerseNative.pickForDate(day(2026, Calendar.DECEMBER, 13))
        assertEquals(first, second)
    }

    @Test
    fun consecutiveDaysGiveDifferentVerses() {
        val start = day(2026, Calendar.JANUARY, 1)
        var previous = DailyVerseNative.pickForDate(start)
        for (offset in 1 until 365) {
            val calendar = day(2026, Calendar.JANUARY, 1)
            calendar.add(Calendar.DAY_OF_YEAR, offset)
            val current = DailyVerseNative.pickForDate(calendar)
            assertNotEquals(
                "اليوم $offset كرّر آية اليوم اللي قبله",
                previous,
                current,
            )
            previous = current
        }
    }

    @Test
    fun firstDayOfYearIsFirstTableEntry() {
        assertEquals(
            DailyVerseNative.table.first(),
            DailyVerseNative.pickForDate(day(2026, Calendar.JANUARY, 1)),
        )
    }

    @Test
    fun emptyPrefsMeansDailyVerseAndWrite() {
        val choice = DailyVerseNative.choose(
            null, null, null, 0, 0,
            day(2026, Calendar.DECEMBER, 13),
            "ترتيل", "إِنَّ مَعَ ٱلْعُسْرِ يُسْرًا", "الشرح · آية ٦", 94, 6,
        )
        val daily = DailyVerseNative.pickForDate(day(2026, Calendar.DECEMBER, 13))
        assertTrue("لازم يكتب في الـprefs", choice.needsWrite)
        assertEquals("آية اليوم", choice.payload.title)
        assertEquals(daily.text, choice.payload.body)
        assertEquals(daily.surah.toLong(), choice.payload.surah.toLong())
        assertEquals(daily.ayah.toLong(), choice.payload.ayah.toLong())
        assertTrue(choice.payload.footer.contains("آية"))
    }

    @Test
    fun savedContentWinsAndIsNotRewritten() {
        val choice = DailyVerseNative.choose(
            "ترتيل", "نص محفوظ", "الشرح · آية ٦", 94, 6,
            day(2026, Calendar.DECEMBER, 13),
            "ترتيل", "افتراضي", "افتراضي", 94, 6,
        )
        assertFalse(choice.needsWrite)
        assertEquals("نص محفوظ", choice.payload.body)
        assertEquals(94L, choice.payload.surah.toLong())
        assertEquals(6L, choice.payload.ayah.toLong())
    }

    @Test
    fun arabicDigitsMatchDart() {
        assertEquals("٦", DailyVerseNative.arabicDigits(6))
        assertEquals("١١٤", DailyVerseNative.arabicDigits(114))
    }
}
