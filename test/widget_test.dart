import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:air_quality_checker/main.dart';
import 'package:air_quality_checker/air_service.dart';

void main() {
  testWidgets('copy ringkas dengan atribusi tanpa catatan teknis', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final client = MockClient((r) async => http.Response(
      r.url.host.startsWith('geocoding')
        ? '{"results":[{"name":"Medan","latitude":3.5,"longitude":98.6}]}'
        : '{"timezone":"Asia/Jakarta","current":{"time":"2026-12-02T10:00","us_aqi":51}}', 200));
    await tester.pumpWidget(AirApp(service: AirService(client)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Medan');
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pumpAndSettle();
    expect(find.text('Cari kota untuk melihat kualitas udaranya.'), findsOneWidget);
    expect(find.textContaining('Waktu data:'), findsOneWidget);
    expect(find.text('51 US AQI'), findsOneWidget);
    expect(find.text('Sumber: CAMS ENSEMBLE / Open-Meteo · GeoNames · CC BY 4.0'), findsOneWidget);
    for (final copy in ['Data pemodelan', 'Geocoding:', 'geocoding dipakai',
      'https://open-meteo.com/en/docs', 'Waktu model:', 'dari model', 'bukan pengukuran']) {
      expect(find.textContaining(copy), findsNothing, reason: copy);
    }
  });
  testWidgets('input kosong divalidasi tanpa request', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    final client = MockClient((_) async { calls++; return http.Response('{}', 200); });
    await tester.pumpWidget(AirApp(service: AirService(client)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan nama kota terlebih dahulu.'), findsOneWidget);
    expect(calls, 0);
  });
  testWidgets('loading sukses simpan restore dan error bisa retry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final pending = Completer<http.Response>();
    var geocalls = 0;
    final client = MockClient((r) async {
      if (r.url.host.startsWith('geocoding')) {
        geocalls++;
        if (r.url.queryParameters['name'] == 'invalid') return http.Response('{}', 200);
        if (geocalls == 1) return pending.future;
        return http.Response('{"results":[{"name":"Medan","latitude":3.5,"longitude":98.6}]}',200);
      }
      return http.Response('{"timezone":"Asia/Jakarta","current":{"time":"2026-12-02T10:00","us_aqi":51}}',200);
    });
    await tester.pumpWidget(AirApp(service: AirService(client)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Medan');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(http.Response('{"results":[{"name":"Medan","latitude":3.5,"longitude":98.6}]}',200));
    await tester.pumpAndSettle();
    expect(find.text('51 US AQI'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('last_city'), 'Medan');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(AirApp(service: AirService(client)));
    await tester.pumpAndSettle();
    expect(find.text('51 US AQI'), findsOneWidget);
    expect(geocalls, 2);
    await tester.enterText(find.byType(TextFormField), 'invalid');
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pumpAndSettle();
    expect(find.text('51 US AQI'), findsNothing);
    expect(find.textContaining('Kota tidak ditemukan'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('last_city'), 'Medan');
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(geocalls, 4);
    await tester.enterText(find.byType(TextFormField), 'Medan');
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pumpAndSettle();
    expect(find.text('51 US AQI'), findsOneWidget);
    await tester.tap(find.text('Muat ulang'));
    await tester.pumpAndSettle();
    expect(geocalls, 6);
    expect(tester.takeException(), isNull);
  });
  testWidgets('permintaan terbaru menang dan build tidak mengulang fetch', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final old = Completer<http.Response>();
    var calls = 0;
    final client = MockClient((r) async {
      calls++;
      if (r.url.host.startsWith('geocoding')) {
        if (r.url.queryParameters['name'] == 'lama') return old.future;
        return http.Response('{"results":[{"name":"Baru","latitude":1,"longitude":2}]}',200);
      }
      return http.Response('{"timezone":"UTC","current":{"time":"2026-12-02T10:00","us_aqi":20}}',200);
    });
    await tester.pumpWidget(AirApp(service: AirService(client)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'lama');
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'baru');
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pumpAndSettle();
    expect(find.text('Baru'), findsOneWidget);
    final before = calls;
    await tester.pump();
    await tester.pump();
    expect(calls, before);
    old.complete(http.Response('{"results":[{"name":"Lama","latitude":1,"longitude":2}]}',200));
    await tester.pumpAndSettle();
    expect(find.text('Baru'), findsOneWidget);
    expect(find.text('Lama'), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('last_city'), 'baru');
  });
  testWidgets('layar sempit tidak overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final client = MockClient((r) async => http.Response(
      r.url.host.startsWith('geocoding')
        ? '{"results":[{"name":"Kota dengan nama panjang sekali untuk tes layout","country":"Indonesia","latitude":1,"longitude":2}]}'
        : '{"timezone":"Asia/Jakarta","current":{"time":"2026-12-02T10:00","us_aqi":125}}',200));
    await tester.pumpWidget(AirApp(service: AirService(client)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField),'Medan');
    await tester.tap(find.text('Cek kualitas udara'));
    await tester.pumpAndSettle();
    expect(find.text('125 US AQI'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
