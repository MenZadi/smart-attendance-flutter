import 'package:geolocator/geolocator.dart';

import 'api_service.dart';

class LocationService {
  /// Memastikan GPS aktif dan izin lokasi diberikan. Melempar ApiException bila tidak.
  static Future<void> ensureReady() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw ApiException('GPS tidak aktif. Aktifkan lokasi di pengaturan HP.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw ApiException('Izin lokasi ditolak.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw ApiException(
        'Izin lokasi diblokir. Aktifkan lewat Pengaturan aplikasi.',
      );
    }
  }

  static Future<Position> current() async {
    await ensureReady();
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }
}