import 'package:dio/dio.dart';

import 'api_client.dart';

class AuthService {
  Future<void> requestOtp(String phone) async {
    await ApiClient.instance.dio.post('/auth/otp/request/', data: {'phone': phone});
  }

  Future<Map<String, dynamic>> verifyOtp(String phone, String code) async {
    final res = await ApiClient.instance.dio.post(
      '/auth/otp/verify/',
      data: {'phone': phone, 'code': code},
    );
    final data = res.data as Map<String, dynamic>;
    await ApiClient.instance.saveTokens(
      access: data['access'] as String,
      refresh: data['refresh'] as String,
    );
    return data['user'] as Map<String, dynamic>;
  }

  Future<void> logout() => ApiClient.instance.clearTokens();
}
