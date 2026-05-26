import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FocusModeService {
  static const MethodChannel _channel = MethodChannel(
    'achieve_sphere/focus_mode',
  );

  static bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasNotificationPolicyAccess() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPolicyAccess') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> requestNotificationPolicyAccess() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPolicyAccess') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> enableDoNotDisturb() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('enableDoNotDisturb') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> restoreNotifications() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('restoreNotifications') ?? false;
    } on PlatformException {
      return false;
    }
  }
}
