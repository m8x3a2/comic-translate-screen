/// How much room is left on the disk of a folder (Settings → Storage: what
/// is free next to what the program keeps, and whether a move fits).
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

const _app = MethodChannel('cts/app');

typedef _FreeC = Int32 Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>);
typedef _FreeDart = int Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>);

/// The bytes free for this user on the disk of [path] (its nearest folder
/// that is there); null where it cannot be told.
Future<int?> freeBytes(String path) async {
  var dir = Directory(path);
  while (!dir.existsSync() && dir.parent.path != dir.path) {
    dir = dir.parent;
  }
  try {
    if (Platform.isAndroid) return await _app.invokeMethod<int>('freeSpace', {'path': dir.path});
    if (Platform.isWindows) return _windowsFree(dir.path);
  } on Object {
    // Not told: the page shows no figure.
  }
  return null;
}

int? _windowsFree(String path) {
  final free = DynamicLibrary.open('kernel32.dll').lookupFunction<_FreeC, _FreeDart>('GetDiskFreeSpaceExW');
  return using((arena) {
    final available = arena<Uint64>(), total = arena<Uint64>(), all = arena<Uint64>();
    final ok = free(path.toNativeUtf16(allocator: arena), available, total, all);
    return ok == 0 ? null : available.value;
  });
}
