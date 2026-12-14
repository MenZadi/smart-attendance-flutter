import 'dart:convert';
import 'dart:typed_data';

import 'package:android_id/android_id.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'device_security.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
}

class ApiService {
  static const String baseUrl = 'http://10.0.2.2:8000/api';
  static const _storage = FlutterSecureStorage();

  static Future<String> _deviceId() async {
    final id = await const AndroidId().getId();
    return id ?? 'unknown';
  }

  static Future<String> deviceId() => _deviceId();

  static Future<Map<String, String>> _headers({bool auth = false}) async {
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (auth) {
      final token = await _storage.read(key: 'token');
      if (token == null) {
        throw ApiException('Sesi berakhir. Silakan masuk kembali.');
      }
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Map<String, dynamic> _parse(http.Response res) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Respons server tidak valid (${res.statusCode}).');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw ApiException(data['message']?.toString() ?? 'Terjadi kesalahan.');
  }

  static Future<Map<String, dynamic>> login(
      String email,
      String password,
      ) async {
    final deviceId = await _deviceId();

    final res = await http
        .post(
      Uri.parse('$baseUrl/login'),
      headers: await _headers(),
      body: jsonEncode({
        'email': email,
        'password': password,
        'device_id': deviceId,
      }),
    )
        .timeout(const Duration(seconds: 15));

    final data = _parse(res);
    await _storage.write(key: 'token', value: data['token'] as String);
    return data['user'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> today() async {
    final res = await http
        .get(
      Uri.parse('$baseUrl/attendance/today'),
      headers: await _headers(auth: true),
    )
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  static Future<Map<String, dynamic>> submitAttendance(
      String type,
      Position pos,
      DeviceFlags flags,
      String qrCode,
      ) async {
    final deviceId = await _deviceId();

    final res = await http
        .post(
      Uri.parse('$baseUrl/attendance'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'type': type,
        'latitude': pos.latitude,
        'longitude': pos.longitude,
        'accuracy': pos.accuracy,
        'is_mocked': pos.isMocked,
        'is_rooted': flags.rooted,
        'is_emulator': flags.emulator,
        'dev_mode': flags.devMode,
        'qr_code': qrCode,
        'device_id': deviceId,
      }),
    )
        .timeout(const Duration(seconds: 20));
    return _parse(res);
  }

  static Future<Map<String, dynamic>> history(String month) async {
    final res = await http
        .get(
      Uri.parse('$baseUrl/attendance/history?month=$month'),
      headers: await _headers(auth: true),
    )
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  static Future<String> changePassword(
      String current,
      String next,
      String confirm,
      ) async {
    final res = await http
        .post(
      Uri.parse('$baseUrl/password'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'current_password': current,
        'password': next,
        'password_confirmation': confirm,
      }),
    )
        .timeout(const Duration(seconds: 15));
    final data = _parse(res);
    return data['message']?.toString() ?? 'Kata sandi berhasil diubah.';
  }

  static Future<Map<String, String>> authHeaders() => _headers(auth: true);

  static String photoUrl(int id) => '$baseUrl/photos/$id';

  static Future<Duration> serverTimeOffset() async {
    final res = await http
        .get(Uri.parse('$baseUrl/time'), headers: await _headers(auth: true))
        .timeout(const Duration(seconds: 15));
    final data = _parse(res);
    final server = DateTime.parse(data['now'].toString()).toUtc();
    return server.difference(DateTime.now().toUtc());
  }

  static Future<List<Map<String, dynamic>>> assignments() async {
    final res = await http
        .get(
      Uri.parse('$baseUrl/assignments'),
      headers: await _headers(auth: true),
    )
        .timeout(const Duration(seconds: 15));
    final data = _parse(res);
    return (data['assignments'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  static Future<Map<String, dynamic>> assignment(int id) async {
    final res = await http
        .get(
      Uri.parse('$baseUrl/assignments/$id'),
      headers: await _headers(auth: true),
    )
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  static Future<String> createAssignment({
    required String title,
    String? description,
    String? locationName,
    required String date,
    required bool startNow,
  }) async {
    final res = await http
        .post(
      Uri.parse('$baseUrl/assignments'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'title': title,
        'description': description,
        'location_name': locationName,
        'scheduled_date': date,
        'start_now': startNow,
      }),
    )
        .timeout(const Duration(seconds: 15));
    return _parse(res)['message']?.toString() ?? 'Penugasan dibuat.';
  }

  static Future<String> setAssignmentStatus(int id, String status) async {
    final res = await http
        .post(
      Uri.parse('$baseUrl/assignments/$id/status'),
      headers: await _headers(auth: true),
      body: jsonEncode({'status': status}),
    )
        .timeout(const Duration(seconds: 15));
    return _parse(res)['message']?.toString() ?? 'Status diperbarui.';
  }

  static Future<String> uploadEvidence({
    required int assignmentId,
    required Uint8List bytes,
    required Position pos,
    required DeviceFlags flags,
    required String clientTime,
    String? placeName,
    String? caption,
  }) async {
    final deviceId = await _deviceId();

    final req = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/assignments/$assignmentId/photos'),
    );
    final headers = await _headers(auth: true);
    headers.remove('Content-Type'); // diatur otomatis untuk multipart
    req.headers.addAll(headers);

    String flag(bool v) => v ? '1' : '0';
    req.fields.addAll({
      'latitude': pos.latitude.toString(),
      'longitude': pos.longitude.toString(),
      'accuracy': pos.accuracy.toString(),
      'is_mocked': flag(pos.isMocked),
      'is_rooted': flag(flags.rooted),
      'is_emulator': flag(flags.emulator),
      'dev_mode': flag(flags.devMode),
      'device_id': deviceId,
      'client_time': clientTime,
      if (placeName != null && placeName.isNotEmpty) 'place_name': placeName,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
    });
    req.files.add(
      http.MultipartFile.fromBytes('photo', bytes, filename: 'bukti.jpg'),
    );

    final streamed = await req.send().timeout(const Duration(seconds: 60));
    final res = await http.Response.fromStream(streamed);
    return _parse(res)['message']?.toString() ?? 'Bukti foto tersimpan.';
  }

  static Future<void> logout() async {
    try {
      await http
          .post(
        Uri.parse('$baseUrl/logout'),
        headers: await _headers(auth: true),
      )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
    }
    await _storage.delete(key: 'token');
  }
}