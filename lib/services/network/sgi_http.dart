// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Shared HTTP entry point for the remote catalogues, maps and holidays.
///
/// The previous services used top-level `http.get`/`post`, which creates and
/// closes a client per call and has no body limit or retry policy. This client
/// keeps connections alive, bounds every JSON body, and retries only transient
/// failures (408, 429 and 5xx) with exponential backoff.
abstract final class SgiHttp {
  /// Generic product identifier: third parties only see the app name and
  /// their normal HTTP metadata, never a personal email or repository URL.
  static const String userAgent = 'SGI';
  static const Duration defaultTimeout = Duration(seconds: 12);
  static const int defaultMaxJsonBytes = 2 * 1024 * 1024;
  static const int _maxErrorPreviewBytes = 64 * 1024;

  /// Every SGI-owned request must use TLS. Callers build HTTPS URIs, and this
  /// central guard keeps a future call site from silently downgrading to HTTP.
  static void _requireHttps(Uri uri) {
    if (uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
      throw ArgumentError.value(
        uri.toString(),
        'uri',
        'SGI network requests must use an https:// URL.',
      );
    }
  }

  static final http.Client _client = _TimeoutClient(
    http.Client(),
    timeout: defaultTimeout,
  );

  @visibleForTesting
  static void setClientForTest(http.Client client) => _testClient = client;
  static http.Client? _testClient;

  static http.Client get _active => _testClient ?? _client;

