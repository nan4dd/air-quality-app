import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:air_quality_checker/air_service.dart';

String geo = jsonEncode({'results': [{'name': 'Medan', 'country': 'Indonesia', 'latitude': 3.5, 'longitude': 98.6}]});
String air = jsonEncode({'timezone': 'Asia/Jakarta', 'current': {'time': '2026-12-02T10:00', 'us_aqi': 51}});
void main() {
  test('kota kosong ditolak sebelum jaringan', () async {
    final service = AirService(MockClient((_) async => throw StateError('network')));
    await expectLater(service.search('  '), throwsA(isA<AirException>()));
  });
  test('geocoding diikuti AQI dan query aman', () async {
    final requests = <Uri>[];
    final service = AirService(MockClient((request) async {
      requests.add(request.url);
      return http.Response(requests.length == 1 ? geo : air, 200);
    }));
    final result = await service.search(' Medan & kota ');
    expect(requests.length, 2);
    expect(requests.first.queryParameters['name'], 'Medan & kota');
    expect(requests.last.queryParameters['current'], 'us_aqi');
    expect(result.city, 'Medan, Indonesia');
    expect(result.aqi, 51);
    expect(result.category, 'Sedang');
    expect(result.timezone, 'Asia/Jakarta');
  });
  test('batas kategori US AQI', () {
    final cases = <double, String>{0:'Baik',50:'Baik',51:'Sedang',100:'Sedang',
      101:'Tidak sehat bagi kelompok sensitif',150:'Tidak sehat bagi kelompok sensitif',
      151:'Tidak sehat',200:'Tidak sehat',201:'Sangat tidak sehat',300:'Sangat tidak sehat',301:'Berbahaya'};
    for (final entry in cases.entries) {
      expect(AirReading(city:'x', aqi:entry.key,time:'x',timezone:'x').category,entry.value);
    }
  });
  test('tidak ditemukan', () async {
    final service = AirService(MockClient((_) async => http.Response('{}',200)));
    await expectLater(service.search('invalid'),throwsA(predicate((e)=>e.toString().contains('Kota tidak ditemukan'))));
  });
  for (final body in ['not json','[]','{"results":"bad"}', '{"results":[{"name":"x"}]}']) {
    test('format geocoding salah $body', () async {
      final service=AirService(MockClient((_) async=>http.Response(body,200)));
      await expectLater(service.search('x'),throwsA(predicate((e)=>e.toString().contains('Format data'))));
    });
  }
  for (final body in ['{}','{"current":{"us_aqi":null}}','{"timezone":"UTC","current":{"time":"bad","us_aqi":-1}}']) {
    test('format AQI salah $body', () async {
      final service=AirService(MockClient((r) async=>http.Response(r.url.host.startsWith('geocoding')?geo:body,200)));
      await expectLater(service.search('x'),throwsA(predicate((e)=>e.toString().contains('Format data'))));
    });
  }
  test('HTTP error', () async {
    final service=AirService(MockClient((_) async=>http.Response('unavailable',503)));
    await expectLater(service.search('x'),throwsA(predicate((e)=>e.toString().contains('HTTP 503'))));
  });
  test('network error', () async {
    final service=AirService(MockClient((_) async=>throw http.ClientException('offline')));
    await expectLater(service.search('x'),throwsA(predicate((e)=>e.toString().contains('koneksi internet'))));
  });
  test('timeout', () async {
    final service=AirService(MockClient((_)=>Completer<http.Response>().future),timeout: const Duration(milliseconds:1));
    await expectLater(service.search('x'),throwsA(predicate((e)=>e.toString().contains('Waktu tunggu habis'))));
  });
}
