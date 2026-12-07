/// "Send to the chat" on the phone: the system's share sheet with files and
/// a message (a phone has no clipboard of files). Android only.
library;

import 'dart:io';

import 'package:flutter/services.dart';

const _app = MethodChannel('cts/app');

/// Opens the share sheet with [paths] attached and [text] as the message;
/// false where there is none (not Android) or it failed.
Future<bool> shareFiles(List<String> paths, {String? text, String? title}) async {
  if (!Platform.isAndroid) return false;
  try {
    return await _app.invokeMethod<bool>('share', {'paths': paths, 'text': text, 'title': title}) ?? false;
  } on PlatformException {
    return false;
  }
}
