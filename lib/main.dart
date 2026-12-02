import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'air_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(const AirApp());
}

class AirApp extends StatelessWidget {
  const AirApp({super.key, this.service});
  final AirService? service;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kualitas Udara', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
    home: AirPage(service: service),
  );
}

class AirPage extends StatefulWidget {
  const AirPage({super.key, this.service});
  final AirService? service;
  @override
  State<AirPage> createState() => _AirPageState();
}

class _AirPageState extends State<AirPage> {
  final _city = TextEditingController();
  final _form = GlobalKey<FormState>();
  late final http.Client? _ownedClient;
  late final AirService _service;
  Future<AirReading>? _future;
  String _latest = '';
  String? _storageWarning;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _ownedClient = widget.service == null ? http.Client() : null;
    _service = widget.service ?? AirService(_ownedClient!);
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _request != 0 || _city.text.isNotEmpty) return;
      final saved = prefs.getString('last_city');
      if (saved != null && saved.trim().isNotEmpty) {
        _city.text = saved;
        _search(saved);
      }
    } catch (_) {
      if (mounted) setState(() => _storageWarning = 'Penyimpanan lokal tidak tersedia.');
    }
  }

  Future<AirReading> _fetch(String query, int request) async {
    final result = await _service.search(query);
    if (mounted && request == _request) {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (request == _request) {
          final saved = await prefs.setString('last_city', query);
          if (!saved) throw StateError('save failed');
        }
      } catch (_) {
        if (mounted && request == _request) {
          setState(() => _storageWarning = 'Data tampil, tetapi kota gagal disimpan.');
        }
      }
    }
    return result;
  }

  void _search(String query) {
    final request = ++_request;
    setState(() {
      _latest = query.trim();
      _storageWarning = null;
      _future = _fetch(_latest, request);
      // Attach immediately: the FutureBuilder subscribes on the next frame.
      _future!.ignore();
    });
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      _search(_city.text);
    }
  }

  @override
  void dispose() {
    _city.dispose();
    _ownedClient?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kualitas Udara')),
    body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Udara di kotamu', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('Cari kota untuk melihat kualitas udaranya.'),
          const SizedBox(height: 24),
          Form(key: _form, child: TextFormField(controller: _city,
            decoration: const InputDecoration(labelText: 'Nama kota', hintText: 'Contoh: Medan',
              border: OutlineInputBorder(), prefixIcon: Icon(Icons.location_city)),
            textInputAction: TextInputAction.search,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Masukkan nama kota terlebih dahulu.' : null,
            onFieldSubmitted: (_) => _submit(),
          )),
          const SizedBox(height: 12),
          FilledButton(onPressed: _submit, child: const Text('Cek kualitas udara')),
          const SizedBox(height: 24),
          FutureBuilder<AirReading>(future: _future, builder: (context, snapshot) {
            if (_future == null) return const Text('Belum ada pencarian. Masukkan nama kota di atas.');
            if (snapshot.connectionState != ConnectionState.done) {
              return Column(children: [const CircularProgressIndicator(),
                const SizedBox(height: 12), Text('Memuat kualitas udara untuk $_latest…')]);
            }
            if (snapshot.hasError) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(snapshot.error.toString(), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                TextButton(onPressed: () => _search(_latest), child: const Text('Coba lagi')),
              ]);
            }
            final data = snapshot.requireData;
            return Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(data.city, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                Text('${data.aqi.toStringAsFixed(0)} US AQI', style: Theme.of(context).textTheme.headlineLarge),
                Text(data.category, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                Text('Waktu data: ${data.time.replaceFirst('T', ' ')}\nZona: ${data.timezone}'),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: () => _search(_latest),
                  icon: const Icon(Icons.refresh), label: const Text('Muat ulang')),
              ],
            )));
          }),
          if (_storageWarning != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_storageWarning!)),
          const SizedBox(height: 28),
          const Divider(),
          const Text('Sumber: CAMS ENSEMBLE / Open-Meteo · GeoNames · CC BY 4.0', style: TextStyle(fontSize: 12)),
        ]),
      )),
    )),
  );
}
