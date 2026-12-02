import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class AirException implements Exception {
  final String message;
  const AirException(this.message);
  @override
  String toString() => message;
}

class AirReading {
  const AirReading({required this.city, required this.aqi, required this.time,
    required this.timezone});
  final String city;
  final double aqi;
  final String time;
  final String timezone;
  String get category => aqi <= 50 ? 'Baik' : aqi <= 100 ? 'Sedang'
      : aqi <= 150 ? 'Tidak sehat bagi kelompok sensitif'
      : aqi <= 200 ? 'Tidak sehat' : aqi <= 300 ? 'Sangat tidak sehat' : 'Berbahaya';
}

class AirService {
  AirService(this.client, {this.timeout = const Duration(seconds: 15)});
  final http.Client client;
  final Duration timeout;

  Future<Map<String, dynamic>> _get(Uri uri) async {
    final response = await client.get(uri).timeout(timeout);
    if (response.statusCode != 200) {
      throw AirException('Layanan mengembalikan HTTP ${response.statusCode}. Coba lagi.');
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic> || data['error'] == true) {
      throw const FormatException();
    }
    return data;
  }

  Future<AirReading> search(String query) async {
    if (query.trim().isEmpty) {
      throw const AirException('Masukkan nama kota terlebih dahulu.');
    }
    try {
      final geo = await _get(Uri.https('geocoding-api.open-meteo.com', '/v1/search',
          {'name': query.trim(), 'count': '1', 'language': 'id', 'format': 'json'}));
      final results = geo['results'];
      if (results == null || (results is List && results.isEmpty)) {
        throw const AirException('Kota tidak ditemukan. Periksa ejaan nama kota.');
      }
      if (results is! List || results.first is! Map) throw const FormatException();
      final place = results.first as Map;
      final lat = place['latitude'];
      final lon = place['longitude'];
      if (lat is! num || lon is! num || place['name'] is! String) {
        throw const FormatException();
      }
      final air = await _get(Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality',
          {'latitude': '$lat', 'longitude': '$lon', 'current': 'us_aqi', 'timezone': 'auto'}));
      final current = air['current'];
      if (current is! Map || current['us_aqi'] is! num ||
          current['time'] is! String || air['timezone'] is! String) {
        throw const FormatException();
      }
      final value = (current['us_aqi'] as num).toDouble();
      if (!value.isFinite || value < 0 || DateTime.tryParse(current['time'] as String) == null) {
        throw const FormatException();
      }
      return AirReading(city: [place['name'], place['admin1'], place['country']]
          .whereType<String>().where((s) => s.isNotEmpty).toSet().join(', '),
          aqi: value, time: current['time'] as String, timezone: air['timezone'] as String);
    } on AirException { rethrow;
    } on TimeoutException {
      throw const AirException('Waktu tunggu habis. Periksa koneksi lalu coba lagi.');
    } on FormatException {
      throw const AirException('Format data layanan tidak valid. Coba lagi nanti.');
    } on TypeError {
      throw const AirException('Format data layanan tidak valid. Coba lagi nanti.');
    } catch (_) {
      throw const AirException('Tidak dapat terhubung ke layanan. Periksa koneksi internet.');
    }
  }
}
