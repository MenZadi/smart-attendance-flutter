import 'package:safe_device/safe_device.dart';

class DeviceFlags {
  const DeviceFlags({
    required this.rooted,
    required this.emulator,
    required this.devMode,
  });

  final bool rooted;
  final bool emulator;
  final bool devMode;

  static Future<DeviceFlags> collect() async {
    Future<bool> safe(Future<bool> Function() check) async {
      try {
        return await check();
      } catch (_) {
        return false;
      }
    }

    final rooted = await safe(() => SafeDevice.isJailBroken);
    final realDevice = await safe(() => SafeDevice.isRealDevice);
    final devMode = await safe(() => SafeDevice.isDevelopmentModeEnable);

    return DeviceFlags(
      rooted: rooted,
      emulator: !realDevice,
      devMode: devMode,
    );
  }
}