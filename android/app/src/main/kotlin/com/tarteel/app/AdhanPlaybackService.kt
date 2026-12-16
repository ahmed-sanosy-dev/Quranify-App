package com.tarteel.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.support.v4.media.session.MediaSessionCompat
import android.widget.RemoteViews
import android.support.v4.media.session.PlaybackStateCompat
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * خدمة تشغيل الأذان — المصدر الوحيد للصوت.
 *
 * ليه خدمة أصلية مش Flutter: الأذان لازم يشتغل والتطبيق مقفول وفي وقته
 * بالثانية. محرّك Flutter بياخد ١-٢ ثانية يجهز، والمنبّه اللي معتمد على ده
 * مش منبّه. والخدمة دي بتشتغل من [AdhanAlarmReceiver] مباشرة.
 *
 * الصوت بـ`USAGE_ALARM` + `CONTENT_TYPE_SONIFICATION`: ستريم المنبّه مش
 * الوسائط، فبيشتغل والجهاز صامت وعدم الإزعاج ما بيسكتهوش (لو المنبّهات
 * مسموحة).
 */
class AdhanPlaybackService : Service() {

    private var player: MediaPlayer? = null
    private var session: MediaSessionCompat? = null
    private var muted = false

    /// اسم الصلاة اللي بيتنادى لها الأذان، لو وصّل مع بدء التشغيل.
    ///
    /// اسم الصلاة اللي بيتنادى لها، والعنوان بيقوله («أذان العصر» — نص
    /// المصمم ١٦ ديسمبر ٢٠٢٦).
    private var prayerName: String? = null

    /// اسم التسجيل المعروض في الكارت المفصّل («تسجيل الحرم المكي»).
    private var recordingName: String? = null
    private var resource: String = ""

