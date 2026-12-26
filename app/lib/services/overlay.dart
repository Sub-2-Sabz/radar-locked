import 'dart:io';

import 'package:flutter/services.dart';

/// Floating countdown over other apps. Android only; see `tools/android/`.
class FloatingCountdown {
  static const _channel = MethodChannel('radarlocked/overlay');

  static bool get supported => Platform.isAndroid;

  static Future<bool> canDraw() async => await _channel.invokeMethod<bool>('canDraw') ?? false;

  /// Opens the system screen where the user grants "Display over other apps".
  static Future<void> requestPermission() => _channel.invokeMethod<void>('request');

  /// [atMs] is on the device clock. False if the permission is missing.
  static Future<bool> show({required String name, required Uri url, required int atMs, required int color}) async =>
      await _channel.invokeMethod<bool>('show', {'name': name, 'url': '$url', 'atMs': atMs, 'color': color}) ?? false;

  static Future<void> update(int atMs) => _channel.invokeMethod<void>('update', {'atMs': atMs});

  static Future<void> hide() => _channel.invokeMethod<void>('hide');
}
