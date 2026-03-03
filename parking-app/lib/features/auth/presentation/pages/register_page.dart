import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _dio = ApiClient.create();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();

  List<dynamic> _locations = [];
  int? _selectedLocationId;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    try {
      final res = await _dio.get('/super-admin/locations');
      setState(() { _locations = res.data; });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load locations: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _register() async {
    if (_selectedLocationId == null) {
      setState(() { _error = 'Please select a location'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await _dio.post('/auth/register', data: {
        'employee_code': _codeCtrl.text.trim(),
        'name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'password': _passwordCtrl.text,
        'location_id': _selectedLocationId,
        if (_vehicleCtrl.text.isNotEmpty) 'vehicle_id': _vehicleCtrl.text.trim(),
      });
      if (mounted) context.go('/pending-approval');
    } on DioException catch (e) {
      setState(() { _error = e.response?.data['error'] ?? 'Registration failed'; });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Register'),
        leading: BackButton(onPressed: () => context.go('/login')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: _codeCtrl, decoration: const InputDecoration(labelText: 'Employee ID *')),
            const SizedBox(height: 16),
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *')),
            const SizedBox(height: 16),
            TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email *'),
              keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 16),
            TextField(controller: _passwordCtrl, decoration: const InputDecoration(labelText: 'Password *'),
              obscureText: true),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _selectedLocationId,
              decoration: const InputDecoration(labelText: 'Home Office / Location *'),
              items: _locations.map<DropdownMenuItem<int>>((loc) =>
                DropdownMenuItem(value: loc['id'], child: Text(loc['name']))).toList(),
              onChanged: (v) => setState(() { _selectedLocationId = v; }),
            ),
            const SizedBox(height: 16),
            TextField(controller: _vehicleCtrl, decoration: const InputDecoration(
              labelText: 'Vehicle ID (Optional)', hintText: 'e.g. KA01AB1234')),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loading ? null : _register,
              child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Register'),
            ),
          ],
        ),
      ),
    );
  }
}