  static Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration timeout = defaultTimeout,
    int maxBytes = defaultMaxJsonBytes,
    int retries = 2,
    bool Function(int status)? isRetryable,
    http.Client? client,
  }) {
    _requireHttps(uri);
    return _requestJson(
      () => http.Request('GET', uri)
        ..headers.addAll({
          'User-Agent': userAgent,
          'Accept': 'application/json',
          ...?headers,
        }),
      timeout: timeout,
      maxBytes: maxBytes,
      retries: retries,
      isRetryable: isRetryable,
      client: client,
    );
  }

  static Future<Object?> postJson(
    Uri uri, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
    Duration timeout = defaultTimeout,
    int maxBytes = defaultMaxJsonBytes,
    int retries = 1,
    bool Function(int status)? isRetryable,
    http.Client? client,
  }) {
    _requireHttps(uri);
    return _requestJson(
      () => http.Request('POST', uri)
        ..headers.addAll({
          'User-Agent': userAgent,
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          ...?headers,
        })
        ..body = jsonEncode(body),
      timeout: timeout,
      maxBytes: maxBytes,
      retries: retries,
      isRetryable: isRetryable,
      client: client,
    );
  }

  static Future<Object?> _requestJson(
    http.BaseRequest Function() build, {
    required Duration timeout,
    required int maxBytes,
    required int retries,
    bool Function(int status)? isRetryable,
    http.Client? client,
  }) async {
    final active = client ?? _active;
    final deadline = DateTime.now().add(timeout);
    Duration remaining() {
      final left = deadline.difference(DateTime.now());
      if (left <= Duration.zero) {
        throw TimeoutException('SGI HTTP request timed out.', timeout);
      }
      return left;
    }

    for (var attempt = 0; ; attempt++) {
      final request = build();
      final response = await active.send(request).timeout(remaining());
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // The timeout on send() only covers the response headers. Without a
        // deadline here, a server that sends headers and then stalls leaves
        // the caller waiting forever.
        final bytes = await readBounded(
          response.stream,
          maxBytes: maxBytes,
          declaredLength: response.contentLength,
        ).timeout(remaining());
        return jsonDecode(utf8.decode(bytes));
      }

      final retry =
          attempt < retries &&
          (isRetryable?.call(response.statusCode) ??
              (response.statusCode == 408 ||
                  response.statusCode == 429 ||
                  response.statusCode >= 500));
      if (!retry) {
        final bytes = await _drainBounded(
          response.stream,
          _maxErrorPreviewBytes,
        );
        throw SgiHttpException(
          statusCode: response.statusCode,
          uri: request.url,
          bodyPreview: utf8.decode(bytes, allowMalformed: true),
        );
      }

      await _discardBounded(response.stream).timeout(remaining());
      final delay = _retryDelay(attempt, response.headers['retry-after']);
      if (delay >= remaining()) {
        throw TimeoutException(
          'SGI HTTP retry would pass the deadline.',
          timeout,
        );
      }
      await Future<void>.delayed(delay);
    }
  }

  static Duration _retryDelay(int attempt, String? retryAfter) {
    final seconds = int.tryParse(retryAfter ?? '');
    if (seconds != null && seconds >= 0 && seconds <= 30) {
      return Duration(seconds: seconds);
    }
    final millis = math.min(4000, 300 * (1 << attempt));
    return Duration(milliseconds: millis);
  }

  /// Streams a GET response into [file] without buffering it.
  ///
  /// Enforces [maxBytes] on the declared length and on every received chunk,
  /// and applies [timeout] to the connection/headers and [idleTimeout]
  /// between chunks so a stalled server cannot hang the download forever.
  /// Returns the number of bytes written; a failed call may leave a partial
  /// file for the caller to delete.
  static Future<int> downloadToFile(
    Uri uri, {
    required File file,
    required int maxBytes,
    Duration timeout = defaultTimeout,
    Duration idleTimeout = const Duration(seconds: 30),
    http.Client? client,
  }) async {
    _requireHttps(uri);
    final active = client ?? _active;
    final request = http.Request('GET', uri)
      ..headers.addAll({'User-Agent': userAgent});
    final response = await active.send(request).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await _discardBounded(response.stream).timeout(timeout);
      throw SgiHttpException(statusCode: response.statusCode, uri: uri);
    }
    final declared = response.contentLength;
    if (declared != null && declared > maxBytes) {
      await _cancelStream(response.stream);
      throw SgiBodyTooLargeException(declared, maxBytes);
    }
    final sink = file.openWrite();
    var total = 0;
    try {
      await for (final chunk in response.stream.timeout(idleTimeout)) {
        total += chunk.length;
        if (total > maxBytes) {
          throw SgiBodyTooLargeException(total, maxBytes);
        }
        sink.add(chunk);
      }
    } finally {
      await sink.close();
    }
    return total;
  }

  /// Reads a response stream while enforcing [maxBytes]. A declared length
  /// above the limit is rejected before the body is consumed; an actual body
  /// above the limit cancels the stream instead of draining it forever.
  static Future<Uint8List> readBounded(
    Stream<List<int>> stream, {
    required int maxBytes,
    int? declaredLength,
  }) async {
    if (declaredLength != null && declaredLength > maxBytes) {
      await _cancelStream(stream);
      throw SgiBodyTooLargeException(declaredLength, maxBytes);
    }
    final completer = Completer<Uint8List>();
    final builder = BytesBuilder(copy: false);
    var total = 0;
    late final StreamSubscription<List<int>> subscription;
    subscription = stream.listen(
      (chunk) {
        total += chunk.length;
        if (total > maxBytes) {
          unawaited(subscription.cancel());
          if (!completer.isCompleted) {
            completer.completeError(SgiBodyTooLargeException(total, maxBytes));
          }
          return;
        }
        builder.add(chunk);
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.completeError(error, stack);
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete(builder.takeBytes());
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  static Future<void> _cancelStream(Stream<List<int>> stream) async {
    final subscription = stream.listen(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    await subscription.cancel();
  }

  /// Discards a bounded prefix of an unwanted error body, then cancels the
  /// stream so a huge or endless 5xx body cannot be downloaded in full.
  static Future<void> _discardBounded(
    Stream<List<int>> stream, {
    int maxBytes = 64 * 1024,
  }) async {
    final completer = Completer<void>();
    var total = 0;
    late final StreamSubscription<List<int>> subscription;
    subscription = stream.listen(
      (chunk) {
        total += chunk.length;
        if (total > maxBytes) {
          unawaited(subscription.cancel());
          if (!completer.isCompleted) completer.complete();
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.complete();
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  static Future<Uint8List> _drainBounded(
    Stream<List<int>> stream,
    int maxBytes,
  ) async {
    try {
      return await readBounded(stream, maxBytes: maxBytes);
    } catch (_) {
      return Uint8List(0);
    }
  }

  static void close() => _client.close();
}

class SgiHttpException implements Exception {
  const SgiHttpException({
    required this.statusCode,
    required this.uri,
    this.bodyPreview = '',
  });

  final int statusCode;
  final Uri? uri;
  final String bodyPreview;

  @override
  String toString() => 'HTTP $statusCode for $uri';
}

class SgiBodyTooLargeException implements Exception {
  const SgiBodyTooLargeException(this.receivedBytes, this.maxBytes);

  final int receivedBytes;
  final int maxBytes;

  @override
  String toString() =>
      'HTTP body of $receivedBytes bytes exceeds the $maxBytes-byte limit.';
}

class _TimeoutClient extends http.BaseClient {
  _TimeoutClient(this._inner, {required this.timeout});

  final http.Client _inner;
  final Duration timeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request).timeout(timeout);

  @override
  void close() => _inner.close();
}
