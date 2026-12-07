/// A file the user picks to save to or to open, on every system: Android
/// through its own document picker (`MainActivity` → `DocumentFiles.kt`,
/// channel `comic_translate/files`), the others through file_selector.
/// New in this project (the Android port).
library;

import 'dart:convert';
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
  String mime = 'application/octet-stream',
}) async {
  if (Platform.isAndroid) {
    final saved = await _files.invokeMethod<bool>('save', {
      'name': name,
      'mime': mime,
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

/// Saves [text] (UTF-8) where the user chooses: [saveUserFile] for text.
Future<String?> saveUserText({
  required String name,
  required String extension,
  required String label,
  required String text,
  String mime = 'text/plain',
}) => saveUserFile(name: name, extension: extension, label: label, bytes: utf8.encode(text), mime: mime);

/// Saves several files (name → text) into a folder the user chooses
/// ([confirm]: the picker's button, where the system has one); where they
/// went (the folder's path, on Android its name), or null when not saved.
/// Android lets a program write into a chosen folder only through the
/// folder's address: the files are written into [staging] (a folder of
/// ours) first and copied there.
Future<String?> saveUserTexts(Map<String, String> files, {required Directory staging, String? confirm}) async {
  if (Platform.isAndroid) {
    final place = await pickUserFolder();
    if (place == null) return null;
    if (staging.existsSync()) staging.deleteSync(recursive: true);
    staging.createSync(recursive: true);
    try {
      for (final e in files.entries) {
        await File('${staging.path}/${e.key}').writeAsString(e.value, flush: true);
      }
      await copyIntoUserPlace(place, staging.path);
    } finally {
      staging.deleteSync(recursive: true);
    }
    return place.name;
  }
  final dir = await getDirectoryPath(confirmButtonText: confirm);
  if (dir == null) return null;
  for (final e in files.entries) {
    await File('$dir${Platform.pathSeparator}${e.key}').writeAsString(e.value, flush: true);
  }
  return dir;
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

/// A place on Android the user chose through the system's picker: a folder
/// ([folder] true) or a new file. The program writes its files into a
/// folder of its own first and then copies them there ([copyIntoUserPlace]):
/// Android lets an app write only through such an address.
class UserPlace {
  const UserPlace({required this.uri, required this.name, required this.folder});

  final String uri;

  /// What to tell the user (the folder's or the file's name).
  final String name;
  final bool folder;
}

UserPlace? _place(Object? answer, {required bool folder, String? name}) {
  if (answer is! Map) return null;
  final uri = answer['uri'];
  if (uri is! String || uri.isEmpty) return null;
  final shown = answer['name'];
  return UserPlace(
    uri: uri,
    name: name ?? (shown is String && shown.isNotEmpty ? shown : uri),
    folder: folder,
  );
}

/// Android: a folder the user chooses, or null.
Future<UserPlace?> pickUserFolder() async => _place(await _files.invokeMethod<Object?>('pickFolder'), folder: true);

/// Android: a new file [name] where the user chooses, or null.
Future<UserPlace?> pickUserFile(String name, {String mime = 'application/octet-stream'}) async =>
    _place(await _files.invokeMethod<Object?>('pickFile', {'name': name, 'mime': mime}), folder: false, name: name);

/// Copies [path] (a folder of ours for a folder place, a file for a file
/// place) into [place]; how many files were written.
Future<int> copyIntoUserPlace(UserPlace place, String path) async {
  if (place.folder) {
    return await _files.invokeMethod<int>('copyInto', {'folder': place.uri, 'dir': path}) ?? 0;
  }
  await _files.invokeMethod<bool>('copyTo', {'uri': place.uri, 'path': path});
  return 1;
}

/// Android: copies the folder [place] into [dir] of ours (sub-folders too):
/// the program reads files by path. How many files were copied.
Future<int> copyFromUserFolder(UserPlace place, String dir) async =>
    await _files.invokeMethod<int>('copyOut', {'folder': place.uri, 'dir': dir}) ?? 0;

/// Removes a file place made for nothing (the export failed); quietly.
Future<void> dropUserFile(UserPlace place) async {
  if (place.folder) return;
  try {
    await _files.invokeMethod<bool>('delete', {'uri': place.uri});
  } on PlatformException {
    // Left empty: the picker made it, the user may remove it.
  }
}
