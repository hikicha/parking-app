import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/token_storage.dart';

class SuperAdminHomePage extends StatefulWidget {
  const SuperAdminHomePage({super.key});

  @override
  State<SuperAdminHomePage> createState() => _SuperAdminHomePageState();
}

class _SuperAdminHomePageState extends State<SuperAdminHomePage> {
  final _dio = ApiClient.create();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loggedIn = false;
  bool _loading = false;
  String? _error;
  List<dynamic> _locations = [];
  List<dynamic> _employees = [];

  Future<void> _login() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await _dio.post('/super-admin/login', data: {
        'username': _userCtrl.text.trim(),
        'password': _passCtrl.text,
      });
      await TokenStorage.saveSession(
        token: res.data['token'],
        role: res.data['role'],
        name: res.data['username'],
      );
      setState(() { _loggedIn = true; });
      _loadData();
    } on DioException catch (e) {
      setState(() { _error = e.response?.data['error'] ?? 'Login failed'; });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _loadData() async {
    final results = await Future.wait([
      _dio.get('/super-admin/locations'),
      _dio.get('/super-admin/employees'),
    ]);
    setState(() {
      _locations = results[0].data;
      _employees = results[1].data;
    });
  }

  Future<void> _addLocation() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Location'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Location Name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      await _dio.post('/super-admin/locations', data: {'name': result});
      _loadData();
    }
  }

  Future<void> _makeAdmin(int empId, String empName) async {
    if (_locations.isEmpty) return;
    int? selectedLoc = _locations[0]['id'];
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Make $empName Admin'),
        content: DropdownButtonFormField<int>(
          value: selectedLoc,
          items: _locations.map<DropdownMenuItem<int>>((l) =>
            DropdownMenuItem(value: l['id'], child: Text(l['name']))).toList(),
          onChanged: (v) => selectedLoc = v,
          decoration: const InputDecoration(labelText: 'Select Location'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: () async {
            await _dio.post('/super-admin/employees/$empId/make-admin', data: {'location_id': selectedLoc});
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$empName is now admin')));
            _loadData();
          }, child: const Text('Assign')),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    await TokenStorage.clearToken();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    if (!_loggedIn) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Super Admin Login'),
          leading: BackButton(onPressed: () => context.go('/login')),
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: _userCtrl, decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 16),
              TextField(controller: _passCtrl, decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _login,
                child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Login'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Super Admin'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Locations
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Locations', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              TextButton.icon(onPressed: _addLocation, icon: const Icon(Icons.add), label: const Text('Add')),
            ],
          ),
          ..._locations.map((l) => Card(
            child: ListTile(
              leading: const Icon(Icons.location_on, color: Color(0xFF1565C0)),
              title: Text(l['name']),
            ),
          )),

          const SizedBox(height: 24),

          // Employees
          const Text('Employees & Admins', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._employees.map((e) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: e['is_admin'] == 1 ? const Color(0xFF1565C0) : Colors.grey,
                child: Text(e['name'][0], style: const TextStyle(color: Colors.white)),
              ),
              title: Text(e['name']),
              subtitle: Text('${e['employee_code']} · ${e['location_name']}'
                '${e['is_admin'] == 1 ? ' · ADMIN' : ''}'),
              trailing: e['is_admin'] == 0
                ? TextButton(
                    onPressed: () => _makeAdmin(e['id'], e['name']),
                    child: const Text('Make Admin'),
                  )
                : null,
            ),
          )),
        ],
      ),
    );
  }
}
