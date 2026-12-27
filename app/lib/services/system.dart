import 'dart:io';

import 'package:flutter/services.dart';

/// Android helpers for updating; see `tools/android/MainActivity.kt`.
class AndroidSystem {
  static const _channel = MethodChannel('radarlocked/system');

  static Future<List<String>> abis() async => await _channel.invokeListMethod<String>('abis') ?? const [];

  static Future<Directory> cacheDir() async => Directory((await _channel.invokeMethod<String>('cacheDir'))!);

  /// Opens the system installer. False if the user must first allow this app to install.
  static Future<bool> install(String path) async =>
      await _channel.invokeMethod<bool>('install', {'path': path}) ?? false;
}
