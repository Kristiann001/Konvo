import 'api_client.dart';

class WalletService {
  Future<int> balanceMinor() async {
    final res = await ApiClient.instance.dio.get('/wallet/');
    return (res.data['balance_minor'] as num).toInt();
  }

  Future<Map<String, dynamic>> quote(String toE164) async {
    final res = await ApiClient.instance.dio.get(
      '/rates/quote/',
      queryParameters: {'to': toE164},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> transactions({int page = 1}) async {
    final res = await ApiClient.instance.dio.get(
      '/wallet/transactions/',
      queryParameters: {'page': page},
    );
    return (res.data['results'] as List?) ?? [];
  }
}
