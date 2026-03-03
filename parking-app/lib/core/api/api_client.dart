import 'package:dio/dio.dart';
import 'auth_interceptor.dart';

class ApiClient {
  static const String _baseUrl = 'http://10.0.2.2:3000/api';

  static Dio create() {
    final dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ));

    dio.interceptors.add(AuthInterceptor());
    dio.interceptors.add(LogInterceptor(
      request: true,
      responseBody: true,
    ));

    return dio;
  }
}
