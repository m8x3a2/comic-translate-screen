/// "Send to the chat" on the phone: the system's share sheet with files and
/// a message, and image attachments for the Android clipboard.
library;

import 'dart:io';

import 'package:flutter/services.dart';

const _app = MethodChannel('cts/app');

Future<bool> copyAndroidPictures(List<String> paths) async {
  const clipboard = MethodChannel('cts/picture_clipboard');
  try {
    return await clipboard.invokeMethod<bool>('copyPictures', paths) ?? false;
  } on PlatformException {
    return false;
  }
}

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
