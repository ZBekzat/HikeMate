import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../storage/secure_store.dart';
import 'api_exception.dart';

// Барлық сыртқы сервистерге ортақ HTTP қабаты: URL, timeout, жауап тексеру және қате түрлендіру.
class ApiClient {
  ApiClient(
    this.client, {
    required this.host,
    required this.secureStore,
    this.timeout = const Duration(seconds: 10),
  });
  // Берілген transport тестте mock болуы мүмкін; host, token store және timeout бір клиентте жиналады.
  final http.Client client;
  final String host;
  final SecureStore secureStore;
  final Duration timeout;

  // GET деректі оқиды; query параметрлері URL-ге қосылады.
  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
    String? hostOverride,
    bool authenticated = false,
  }) async => _decode(
    // URI.https path пен query-ді кодтап, сұраудағы арнайы символдардың құрылымды бұзуын болдырмайды.
    await _send(
      'GET',
      Uri.https(hostOverride ?? host, path, query),
      authenticated: authenticated,
    ),
  );
  // JSON POST жаңа жазба немесе JSON негізіндегі сұраныс жібереді.
  Future<dynamic> post(
    String path,
    Object body, {
    String? hostOverride,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async => _decode(
    // JSON body API CRUD интерфейстеріне бірдей сериализация қағидасын қолданады.
    await _send(
      'POST',
      Uri.https(hostOverride ?? host, path),
      body: body,
      authenticated: authenticated,
      expectedStatuses: expectedStatuses,
    ),
  );
  // Form POST Overpass QL сияқты x-www-form-urlencoded пішімін қажет ететін endpoint үшін қолданылады.
  Future<dynamic> postForm(
    String path,
    Map<String, String> fields, {
    String? hostOverride,
    bool authenticated = false,
    Map<String, String>? extraHeaders,
  }) async => _decode(
    // QL мәтіні bodyFields арқылы form-urlencoded кодталады; жолды URL ішінде ұзын параметр етпейді.
    await _send(
      'POST',
      Uri.https(hostOverride ?? host, path),
      formFields: fields,
      authenticated: authenticated,
      extraHeaders: extraHeaders,
    ),
  );
  // PUT берілген идентификатордағы жазбаны JSON body арқылы жаңартады.
  Future<dynamic> put(
    String path,
    Object body, {
    String? hostOverride,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async => _decode(
    // PUT ресурс URI-сін сақтап, берілген толық JSON мәнін жаңарту үшін жібереді.
    await _send(
      'PUT',
      Uri.https(hostOverride ?? host, path),
      body: body,
      authenticated: authenticated,
      expectedStatuses: expectedStatuses,
    ),
  );
  // DELETE жазбаны жояды; жауап body міндетті емес болғандықтан JSON қайтармайды.
  Future<void> delete(
    String path, {
    String? hostOverride,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async {
    // DELETE сәтті status-ты тексереді, бірақ бос 204 body-ді JSON ретінде талдамайды.
    await _send(
      'DELETE',
      Uri.https(hostOverride ?? host, path),
      authenticated: authenticated,
      expectedStatuses: expectedStatuses,
    );
  }

  // HTTP әдістеріне ортақ transport: тақырыптарды, қажет болса токенді және timeout-ты орнатады.
  Future<http.Response> _send(
    String method,
    Uri uri, {
    Object? body,
    Map<String, String>? formFields,
    Map<String, String>? extraHeaders,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async {
    // Stopwatch тек debug log үшін; production сұрауының нәтижесін не timeout саясатын өзгертпейді.
    final watch = Stopwatch()..start();
    int? status;
    try {
      // Token тек authenticated сұрауда оқылады; public weather/maps/trips endpoint-терге жіберілмейді.
      final token = authenticated ? await secureStore.readToken() : null;
      final headers = <String, String>{
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
        if (formFields != null)
          'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
        if (token != null) 'Authorization': 'Bearer $token',
        ...?extraHeaders,
      };
      // Бір Request нысанында JSON және form body бір уақытта берілмейді.
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      if (formFields != null) request.bodyFields = formFields;
      // Stream жіберуді де, толық body оқуды да timeout шектейді.
      final streamed = await client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);
      status = response.statusCode;
      _check(response, expectedStatuses: expectedStatuses);
      return response;
    } on SocketException {
      // Сокет және transport timeout қателері UI-ға бір NoConnection түрі болып беріледі.
      throw const NoConnectionException();
    } on TimeoutException {
      throw const NoConnectionException('The request timed out.');
    } on http.ClientException {
      throw const NoConnectionException();
    } finally {
      watch.stop();
      if (kDebugMode) {
        developer.log(
          '$method ${uri.path} status ${status ?? 'no response'} in ${watch.elapsedMilliseconds} ms',
          name: 'api',
        );
      }
    }
  }

  // HTTP статусын домендік қателерге бөледі, сонда интерфейс 401/404/429/5xx-ті ажырата алады.
  void _check(http.Response response, {Set<int>? expectedStatuses}) {
    // 2xx жауапты қабылдайды, бірақ caller шектеулі status жиынын сұраса нақтысын да тексереді.
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (expectedStatuses != null &&
          !expectedStatuses.contains(response.statusCode)) {
        throw BadResponseException(
          'Unexpected success status ${response.statusCode}; expected ${expectedStatuses.join(' or ')}.',
        );
      }
      return;
    }
    // Әр status нақты exception-ға айналады, сонда feature қабаты retry/validation-ды ажырата алады.
    switch (response.statusCode) {
      case 401:
        throw const UnauthorizedException();
      case 404:
        throw const NotFoundException();
      case 429:
        throw const RateLimitException();
      case >= 400 && < 500:
        throw ValidationException(
          'Request rejected (${response.statusCode})${_apiReason(response.body)}.',
        );
      case >= 500:
        throw ServerException(response.statusCode);
      default:
        throw const BadResponseException();
    }
  }

  String _apiReason(String body) {
    // Сервер ұсынған reason/message/error мәтінін тек JSON картадан іздейді.
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final reason =
            decoded['reason'] ?? decoded['message'] ?? decoded['error'];
        if (reason is String && reason.trim().isNotEmpty) {
          return ': ${reason.trim()}';
        }
      }
    } on FormatException {
      // Keep the status message when an error body is not valid JSON.
    }
    return '';
  }

  // Бос жауапты null ретінде, ал жарамды JSON-ды Dart объектісі ретінде береді.
  dynamic _decode(http.Response response) {
    // Бос 204 жауабы null болады; өзге дене жарамды JSON болмаса қате жауап ретінде белгіленеді.
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const BadResponseException('The server sent malformed JSON.');
    }
  }
}
