// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart' as fcm;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Cache for remote covers and place photos.
///
/// `cached_network_image` defaults to 200 objects / 30 days with no byte cap
/// and no request timeout. A handful of large posters could therefore fill the
/// device and make local writes fail. This manager bounds the response size,
/// applies a timeout, and enforces a separate byte budget on disk.
abstract final class SgiImageCache {
  static const String cacheKey = 'sgi_remote_images_v1';
  // Keep the worst case inside the byte budget without reading the cache on
  // every download: 24 objects x 4 MiB = 96 MiB.
  static const int maxImageBytes = 4 * 1024 * 1024;
  static const int maxCacheBytes = 96 * 1024 * 1024;

  static final fcm.CacheManager manager = fcm.CacheManager(
    fcm.Config(
      cacheKey,
      stalePeriod: const Duration(days: 14),
      maxNrOfCacheObjects: 24,
      fileService: BoundedHttpFileService(
        timeout: const Duration(seconds: 15),
        maxBytes: maxImageBytes,
      ),
    ),
  );

  /// Deletes the new cache and the legacy `libCachedImageData` directory, and
  /// clears the decoded-image cache so no previous user's cover stays in RAM.
  static Future<void> clearAll() async {
    try {
      await manager.emptyCache();
    } catch (_) {
      // A missing cache directory is already empty.
    }
    try {
      await fcm.DefaultCacheManager().emptyCache();
    } catch (_) {
      // Legacy cache may not exist on a fresh install.
    }
    try {
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    } catch (_) {
      // PaintingBinding is absent in pure unit tests.
    }
  }

  /// Evicts least-recently-used files until the cache fits [maxBytes].
  static Future<void> enforceBudget({int maxBytes = maxCacheBytes}) async {
    try {
      final root = await getTemporaryDirectory();
      final directory = Directory('${root.path}/$cacheKey');
      if (!await directory.exists()) return;
      final files = <({File file, DateTime modified, int size})>[];
      var total = 0;
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final stat = await entity.stat();
        files.add((file: entity, modified: stat.modified, size: stat.size));
        total += stat.size;
      }
      if (total <= maxBytes) return;
      files.sort((a, b) => a.modified.compareTo(b.modified));
      for (final entry in files) {
        if (total <= maxBytes) break;
        try {
          await entry.file.delete();
          total -= entry.size;
        } catch (_) {
          // A file held by the image decoder will be retried next time.
        }
      }
    } catch (_) {
      // Cache maintenance must never break startup.
    }
  }
}

/// `HttpFileService` with a request timeout and a hard response-size cap.
class BoundedHttpFileService extends fcm.FileService {
  BoundedHttpFileService({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
    this.maxBytes = SgiImageCache.maxImageBytes,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;
  final int maxBytes;

  @override
  Future<fcm.FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty) {
      throw ArgumentError.value(url, 'url', 'Image URLs must use HTTPS.');
    }
    final request = http.Request('GET', uri);
    if (headers != null) request.headers.addAll(headers);
    final response = await _client.send(request).timeout(timeout);
    final declared = response.contentLength;
    if (declared != null && declared > maxBytes) {
      final subscription = response.stream.listen(
        (_) {},
        onError: (Object _) {},
      );
      await subscription.cancel();
      throw fcm.HttpExceptionWithStatus(
        response.statusCode,
        'Image response exceeds the $maxBytes-byte limit.',
        uri: uri,
      );
    }
    return _BoundedResponse(fcm.HttpGetResponse(response), maxBytes, timeout);
  }
}

class _BoundedResponse implements fcm.FileServiceResponse {
  _BoundedResponse(this._inner, this._maxBytes, this._timeout);

  final fcm.FileServiceResponse _inner;
  final int _maxBytes;
  final Duration _timeout;

  @override
  int? get contentLength => _inner.contentLength;

  @override
  String get fileExtension => _inner.fileExtension;

  @override
  int get statusCode => _inner.statusCode;

  @override
  DateTime get validTill => _inner.validTill;

  @override
  String? get eTag => _inner.eTag;

  @override
  Stream<List<int>> get content async* {
    var total = 0;
    await for (final chunk in _inner.content.timeout(_timeout)) {
      total += chunk.length;
      if (total > _maxBytes) {
        throw fcm.HttpExceptionWithStatus(
          statusCode,
          'Image response exceeds the $_maxBytes-byte limit.',
        );
      }
      yield chunk;
    }
  }
}
