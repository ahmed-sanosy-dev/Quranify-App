# المرحلة ٦ — التنزيل (FR-25 وFR-33)

## ما بُني

الشاشة وطبقتها، والاثنان مختبَران:

| الملف | الدور |
| --- | --- |
| `lib/services/download_source.dart` | عقد مصدر المحتوى: `DownloadSource`، `DownloadProgress`، `DownloadUnavailable`، و`ContentSyncSource` |
| `lib/services/download_manager.dart` | الطابور والحالات: `queued`/`running`/`paused`/`done`/`failed`، مع الحفظ في `SharedPreferences` تحت المفتاح `downloads` |
| `test/download_manager_test.dart` | ٩ اختبارات: البدء، التقدّم، طابور واحد في كل مرة، إيقاف/استئناف، إلغاء، حذف جماعي، فشل وإعادة محاولة، منصة غير مدعومة، استعادة بعد إعادة التشغيل، منع التكرار |
| `lib/pages/downloads_page.dart` | شاشة الحالة: ملاحظة أندرويد، عدد المهام، حذف الكل، ولكل مهمة تسميتها وأيقونتها ونسبة تقدّمها ورسالة فشلها وأزرارها |
| `test/downloads_page_test.dart` | ٣ اختبارات: القائمة الفاضية والملاحظة، عرض الحالات الخمس بأسمائها وأزرارها، حذف الكل يفرّغ القائمة |

مدخل الشاشة من الإعدادات: صف «التنزيلات» أسفل «شارك التطبيق». التسجيل في
`service_locator` بمصدر `ContentSyncSource`.

FR-25: شاشة الحالة ستقرأ من `DownloadManager.tasks` (انتظار، تقدّم، نجاح، فشل، حذف).
FR-33: الإيقاف والاستئناف والإلغاء والحذف الجماعي كلها منفَّذة في الطبقة نفسها، لا في الواجهة.

## القيد الملزم

مستندات Quran Foundation تفرض Content Sync مسارًا وحيدًا لنسخة أوفلاين:
`https://apis.quran.foundation/content/api/v4/resources/sync`.
النداء يحتاج ترويسَتَي `x-client-id` و`x-auth-token` من Developer Console،
والبناء بلا بيانات اعتماد يفشل برسالة عربية واضحة (`DownloadUnavailable`)
بدل تنزيل صامت أو خطأ خام. لا مفتاح في المستودع ولا في أي ملف:
القيم تُمرَّر وقت البناء عبر `--dart-define=QF_CLIENT_ID=... --dart-define=QF_AUTH_TOKEN=...`
أو من الخزنة.

لا يُبنى التنزيل من ردود الـAPI العادية، ولا يُخزَّن المحتوى في مجلد مشترك
مع تطبيقات أخرى، ويُحدَّث ويُحذف مع Content Sync، مع إسناد Quran Foundation
والقارئ. هذه الشروط مسجّلة كقرار في الـPRD بتاريخ ١٠ ديسمبر.

## المنصة

التنزيل لأندرويد فقط (`DownloadManager.isSupported`). على الويب تبقى المهام في
الطابور ولا يُنادى المصدر، والواجهة تعرض ملاحظة بدل أزرار لا تعمل.
