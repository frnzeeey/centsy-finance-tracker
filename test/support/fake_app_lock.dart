import 'package:centsy_finance_tracker/features/app_lock/data/app_lock_store.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/device_auth.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/window_privacy.dart';

/// The app lock's secure storage, in memory.
final class MemoryAppLockStore implements AppLockStore {
  MemoryAppLockStore([Map<String, String>? values]) : values = values ?? {};

  final Map<String, String> values;

  /// Set to make every read fail (secure storage unavailable).
  Object? failWith;

  @override
  Future<String?> read(String key) async {
    if (failWith case final e?) throw e;
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Answers the system's user check with [result] (and counts prompts).
final class FakeDeviceAuthenticator implements DeviceAuthenticator {
  FakeDeviceAuthenticator({
    this.biometrics = true,
    this.device = true,
    this.result = DeviceAuthResult.success,
  });

  bool biometrics;
  bool device;
  DeviceAuthResult result;

  /// biometricOnly of each prompt shown, in order.
  final prompts = <bool>[];

  @override
  Future<DeviceAuthSupport> support() async =>
      DeviceAuthSupport(biometrics: biometrics, device: device);

  @override
  Future<DeviceAuthResult> authenticate({
    required String reason,
    required bool biometricOnly,
  }) async {
    prompts.add(biometricOnly);
    return result;
  }
}

/// Records what "Hide in recent apps" asks of the window.
final class FakeWindowPrivacy implements WindowPrivacy {
  FakeWindowPrivacy({this.supported = true});

  @override
  final bool supported;

  final calls = <bool>[];

  bool get hidden => calls.isNotEmpty && calls.last;

  @override
  Future<void> setHidden(bool hidden) async => calls.add(hidden);
}

/// A monotonic clock moved by hand.
final class FakeUptime {
  var elapsed = Duration.zero;

  Duration call() => elapsed;

  void advance(Duration d) => elapsed += d;
}
