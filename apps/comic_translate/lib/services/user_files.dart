/// A file the user picks to save to or to open, on every system: Android
/// through its own document picker (`MainActivity` → `DocumentFiles.kt`,
/// channel `comic_translate/files`), the others through file_selector.
/// New in this project (the Android port).
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

const _files = MethodChannel('comic_translate/files');

/// Saves [bytes] where the user chooses ([name] suggested); where it went
/// (a path; on Android the name), or null when not saved.
Future<String?> saveUserFile({
  required String name,
  required String extension,
  required String label,
  required List<int> bytes,
}) async {
  if (Platform.isAndroid) {
    final saved = await _files.invokeMethod<bool>('save', {
      'name': name,
      'mime': 'application/octet-stream',
      'bytes': Uint8List.fromList(bytes),
    });
    return saved == true ? name : null;
  }
  final place = await getSaveLocation(
    suggestedName: name,
    acceptedTypeGroups: [
      XTypeGroup(label: label, extensions: [extension]),
    ],
  );
  if (place == null) return null;
  await File(place.path).writeAsBytes(bytes, flush: true);
  return place.path;
}

/// The bytes of a file the user chooses ([extension], or one of [more]),
/// or null when none was.
Future<Uint8List?> openUserFile({
  required String extension,
  List<String> more = const [],
  required String label,
}) async {
  if (Platform.isAndroid) return _files.invokeMethod<Uint8List>('open');
  final file = await openFile(
    acceptedTypeGroups: [
      XTypeGroup(label: label, extensions: [extension, ...more]),
    ],
  );
  return file?.readAsBytes();
}
