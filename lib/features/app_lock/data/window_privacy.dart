import 'package:flutter/services.dart';

/// Hides the app's content from the recent-apps screen and screenshots
/// (Android `FLAG_SECURE`, set by MainActivity).
abstract interface class WindowPrivacy {
  /// Whether this platform can hide the window.
  bool get supported;

  /// Never throws: a failure leaves the window as it was.
  Future<void> setHidden(bool hidden);
}

/// [WindowPrivacy] through the `com.frnz.centsy/privacy` channel (Android).
final class ChannelWindowPrivacy implements WindowPrivacy {
  const ChannelWindowPrivacy();

  static const _channel = MethodChannel('com.frnz.centsy/privacy');

  @override
  bool get supported => true;

  @override
  Future<void> setHidden(bool hidden) async {
    try {
      await _channel.invokeMethod<void>('setSecure', hidden);
    } on Object {
      // Not fatal: the setting is shown as saved and applies next start.
    }
  }
}

/// Windows and other platforms: the system has no such switch.
final class NoWindowPrivacy implements WindowPrivacy {
  const NoWindowPrivacy();

  @override
  bool get supported => false;

  @override
  Future<void> setHidden(bool hidden) async {}
}
