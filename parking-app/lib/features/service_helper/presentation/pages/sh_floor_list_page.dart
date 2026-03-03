import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/token_storage.dart';

class ShFloorListPage extends StatefulWidget {
  const ShFloorListPage({super.key});

  @override
  State<ShFloorListPage> createState() => _ShFloorListPageState();
}

class _ShFloorListPageState extends State<ShFloorListPage> {
  final _dio = ApiClient.create();
  List<dynamic> _floors = [];
  bool _loading = true;
  String _name = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _name = await TokenStorage.getName() ?? '';
    try {
      final res = await _dio.get('/sh/floors');
      setState(() { _floors = res.data; _loading = false; });
    } on DioException catch (e) {
      // Token expired → redirect to OTP login
      if (e.response?.statusCode == 401 && mounted) {
        context.go('/otp-login');
      }
      setState(() { _loading = false; });
    }
  }

  Future<void> _logout() async {
    await TokenStorage.clearToken();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Helper: $_name'),
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _floors.isEmpty
          ? const Center(child: Text('No floors available'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _floors.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final floor = _floors[i];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.layers, color: Colors.orange),
                    title: Text('Floor ${floor['floor_number']}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
                    subtitle: const Text('Tap to flag unregistered vehicles'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(
                      '/sh/floors/${floor['id']}/slots?floor=${floor['floor_number']}',
                    ),
                  ),
                );
              },
            ),
    );
  }
}
