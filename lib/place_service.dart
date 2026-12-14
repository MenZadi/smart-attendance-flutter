import 'dart:convert';

import 'package:http/http.dart' as http;

/// Mencari nama tempat dari koordinat lewat OpenStreetMap (Nominatim).
/// Gratis dan tanpa kunci API, tetapi butuh internet. Bila gagal, hasilnya null
/// dan cap foto tetap memuat koordinat GPS.
class PlaceService {
  static Future<String?> lookup(double lat, double lng) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': lat.toString(),
        'lon': lng.toString(),
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'id',
      });

      final res = await http.get(uri, headers: {
        // Kebijakan Nominatim: wajib menyertakan identitas aplikasi.
        'User-Agent': 'AbsensiKejariDepok/1.0 (aplikasi absensi, penelitian)',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 6));

      if (res.statusCode != 200) return null;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final address = data['address'];

      if (address is Map) {
        String? pick(List<String> keys) {
          for (final k in keys) {
            final v = address[k]?.toString().trim() ?? '';
            if (v.isNotEmpty) return v;
          }
          return null;
        }

        final parts = <String>[];
        for (final v in [
          pick(['road', 'pedestrian', 'footway']),
          pick(['suburb', 'village', 'neighbourhood', 'quarter']),
          pick(['city_district', 'municipality']),
          pick(['city', 'town', 'county']),
        ]) {
          if (v != null && !parts.contains(v)) parts.add(v);
        }
        if (parts.isNotEmpty) return parts.join(', ');
      }

      final name = data['display_name']?.toString().trim() ?? '';
      return name.isEmpty ? null : name;
    } catch (_) {
      return null; // tanpa internet atau layanan sedang sibuk
    }
  }
}