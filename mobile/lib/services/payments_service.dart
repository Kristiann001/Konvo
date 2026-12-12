import 'package:dio/dio.dart';

import 'api_client.dart';

class PaymentsService {
  /// Returns the created top-up id. M-Pesa triggers an STK push on the
  /// user's phone; poll [topUpStatus] until completed/failed.
  Future<String> topUpMpesa({required int amountMinor, required String phone}) async {
    final res = await ApiClient.instance.dio.post(
      '/payments/mpesa/stk/',
      data: {'amount_minor': amountMinor, 'phone': phone},
    );
    return res.data['topup_id'] as String;
  }

  Future<String> topUpCard({required int amountMinor}) async {
    try {
      final res = await ApiClient.instance.dio.post(
        '/payments/card/checkout/',
        data: {'amount_minor': amountMinor},
      );
      return res.data['checkout_url'] as String? ?? res.data['topup_id'] as String;
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error']?['message'] ?? 'Card payment failed');
    }
  }

  Future<String> topUpStatus(String topUpId) async {
    final res = await ApiClient.instance.dio.get('/payments/$topUpId/');
    return res.data['status'] as String;
  }
}
