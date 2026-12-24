// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/media/image_cache_manager.dart';

void main() {
  test('bounded image service rejects a response above its limit', () async {
    final service = BoundedHttpFileService(
      client: MockClient(
        (request) async => http.Response.bytes(
          List<int>.filled(32, 1),
          200,
          headers: {'content-type': 'image/jpeg'},
        ),
      ),
      maxBytes: 8,
    );

    await expectLater(
      service
          .get('https://example.com/cover.jpg')
          .then((response) => response.content.drain<void>()),
      throwsA(anything),
    );
  });

  test('bounded image service rejects non-HTTPS image URLs', () async {
    final service = BoundedHttpFileService(
      client: MockClient(
        (request) async => http.Response.bytes(const [1, 2, 3], 200),
      ),
    );

    await expectLater(
      service.get('http://example.com/cover.jpg'),
      throwsArgumentError,
    );
  });

  test('bounded image service streams a response under the limit', () async {
    final service = BoundedHttpFileService(
      client: MockClient(
        (request) async => http.Response.bytes(
          List<int>.filled(4, 1),
          200,
          headers: {'content-type': 'image/jpeg'},
        ),
      ),
      maxBytes: 8,
    );

    final response = await service.get('https://example.com/cover.jpg');
    final bytes = await response.content.fold<int>(
      0,
      (total, chunk) => total + chunk.length,
    );
    expect(bytes, 4);
  });
}