    /** تحديث سطر «باقي …» كل ١٠ ثواني (سبِك: الإشعار بيتحدّث أثناء الأذان). */
    private val ticker = Handler(Looper.getMainLooper())
    private val tickRunnable = object : Runnable {
        override fun run() {
            refreshNotification()
            ticker.postDelayed(this, TICK_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        session = MediaSessionCompat(this, TAG).apply {
            setCallback(object : MediaSessionCompat.Callback() {
                override fun onPlay() = startPlayback()
                override fun onPause() = stopPlayback()
                override fun onStop() = stopPlayback()
            })
            isActive = true
        }
    }

    private var focusRequest: AudioFocusRequest? = null

    /** مستمع التركيز على الأندرويد الأقدم من ٨ (قبل AudioFocusRequest). */
    private val legacyFocusListener = AudioManager.OnAudioFocusChangeListener { change ->
        onFocusChange(change)
    }

    private val audioManager: AudioManager?
        get() = getSystemService(AudioManager::class.java)

    /**
     * طلب تركيز الصوت بنفس خصائص المنبّه (USAGE_ALARM).
     *
     * من غير التركيز، خدمة شغالة على قناة صامتة بتبان من برّه بالظبط زي قناة
     * من غير صوت: مفيش حاجة بتقول إن الصوت طلع ولا لأ (ملاحظة المراجعة
     * ١٦ ديسمبر). ولو حد تاني واخد التركيز (مكالمة مثلًا) بنقف بدل ما نتصارع.
     */
    private fun requestFocus(): Boolean {
        val manager = audioManager ?: return false
        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(adhanAttributes())
                .setAcceptsDelayedFocusGain(false)
                .setOnAudioFocusChangeListener { change -> onFocusChange(change) }
                .build()
            focusRequest = request
            manager.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(
                legacyFocusListener,
                AudioManager.STREAM_ALARM,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
            ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
        if (!granted) Log.w(TAG, "adhan focus not granted, playing anyway (alarm)")
        return granted
    }

    private fun onFocusChange(change: Int) {
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                Log.w(TAG, "adhan focus lost, stopping")
                stopPlayback()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK ->
                player?.setVolume(0.2f, 0.2f)
        }
    }

    private fun abandonFocus() {
        val manager = audioManager ?: return
        val request = focusRequest
        if (request != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.abandonAudioFocusRequest(request)
        } else {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(legacyFocusListener)
        }
        focusRequest = null
    }

    private fun adhanAttributes(): AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopPlayback()
                return START_NOT_STICKY
            }
            ACTION_MUTE -> {
                mute()
                return START_STICKY
            }
            ACTION_UNMUTE -> {
                unmute()
                return START_STICKY
            }
        }
        intent?.getStringExtra(EXTRA_PRAYER)?.let { prayerName = it }
        intent?.getStringExtra(EXTRA_RECORDING)?.let { recordingName = it }
        val requested = intent?.getStringExtra(EXTRA_RESOURCE)
        if (requested == null && player == null && resource.isEmpty()) {
            // النظام بعت الخدمة تاني (START_STICKY) بعد ما العمل خلص: مفيش
            // صوت يتشغّل، فمفيش إشعار يتعلّق من غير حاجة (ملاحظة المراجعة).
            Log.d(TAG, "restart with nothing to play, stopping")
            stopSelf()
            return START_NOT_STICKY
        }
        if (requested != null && requested != resource) {
            resource = requested
            startPlayback()
        } else if (player == null) {
            startPlayback()
        }
        startForeground(NOTIFICATION_ID, buildNotification())
        ticker.removeCallbacks(tickRunnable)
        ticker.postDelayed(tickRunnable, TICK_MS)
        return START_STICKY
    }

    private fun startPlayback() {
        val res = resource.ifEmpty { return }
        val resId = resources.getIdentifier(res, "raw", packageName)
        if (resId == 0) {
            Log.e(TAG, "adhan resource not found: $res")
            stopPlayback()
            return
        }
        releasePlayer()
        requestFocus()
        player = MediaPlayer().apply {
            setAudioAttributes(adhanAttributes())
            val afd = resources.openRawResourceFd(resId)
            setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            setOnCompletionListener {
                // نهاية الأذان: إيقاف وتحرير الصوت وإلغاء الإشعار.
                Log.d(TAG, "adhan finished")
                stopPlayback()
            }
            setOnErrorListener { _, what, extra ->
                Log.e(TAG, "adhan playback error what=$what extra=$extra")
                stopPlayback()
                true
            }
            prepare()
            start()
            if (muted) {
                pause()
                scheduleStopAtNaturalEnd()
            }
        }
        updatePlaybackState()
        notifyState()
    }

    private fun stopPlayback() {
        ticker.removeCallbacks(tickRunnable)
        ticker.removeCallbacks(stopWhenDone)
        releasePlayer()
        abandonFocus()
        updatePlaybackState()
        notifyState()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    /**
     * كتم: **الصوت بيقف فعلًا** (pause) والكارت بيفضل مكانه بيقول «مكتوم».
     *
     * ١٦ ديسمبر ٢٠٢٦: كان بيعمل `setVolume(0f, 0f)` بس، والقياس على الجهاز
     * طلّع `state:started` و`Muted: false` والأذان كمّل ١٠٠ ثانية بصوته —
     * يعني الشاشة قالت «مكتوم» والصوت شغال. الوقف بيتشاف في الـdump، والصوت
     * بيتحكم فيه المشغّل مش ستريم النظام.
     *
     * والجلسة بتتقفل في الوقت اللي كان الأذان هيخلص فيه، فالكارت ما يفضلش
     * معلّق للأبد لو المستخدم سابه مكتوم.
     */
    private fun mute() {
        muted = true
        val current = player
        if (current != null && current.isPlaying) {
            current.pause()
            Log.d(TAG, "adhan muted paused=true position=" + current.currentPosition)
        }
        scheduleStopAtNaturalEnd()
        refreshNotification()
        notifyState()
    }

    /** يقفل الجلسة عند نهاية الأذان الطبيعي لو لسه مكتوم. */
    private fun scheduleStopAtNaturalEnd() {
        ticker.removeCallbacks(stopWhenDone)
        val current = player ?: return
        val duration = try {
            current.duration
        } catch (_: IllegalStateException) {
            -1
        }
        if (duration <= 0) return
        val left = (duration - current.currentPosition).coerceAtLeast(0).toLong()
        ticker.postDelayed(stopWhenDone, left)
    }

    private val stopWhenDone = Runnable {
        if (muted) {
            Log.d(TAG, "adhan muted until natural end, stopping")
            stopPlayback()
        }
    }

    private fun unmute() {
        muted = false
        ticker.removeCallbacks(stopWhenDone)
        val current = player
        if (current != null && !current.isPlaying) {
            current.start()
            Log.d(TAG, "adhan unmuted paused=false")
        }
        refreshNotification()
        notifyState()
    }

    private fun releasePlayer() {
        player?.let {
            try {
                if (it.isPlaying) it.stop()
            } catch (_: IllegalStateException) {
            }
            it.release()
        }
        player = null
    }

    private fun updatePlaybackState() {
        val playing = player?.isPlaying == true
        session?.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(
                    PlaybackStateCompat.ACTION_PLAY or
                        PlaybackStateCompat.ACTION_STOP or
                        PlaybackStateCompat.ACTION_PAUSE,
                )
                .setState(
                    if (playing) PlaybackStateCompat.STATE_PLAYING
                    else PlaybackStateCompat.STATE_STOPPED,
                    player?.currentPosition?.toLong() ?: 0L,
                    1f,
                )
                .build(),
        )
    }

    /**
     * عدّاد بالوحدات: «٢ د ٢٧ ث»، وتحت الدقيقة «٤٥ ث».
     *
     * نص المصمم (١٦ ديسمبر ٢٠٢٦): «باقي ٢:٢٧» بيتقرا كساعة، فالوحدات مكتوبة.
     */
    private fun wordsText(totalSeconds: Long): String {
        val seconds = totalSeconds.coerceAtLeast(0L)
        val minutes = seconds / 60
        val rest = seconds % 60
        // `arabicDigits` بتاخد Int، والقيم هنا Long من قسمة المدة.
        return if (minutes > 0) {
            DailyVerseNative.arabicDigits(minutes.toInt()) + " د " +
                DailyVerseNative.arabicDigits(rest.toInt()) + " ث"
        } else {
            DailyVerseNative.arabicDigits(rest.toInt()) + " ث"
        }
    }

    /** (الباقي، المضى) بالثواني — null لو المدة لسه مش معروفة. */
    private fun clocks(): Pair<Long, Long>? {
        val current = player ?: return null
        val duration = try {
            current.duration
        } catch (_: IllegalStateException) {
            -1
        }
        val position = try {
            current.currentPosition
        } catch (_: IllegalStateException) {
            0
        }
        if (duration <= 0) return null
        // Long من الأول: `MediaPlayer.duration` و`currentPosition` Int، والقسمة
        // على ١٠٠٠ لازم تفضل Long عشان التوقيع Pair<Long, Long>.
        val left = ((duration - position) / 1000).toLong().coerceAtLeast(0L)
        val gone = (position / 1000).toLong().coerceAtLeast(0L)
        return left to gone
    }

    /** «باقي ٢ د ٢٧ ث» (وبيقول لو الصوت مكتوم). */
    private fun remainingText(): String {
        val clocks = clocks() ?: return if (muted) "مكتوم" else "يُبثّ الآن"
        val text = "باقي " + wordsText(clocks.first)
        return if (muted) "مكتوم · " + text else text
    }

    /** «مضى ٤٢ ث». */
    private fun elapsedText(): String {
        val clocks = clocks() ?: return ""
        return "مضى " + wordsText(clocks.second)
    }

    /** «مدة ٣ د ٩ ث» — من مدة الصوت الحقيقية مش من رقم مكتوب. */
    private fun totalText(): String {
        val clocks = clocks() ?: return ""
        return "مدة " + wordsText(clocks.first + clocks.second)
    }

    /** يعيد بناء الإشعار بنفس المحتوى الحالي (سطر الوقت بيتغيّر كل ١٠ ثواني). */
    private fun refreshNotification() {
        val manager = getSystemService(NotificationManager::class.java) ?: return
        manager.notify(NOTIFICATION_ID, buildNotification())
    }

    private fun notifyState() {
        val intent = Intent(ACTION_STATE).setPackage(packageName)
        intent.putExtra(EXTRA_PLAYING, player?.isPlaying == true)
        intent.putExtra(EXTRA_MUTED, muted)
        sendBroadcast(intent)
    }

    /// عنوان الإشعار والكارت. الصيغة النهائية مستنية نص المصمم؛ لما يوصل
    /// بيتغيّر السطر ده بس، والاسم جاهز في [prayerName].
    private fun notificationTitle(): String {
        // نص المصمم (١٦ ديسمبر ٢٠٢٦): «أذان العصر». الاسم بييجي مع المنبّه من
        // الجدولة، ولو مش موجود (تشغيل من التطبيق مثلًا) بنرجع للصيغة العامة
        // بدل «أذان » وبس.
        val name = prayerName?.trim().orEmpty()
        return if (name.isEmpty()) "الأذان يُبثّ الآن" else "أذان " + name
    }

    private fun buildNotification(): Notification {
        ensureChannel()
        val stop = servicePendingIntent(ACTION_STOP, 1)
        val muteIntent = servicePendingIntent(if (muted) ACTION_UNMUTE else ACTION_MUTE, 2)
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .putExtra(MainActivity.KEY_ADHAN, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        // ألوان الكارت من الثيم المختار: من غير خلفية صريحة، النص الكريمي كان
        // بيقع على سطح الإشعار الأبيض ومش بيتقرا (مقاس ١٦ ديسمبر).
        val theme = WidgetTheme.current(this)
        val card = RemoteViews(packageName, R.layout.adhan_card).apply {
            // خلفية بزوايا مستديرة (٢٦dp) وحد رفيع: بلوك مربّع جوه إشعار
            // مستدير بيبان كصورة ملزوقة، والكريمي على أبيض من غير حد بيبان
            // كعيب رسم (ملاحظة المراجعة ١٦ ديسمبر).
            setInt(R.id.adhan_card_root, "setBackgroundResource", cardBackground())
            setTextColor(R.id.adhan_card_title, theme.text)
            setTextColor(R.id.adhan_card_remaining, theme.secondaryText)
            setTextViewText(R.id.adhan_card_title, notificationTitle())
            // المفصّل: «يُبثّ الآن · تسجيل الحرم المكي · مدة ٣ د ٩ ث».
            val head = mutableListOf("يُبثّ الآن")
            recordingName?.takeIf { it.isNotBlank() }?.let { head.add(it) }
            totalText().takeIf { it.isNotEmpty() }?.let { head.add(it) }
            setTextViewText(
                R.id.adhan_card_remaining,
                if (muted) "مكتوم · " + head.joinToString(" · ")
                else head.joinToString(" · "),
            )
            // شريط التقدّم من elapsed/(elapsed+remaining) — الإجمالي مجموع
            // الاتنين، مش رقم مكتوب في مكان تالت (نص المصمم، ١٦ ديسمبر).
            clocks()?.let { (left, gone) ->
                val total = (left + gone).coerceAtLeast(1)
                val percent = ((gone * 100) / total).toInt().coerceIn(0, 100)
                setProgressBar(R.id.adhan_card_progress, 100, percent, false)
            }
            setTextViewText(R.id.adhan_card_elapsed, elapsedText())
            setTextViewText(R.id.adhan_card_left, remainingText())
            // الزراير مش هنا: التحكم كله من أفعال الإشعار (addAction) عشان
            // السطحين يبقوا من نفس المصدر.
            setOnClickPendingIntent(R.id.adhan_card_root, open)
        }
        // الحالة المطويّة: كارت صف واحد بارتفاع ٦٤dp — العنوان والعدّاد بس.
        // من غيره النظام بيرجع لصف عادي على شاشة القفل (مقاس ١٦ ديسمبر).
        // التحكم مش هنا: أفعال الإشعار تحت هي اللي بتظهر على السطحين.
        val compact = RemoteViews(packageName, R.layout.adhan_card_compact).apply {
            setInt(R.id.adhan_compact_root, "setBackgroundResource", cardBackground())
            setTextColor(R.id.adhan_compact_title, theme.text)
            setTextColor(R.id.adhan_compact_remaining, theme.secondaryText)
            setTextViewText(R.id.adhan_compact_title, notificationTitle())
            // المضغوط: «يُبثّ الآن · باقي ٢ د ٢٧ ث» — اسم التسجيل مكانه
            // المفصّل مش المضغوط (نص المصمم، ١٦ ديسمبر ٢٠٢٦).
            setTextViewText(
                R.id.adhan_compact_remaining,
                if (muted) remainingText() else "يُبثّ الآن · " + remainingText(),
            )
            // الضغط على جسم الكارت بيفتح التطبيق زي الكارت الكبير.
            setOnClickPendingIntent(R.id.adhan_compact_root, open)
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_launcher_monochrome)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            // الكارت مخصّص للقراءة بس (عنوان + عدّاد)، والتحكم كله من
            // `addAction` تحت: مجموعة واحدة في المكان اللي شاشة القفل والدرج
            // بيقروا منه. قبل كده الزراير كانت جوّه الكارت، وشاشة القفل
            // مابترسمش أزرار RemoteViews، فكان أذان شغال بلا أي زرار
            // (مقاس ١٦ ديسمبر: صفر عُقد «إيقاف»/«كتم»).
            // الحالة المخفّضة (مشغّل ما بيعرضش content view) لسه مقروءة:
            // العنوان والنص متظبّطين وبيفتحوا التطبيق.
            // الحقول القياسية كمان: أندرويد ١٢+ بيعيد قولبة الإشعار، وview
            // مخصّص من غير عنوان ونص بيسيب صف فاضي (مقاس ١٦ ديسمبر:
            // android.title=null وandroid.text=null).
            .setContentTitle(notificationTitle())
            .setContentText(
                if (muted) remainingText() else "يُبثّ الآن · " + remainingText(),
            )
            // مفيش subText (١٦ ديسمبر ٢٠٢٦). الهيدر بيطبع اسم التطبيق أصلاً،
            // فـ`android.subText = «ترتيل»` كان بيطلع «ترتيل • ترتيل • now»
            // في هيدر شاشة القفل — نفس الاسم مرتين على أظهر سطح في الجهاز.
            // اتقاس بـ`dumpsys notification --noredact` على f1178285:
            // كارت الأذان (id=7301) subText=«ترتيل»، وإشعار الورد subText=null
            // فبيطلع نضيف. لو احتجنا نحط حاجة هنا بعدين، تكون معلومة حقيقية
            // (اسم المؤذن مش موجود في الإشعار، فالفراغ أصدق من اسم وهمي).
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            // المطوي = الكارت المضغوط، والمفصّل = الكارت الكامل. قبل كده
            // الاتنين كانوا الكارت الكامل، فالمطوي كان أطول من المسموح
            // والنظام بيرجع لقالبه.
            .setCustomContentView(compact)
            .setCustomBigContentView(card)
            // ١٦ ديسمبر ٢٠٢٦ — عيب حقيقي مقاس على شاشة القفل: صفر عُقد
            // لـ«إيقاف» و«كتم» في شجرة النص، في الكارت المطوي والمفصّل،
            // والصوت شغال. السبب: أزرار `RemoteViews` مش أفعال إشعار.
            // شاشة القفل بترسم **أفعال** الإشعار مش الـviews اللي بنعملها
            // inflate. فلازم الفعلين يتسجلوا على الـbuilder كمان.
            //
            // النتيجة الجانبية المتوقعة: في الستارة الأزرار ممكن تظهر مرتين
            // (فعل + زرار الكارت) — وده أرحم من أذان شغال مش قادر توقفه من
            // شاشة القفل. لو الجهاز ورّى التكرار، الحل الصح إن الكارت
            // المخصّص يتشال أو الأفعال تتشال من الستارة، وده قرار بيتاخد
            // بقراءة جهاز مش بالتخمين.
            // إجراءين مش تلاتة: «فتح» اتشال لأنه مكرر — الضغط على جسم
            // الكارت بيفتح التطبيق (نص المصمم، ١٦ ديسمبر ٢٠٢٦).
            .addAction(
                R.drawable.ic_launcher_monochrome,
                if (muted) "إلغاء الكتم" else "كتم الصوت",
                muteIntent,
            )
            .addAction(R.drawable.ic_launcher_monochrome, "إيقاف الأذان", stop)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            // سحب الإشعار = إيقاف الصوت. إشعار مختفي وصوت شغال = عطل.
            .setDeleteIntent(servicePendingIntent(ACTION_STOP, 3))
            .build()
    }

    /** خلفية الكارت حسب الثيم المختار (كل ثيم له drawable بزواياه وحده). */
    private fun cardBackground(): Int = when (WidgetTheme.storedThemeId(this)) {
        "parchment", "waraq" -> R.drawable.adhan_card_bg_parchment
        "nile", "nili" -> R.drawable.adhan_card_bg_nile
        "abbasid", "abbasi" -> R.drawable.adhan_card_bg_abbasid
        "day" -> R.drawable.adhan_card_bg_day
        "night" -> R.drawable.adhan_card_bg_night
        else -> R.drawable.adhan_card_bg_mihrab
    }


    private fun servicePendingIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, AdhanPlaybackService::class.java).setAction(action)
        return PendingIntent.getService(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        // القناة القديمة (IMPORTANCE_LOW) بتتشال مرة واحدة بس عند الترقية:
        // أهمية القناة ما بتتغيّرش بعد إنشائها. **القناة الجديدة ما تتشالش
        // أبدًا** بعد كده — إعدادات المستخدم فيها (الصوت، الاهتزاز، الأهمية،
        // الظهور على شاشة القفل) بتضيع مع الحذف، فكانت بتترجع للافتراضي كل
        // أذان (مقاس ١٦ ديسمبر: mDeleted=true بعد نهاية الأذان).
        for (legacy in LEGACY_CHANNEL_IDS) manager.deleteNotificationChannel(legacy)
        val channel = NotificationChannel(
            CHANNEL_ID,
            "تشغيل الأذان",
            // الأهمية عالية عشان الكارت يطلع في وش المستخدم، والصوت من
            // المشغّل مش من القناة (قناة صامتة عشان ما يبقاش صوتين).
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "إشعار التحكم في الأذان أثناء تشغيله"
            setSound(null, null)
            // الأذان حدث عام على تليفون صاحبه، ومفيش فيه حاجة خاصة تتخبّى:
            // الظهور على شاشة القفل معناه إن زرار «إيقاف الأذان» متاح من غير
            // ما المستخدم يفتح القفل (ملاحظة المراجعة ١٦ ديسمبر).
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    override fun onDestroy() {
        ticker.removeCallbacks(tickRunnable)
        releasePlayer()
        session?.release()
        session = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val TAG = "TarteelAdhan"
        private const val CHANNEL_ID = "adhan_playback_v3"

        /**
         * قنوات الإصدارات السابقة: `adhan_playback` (أهمية منخفضة) و
         * `adhan_playback_v2` (من غير ظهور على شاشة القفل). بتتشال مرة واحدة
         * عند الترقية، وبعد كده القناة الحالية ما تتشالش أبدًا.
         */
        private val LEGACY_CHANNEL_IDS = listOf("adhan_playback", "adhan_playback_v2")
        private const val NOTIFICATION_ID = 7301

        /** كل ١٠ ثواني: سطر الوقت الباقي بيتحدّث من غير ما الصوت يتأثر. */
        private const val TICK_MS = 10_000L

        const val ACTION_START = "com.tarteel.app.adhan.START"
        const val ACTION_STOP = "com.tarteel.app.adhan.STOP"
        const val ACTION_MUTE = "com.tarteel.app.adhan.MUTE"
        const val ACTION_UNMUTE = "com.tarteel.app.adhan.UNMUTE"
        const val ACTION_STATE = "com.tarteel.app.adhan.STATE"
        const val EXTRA_RESOURCE = "resource"
        const val EXTRA_PRAYER = "prayer"
        const val EXTRA_RECORDING = "recording"
        const val EXTRA_PLAYING = "playing"
        const val EXTRA_MUTED = "muted"

        /** يبدأ التشغيل من المستقبِل أو من التطبيق. */
        fun start(
            context: Context,
            resource: String,
            prayer: String? = null,
            recording: String? = null,
        ) {
            val intent = Intent(context, AdhanPlaybackService::class.java)
                .putExtra(EXTRA_RESOURCE, resource)
                .putExtra(EXTRA_PRAYER, prayer)
                .putExtra(EXTRA_RECORDING, recording)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.startService(
                Intent(context, AdhanPlaybackService::class.java).setAction(ACTION_STOP),
            )
        }

        fun mute(context: Context) {
            context.startService(
                Intent(context, AdhanPlaybackService::class.java).setAction(ACTION_MUTE),
            )
        }
    }
}
