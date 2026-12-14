import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

class _StampRequest {
  const _StampRequest(this.bytes, this.lines);

  final Uint8List bytes;
  final List<String> lines;
}

/// Berjalan di isolate terpisah agar layar tidak macet saat memproses foto.
Uint8List _stamp(_StampRequest req) {
  final decoded = img.decodeImage(req.bytes);
  if (decoded == null) {
    throw const FormatException('Foto tidak dapat dibaca.');
  }

  var image = img.bakeOrientation(decoded);
  if (image.width > 1280) {
    image = img.copyResize(image, width: 1280);
  }

  final font = img.arial24;
  const lineHeight = 30;
  final bandHeight = req.lines.length * lineHeight + 24;
  final top = image.height - bandHeight;

  img.fillRect(
    image,
    x1: 0,
    y1: top,
    x2: image.width,
    y2: image.height,
    color: img.ColorRgba8(0, 0, 0, 175),
  );

  for (var i = 0; i < req.lines.length; i++) {
    img.drawString(
      image,
      req.lines[i],
      font: font,
      x: 16,
      y: top + 12 + i * lineHeight,
      color: img.ColorRgb8(255, 255, 255),
    );
  }

  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}

class EvidenceStamp {
  /// Teks pada cap hanya memakai karakter ASCII (font bawaan tidak mendukung lainnya).
  static String clean(String text, {int max = 88}) {
    final ascii = text.replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return ascii.length <= max ? ascii : '${ascii.substring(0, max - 3)}...';
  }

  static Future<Uint8List> apply(Uint8List bytes, List<String> lines) {
    return compute(_stamp, _StampRequest(bytes, lines.map(clean).toList()));
  }
}