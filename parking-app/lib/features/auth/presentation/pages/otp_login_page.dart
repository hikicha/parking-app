import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/token_storage.dart';

class OtpLoginPage extends StatefulWidget {
  const OtpLoginPage({super.key});

  @override
  State<OtpLoginPage> createState() => _OtpLoginPageState();
}

class _OtpLoginPageState extends State<OtpLoginPage> {
  final _dio = ApiClient.create();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _otpSent = false;
  bool _loading = false;
  String? _error;

  Future<void> _requestOtp() async {
    setState(() { _loading = true; _error = null; });
    try {
      await _dio.post('/auth/otp/request', data: {'phone_number': _phoneCtrl.text.trim()});
      setState(() { _otpSent = true; });
    } on DioException catch (e) {
      setState(() { _error = e.response?.data['error'] ?? 'Failed to send OTP'; });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _verifyOtp() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await _dio.post('/auth/otp/verify', data: {
        'phone_number': _phoneCtrl.text.trim(),
        'otp': _otpCtrl.text.trim(),
      });
      final data = res.data;
      await TokenStorage.saveSession(
        token: data['token'],
        role: data['role'],
        name: data['name'],
      );
      if (mounted) context.go('/sh/floors');
    } on DioException catch (e) {
      setState(() { _error = e.response?.data['error'] ?? 'OTP verification failed'; });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Service Helper Login')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Enter your registered phone number to receive an OTP.',
              style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            TextField(
              controller: _phoneCtrl,
              enabled: !_otpSent,
              decoration: const InputDecoration(labelText: 'Phone Number'),
              keyboardType: TextInputType.phone,
            ),
            if (_otpSent) ...[
              const SizedBox(height: 16),
              const Text('OTP sent! (For local testing, use: 123456)',
                style: TextStyle(color: Colors.green)),
              const SizedBox(height: 16),
              TextField(
                controller: _otpCtrl,
                decoration: const InputDecoration(labelText: 'Enter OTP'),
                keyboardType: TextInputType.number,
                maxLength: 6,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loading ? null : (_otpSent ? _verifyOtp : _requestOtp),
              child: _loading
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(_otpSent ? 'Verify OTP' : 'Send OTP'),
            ),
          ],
        ),
      ),
    );
  }
}
