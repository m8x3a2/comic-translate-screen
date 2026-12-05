/// Downloads a font of the catalog (`render/font_catalog.dart`) into the
/// program's fonts folder: whole or not at all, checked by its size and
/// sha256 before it gets its name.
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../render/font_catalog.dart';

/// A download that failed: why, for the user.
class FontDownloadException implements Exception {
  const FontDownloadException(this.message);

  final String message;

  @override
  String toString() => message;
}

HttpClient _client() => HttpClient()
  ..findProxy = HttpClient.findProxyFromEnvironment
  ..connectionTimeout = const Duration(seconds: 30)
  ..userAgent = 'ComicTranslateScreen-Fonts';

/// Downloads [font] into [dir] as [CatalogFont.fileName]; the file.
/// [onBytes]: the bytes received so far. [from]: another address (tests).
/// [stop]: true gives the download up (nothing is left behind).
Future<File> downloadCatalogFont(
  CatalogFont font,
  Directory dir, {
  void Function(int received)? onBytes,
  bool Function()? stop,
  Uri? from,
  HttpClient Function()? client,
}) async {
  await dir.create(recursive: true);
  final target = File(p.join(dir.path, font.fileName));
  final part = File('${target.path}.part');
  final http = (client ?? _client)();
  try {
    final request = await http.getUrl(from ?? font.url);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw FontDownloadException('HTTP ${response.statusCode}');
    }
    final sink = part.openWrite();
    var received = 0;
    try {
      await for (final chunk in response) {
        if (stop?.call() ?? false) break;
        received += chunk.length;
        if (received > font.size) break;
        sink.add(chunk);
        onBytes?.call(received);
      }
    } finally {
      await sink.close();
    }
    if (stop?.call() ?? false) throw const FontDownloadException('cancelled');
    final size = await part.length();
    if (size != font.size) throw FontDownloadException('${font.size} bytes expected, $size came');
    final hash = (await sha256.bind(part.openRead()).first).toString();
    if (hash != font.sha256) throw const FontDownloadException('the file is not the expected one (sha256)');
    if (target.existsSync()) await target.delete();
    return await part.rename(target.path);
  } on SocketException catch (e) {
    throw FontDownloadException('no connection: ${e.message}');
  } on HttpException catch (e) {
    throw FontDownloadException('the connection broke: ${e.message}');
  } on TlsException catch (e) {
    throw FontDownloadException('the secure connection broke: ${e.message}');
  } finally {
    http.close(force: true);
    if (part.existsSync()) {
      try {
        part.deleteSync();
      } on FileSystemException {
        // Left for the next download, which writes it anew.
      }
    }
  }
}
