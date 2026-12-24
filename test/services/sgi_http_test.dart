// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/network/sgi_http.dart';

void main() {
  test('retries a transient server error and returns decoded JSON', () async {
    var calls = 0;
    SgiHttp.setClientForTest(
      MockClient((request) async {
        calls++;
        if (calls == 1) return http.Response('busy', 503);
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );

    final result = await SgiHttp.getJson(Uri.parse('https://example.com/data'));

    expect(calls, 2);
    expect(result, {'ok': true});
  });

  test('rejects a body above the byte budget', () async {
    SgiHttp.setClientForTest(
      MockClient(
        (request) async => http.Response(
          '0123456789',
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    await expectLater(
      SgiHttp.getJson(Uri.parse('https://example.com/large'), maxBytes: 4),
      throwsA(isA<SgiBodyTooLargeException>()),
    );
  });

  test('times out while the response body is stalled', () async {
    final controller = StreamController<List<int>>();
    addTearDown(controller.close);
    SgiHttp.setClientForTest(_StallingClient(controller.stream));

    await expectLater(
      SgiHttp.getJson(
        Uri.parse('https://example.com/stalled'),
        timeout: const Duration(milliseconds: 50),
      ),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('does not retry a deterministic client error', () async {
    var calls = 0;
    SgiHttp.setClientForTest(
      MockClient((request) async {
        calls++;
        return http.Response('not found', 404);
      }),
    );

    await expectLater(
      SgiHttp.getJson(Uri.parse('https://example.com/missing')),
      throwsA(isA<SgiHttpException>()),
    );
    expect(calls, 1);
  });
  test(
    'cancels an oversized retryable error body instead of draining it',
    () async {
      final controller = StreamController<List<int>>();
      addTearDown(controller.close);
      var calls = 0;
      SgiHttp.setClientForTest(
        _RetryOversizedClient(() {
          calls++;
          if (calls == 1) {
            controller.add(List<int>.filled(128 * 1024, 1));
            return controller.stream;
          }
          return Stream.value(utf8.encode('{"ok":true}'));
        }),
      );

      final result = await SgiHttp.getJson(
        Uri.parse('https://example.com/retry-large-error'),
        timeout: const Duration(seconds: 2),
        retries: 1,
      );

      expect(calls, 2);
      expect(result, {'ok': true});
    },
  );

  test('rejects non-HTTPS URLs before touching the network', () async {
    var called = false;
    SgiHttp.setClientForTest(
      MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      }),
    );

    expect(
      () => SgiHttp.getJson(Uri.parse('http://example.com/data')),
      throwsArgumentError,
    );
    expect(
      () => SgiHttp.postJson(
        Uri.parse('http://example.com/data'),
        body: const {'a': 1},
      ),
      throwsArgumentError,
    );
    expect(called, isFalse);
  });

  test('uses a generic User-Agent without personal metadata', () async {
    http.Request? seen;
    SgiHttp.setClientForTest(
      MockClient((request) async {
        seen = request;
        return http.Response('{}', 200);
      }),
    );

    await SgiHttp.getJson(Uri.parse('https://example.com/data'));

    expect(seen!.headers['User-Agent'], 'SGI');
    expect(seen!.headers['User-Agent'], isNot(contains('@')));
    expect(seen!.headers['User-Agent'], isNot(contains('github')));
  });
}

class _RetryOversizedClient extends http.BaseClient {
  _RetryOversizedClient(this.bodyForCall);

  final Stream<List<int>> Function() bodyForCall;
  var _call = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    _call++;
    if (_call == 1) {
      return http.StreamedResponse(bodyForCall(), 503);
    }
    return http.StreamedResponse(bodyForCall(), 200);
  }
}

class _StallingClient extends http.BaseClient {
  _StallingClient(this.stream);

  final Stream<List<int>> stream;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(stream, 200);
}
