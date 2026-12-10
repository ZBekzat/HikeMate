import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../storage/secure_store.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient(
    this.client, {
    required this.host,
    required this.secureStore,
    this.timeout = const Duration(seconds: 10),
  });
  final http.Client client;
  final String host;
  final SecureStore secureStore;
  final Duration timeout;

  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
    String? hostOverride,
    bool authenticated = false,
  }) async => _decode(
    await _send(
      'GET',
      Uri.https(hostOverride ?? host, path, query),
      authenticated: authenticated,
    ),
  );
  Future<dynamic> post(
    String path,
    Object body, {
    String? hostOverride,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async => _decode(
    await _send(
      'POST',
      Uri.https(hostOverride ?? host, path),
      body: body,
      authenticated: authenticated,
      expectedStatuses: expectedStatuses,
    ),
  );
  Future<dynamic> postForm(
    String path,
    Map<String, String> fields, {
    String? hostOverride,
    bool authenticated = false,
    Map<String, String>? extraHeaders,
  }) async => _decode(
    await _send(
      'POST',
      Uri.https(hostOverride ?? host, path),
      formFields: fields,
      authenticated: authenticated,
      extraHeaders: extraHeaders,
    ),
  );
  Future<dynamic> put(
    String path,
    Object body, {
    String? hostOverride,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async => _decode(
    await _send(
      'PUT',
      Uri.https(hostOverride ?? host, path),
      body: body,
      authenticated: authenticated,
      expectedStatuses: expectedStatuses,
    ),
  );
  Future<void> delete(
    String path, {
    String? hostOverride,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async {
    await _send(
      'DELETE',
      Uri.https(hostOverride ?? host, path),
      authenticated: authenticated,
      expectedStatuses: expectedStatuses,
    );
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Object? body,
    Map<String, String>? formFields,
    Map<String, String>? extraHeaders,
    bool authenticated = false,
    Set<int>? expectedStatuses,
  }) async {
    final watch = Stopwatch()..start();
    int? status;
    try {
      final token = authenticated ? await secureStore.readToken() : null;
      final headers = <String, String>{
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
        if (formFields != null)
          'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
        if (token != null) 'Authorization': 'Bearer $token',
        ...?extraHeaders,
      };
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      if (formFields != null) request.bodyFields = formFields;
      final streamed = await client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);
      status = response.statusCode;
      _check(response, expectedStatuses: expectedStatuses);
      return response;
    } on SocketException {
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

  void _check(http.Response response, {Set<int>? expectedStatuses}) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (expectedStatuses != null &&
          !expectedStatuses.contains(response.statusCode)) {
        throw BadResponseException(
          'Unexpected success status ${response.statusCode}; expected ${expectedStatuses.join(' or ')}.',
        );
      }
      return;
    }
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

  dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const BadResponseException('The server sent malformed JSON.');
    }
  }
}
