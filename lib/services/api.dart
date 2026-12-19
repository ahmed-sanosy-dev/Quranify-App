import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:quran_fi/services/audio_endpoints.dart';
import 'package:quran_fi/models/surah.dart';

const baseURL = "https://api.quran.com/api/v4";

/// FR-38: أنواع أخطاء الشبكة، والواجهة تترجمها إلى رسالة عربية.
enum ApiErrorKind { network, notFound, server, parse }

class ApiException implements Exception {
  const ApiException(this.kind, this.details);

  final ApiErrorKind kind;
  final String details;

  @override
  String toString() => 'ApiException(${kind.name}): $details';
}

ApiException _errorForStatus(int statusCode, String url) {
  if (statusCode == 404) return ApiException(ApiErrorKind.notFound, url);
  return ApiException(ApiErrorKind.server, '$url -> $statusCode');
}

/// عدد محاولات الشبكة: محاولة أولى ومحاولة إعادة واحدة محدودة (FR-20).
const int kNetworkAttempts = 2;

/// مهلة كل محاولة شبكة.
const Duration kNetworkTimeout = Duration(seconds: 20);

/// المهلة قبل المحاولة الثانية.
const Duration kRetryDelay = Duration(milliseconds: 600);

/// طلب GET بمهلة ومحاولة إعادة واحدة عند فشل الشبكة فقط.
///
/// 404 لا تُعاد لأنها لن تتغيّر، و5xx تُعاد مرة واحدة لأنها غالبًا عارضة.
/// [client] يُمرَّر في الاختبارات فقط.
Future<http.Response> _get(Uri url, {http.Client? client}) async {
  final http.Client httpClient = client ?? http.Client();
  ApiException? lastError;

  for (int attempt = 1; attempt <= kNetworkAttempts; attempt++) {
    try {
      final http.Response response =
          await httpClient.get(url).timeout(kNetworkTimeout);
      if (response.statusCode >= 500 && attempt < kNetworkAttempts) {
        lastError = _errorForStatus(response.statusCode, url.toString());
        await Future<void>.delayed(kRetryDelay);
        continue;
      }
      return response;
    } on TimeoutException {
      lastError = ApiException(ApiErrorKind.network, url.toString());
    } on SocketException {
      lastError = ApiException(ApiErrorKind.network, url.toString());
    } on http.ClientException {
      lastError = ApiException(ApiErrorKind.network, url.toString());
    }
    if (attempt < kNetworkAttempts) {
      await Future<void>.delayed(kRetryDelay);
    }
  }

  throw lastError ?? ApiException(ApiErrorKind.network, url.toString());
}

/// طلب GET بمهلة ومحاولة إعادة واحدة، متاح لخدمات التطبيق التانية.
Future<http.Response> apiGet(Uri url, {http.Client? client}) =>
    _get(url, client: client);

Future<List<Surah>> getSurahs({http.Client? client}) async {
  final url = Uri.parse("$baseURL/chapters");
  final response = await _get(url, client: client);

  if (response.statusCode == 200) {
    try {
      final surahs = jsonDecode(response.body)["chapters"];
      return List.generate(
          surahs.length, (index) => Surah.fromJson(surahs[index]));
    } catch (e) {
      throw ApiException(ApiErrorKind.parse, e.toString());
    }
  } else {
    throw _errorForStatus(response.statusCode, url.toString());
  }
}

Future<String> getRecitionUrl(int recitatorId, int surahNumber,
    {http.Client? client}) async {
  if (AudioEndpoints.hasOverride) {
    return AudioEndpoints.surahUrl(surahNumber);
  }
  // check if its Yasser Al-Dosar
  if (recitatorId == 92) {
    return "https://server11.mp3quran.net/yasser/${surahNumber.toString().padLeft(3, "0")}.mp3";
  } else {
    final url =
        Uri.parse("$baseURL/chapter_recitations/$recitatorId/$surahNumber");

    final response = await _get(url, client: client);

    if (response.statusCode == 200) {
      try {
        return jsonDecode(response.body)["audio_file"]["audio_url"];
      } catch (e) {
        throw ApiException(ApiErrorKind.parse, e.toString());
      }
    } else {
      throw _errorForStatus(response.statusCode, url.toString());
    }
  }
}
