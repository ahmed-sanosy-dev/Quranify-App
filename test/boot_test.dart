// فتح التطبيق لا يتوقف على نجاح خدمة الصوت (إصلاح تعليق ما بعد الإيقاف الإجباري).
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/boot.dart';

class _FakeHandler extends BaseAudioHandler {}

void main() {
  test('خدمة الصوت لو رمت خطأ، التطبيق يفتح بمعالج صامت', () async {
    final handler = await safeInitAudioService(
      init: () async => throw StateError('foreground service not allowed'),
    );
    expect(handler, isA<AudioHandler>());
    expect(handler, isNot(isA<_FakeHandler>()));
  });

  test('خدمة الصوت لو علّقت، المهلة ترجع معالجًا صامتًا بدل تعليق التطبيق',
      () async {
    final never = Completer<AudioHandler>();
    final started = DateTime.now();
    final handler = await safeInitAudioService(
      timeout: const Duration(milliseconds: 50),
      init: () => never.future,
    );
    final elapsed = DateTime.now().difference(started);
    expect(handler, isA<AudioHandler>());
    expect(elapsed.inMilliseconds, lessThan(2000));
  });

  test('لو الخدمة اشتغلت، نفس المعالج هو اللي يرجع', () async {
    final real = _FakeHandler();
    final handler = await safeInitAudioService(init: () async => real);
    expect(identical(handler, real), isTrue);
  });
}
