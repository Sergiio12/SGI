// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/interfaces/storage_service_interface.dart';

/// Displays an attachment by decrypting it into memory; ciphertext is never
/// exposed to Image.file or written to a temporary plaintext file.
class SecureAttachmentImage extends StatefulWidget {
  const SecureAttachmentImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
  });

  final String path;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;

  @override
  State<SecureAttachmentImage> createState() => _SecureAttachmentImageState();
}

class _SecureAttachmentImageState extends State<SecureAttachmentImage> {
  late Future<List<int>?> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = context.read<IStorageService>().loadAttachmentPreview(
      widget.path,
    );
  }

  @override
  void didUpdateWidget(covariant SecureAttachmentImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _loadFuture = context.read<IStorageService>().loadAttachmentPreview(
        widget.path,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<int>?>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) return widget.errorWidget ?? _placeholder();
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) return _placeholder();
        final media = MediaQuery.of(context);
        final decodeWidth = (media.size.width * media.devicePixelRatio)
            .round()
            .clamp(320, 2048);
        // loadAttachmentPreview returns the decrypted Uint8List directly. Only
        // copy when a test double returns a plain List.
        final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
        return Image.memory(
          data,
          fit: widget.fit,
          cacheWidth: decodeWidth,
          errorBuilder: (context, error, stack) =>
              widget.errorWidget ?? _placeholder(),
        );
      },
    );
  }

  Widget _placeholder() =>
      widget.placeholder ?? const ColoredBox(color: Colors.black12);
}
