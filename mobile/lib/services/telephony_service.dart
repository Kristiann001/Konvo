import 'api_client.dart';

/// Wraps the telephony provider plugin (flutter_webrtc / sip_ua — TBD once
/// the minutes provider's interface is known; see docs/05-integrations.md).
class TelephonyService {
  /// Initiates a call via the backend, which validates balance and locks
  /// the rate. Returns the CallSession + provider session_info needed to
  /// bring up the media path.
  Future<Map<String, dynamic>> initiateCall(String toE164) async {
    final res = await ApiClient.instance.dio.post(
      '/telephony/calls/initiate/',
      data: {'to': toE164},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<void> endCall(String callId) async {
    await ApiClient.instance.dio.post('/telephony/calls/$callId/end/');
  }

  Future<List<dynamic>> callHistory({int page = 1}) async {
    final res = await ApiClient.instance.dio.get(
      '/telephony/calls/',
      queryParameters: {'page': page},
    );
    return (res.data['results'] as List?) ?? [];
  }
}
