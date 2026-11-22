import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// What the device can confirm the user with.
final class DeviceAuthSupport {
  const DeviceAuthSupport({required this.biometrics, required this.device});

  /// Fingerprint or face is set up (Windows: Windows Hello is).
  final bool biometrics;

  /// The device's own screen lock (PIN, pattern, password, Windows Hello)
  /// can confirm the user: the way back in after a forgotten PIN.
  final bool device;

  static const none = DeviceAuthSupport(biometrics: false, device: false);
}

enum DeviceAuthResult {
  success,

  /// Dismissed, or not recognised before the user gave up.
  cancelled,

  /// Too many attempts: the system blocks biometrics for a while.
  lockedOut,

  /// Not set up on this device, or the prompt could not be shown.
  unavailable,
}

/// The operating system's own user check (local_auth). Screens use this
/// interface so tests stand in for the platform.
abstract interface class DeviceAuthenticator {
  Future<DeviceAuthSupport> support();

  /// Shows the system prompt with [reason]. With [biometricOnly], only
  /// fingerprint or face (where the platform can tell; Windows Hello
  /// chooses its own way); otherwise the device's screen lock also works.
  Future<DeviceAuthResult> authenticate({
    required String reason,
    required bool biometricOnly,
  });
}

/// [DeviceAuthenticator] through `local_auth` (BiometricPrompt on Android,
/// Windows Hello on Windows). Never throws.
final class LocalDeviceAuthenticator implements DeviceAuthenticator {
  LocalDeviceAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<DeviceAuthSupport> support() async {
    try {
      final device = await _auth.isDeviceSupported();
      final enrolled =
          device && (await _auth.getAvailableBiometrics()).isNotEmpty;
      return DeviceAuthSupport(biometrics: enrolled, device: device);
    } on Object {
      return DeviceAuthSupport.none;
    }
  }

  @override
  Future<DeviceAuthResult> authenticate({
    required String reason,
    required bool biometricOnly,
  }) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: true,
      );
      return ok ? DeviceAuthResult.success : DeviceAuthResult.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.userRequestedFallback ||
        LocalAuthExceptionCode.authInProgress => DeviceAuthResult.cancelled,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => DeviceAuthResult.lockedOut,
        _ => DeviceAuthResult.unavailable,
      };
    } on PlatformException {
      return DeviceAuthResult.unavailable;
    } on Object {
      return DeviceAuthResult.unavailable;
    }
  }
}

/// For platforms without a system user check.
final class NoDeviceAuthenticator implements DeviceAuthenticator {
  const NoDeviceAuthenticator();

  @override
  Future<DeviceAuthSupport> support() async => DeviceAuthSupport.none;

  @override
  Future<DeviceAuthResult> authenticate({
    required String reason,
    required bool biometricOnly,
  }) async => DeviceAuthResult.unavailable;
}
