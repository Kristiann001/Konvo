import 'package:flutter_contacts/flutter_contacts.dart';

/// A phone contact normalized for dialing.
class DialableContact {
  const DialableContact({required this.name, required this.e164});
  final String name;
  final String e164;
}

class ContactsService {
  /// Requests contacts permission. Returns true if granted.
  Future<bool> requestPermission() => FlutterContacts.requestPermission(readonly: true);

  /// Fetches device contacts and returns those with a dialable phone number,
  /// normalized to E.164 where possible.
  Future<List<DialableContact>> fetchDialable() async {
    if (!await FlutterContacts.requestPermission(readonly: true)) {
      return [];
    }
    final contacts = await FlutterContacts.getContacts(
      withProperties: true,
      sorted: true,
    );
    final result = <DialableContact>[];
    for (final c in contacts) {
      final phone = c.phones.isNotEmpty ? c.phones.first.number : null;
      if (phone == null) continue;
      final e164 = _normalize(phone);
      if (e164 != null) {
        result.add(DialableContact(name: c.displayName, e164: e164));
      }
    }
    return result;
  }

  /// Best-effort normalization to E.164. Returns null if unusable.
  static String? _normalize(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.startsWith('+')) {
      digits = digits.substring(1);
      return digits.length >= 8 ? '+$digits' : null;
    }
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('0') && digits.length == 10) {
      // Local Kenyan format 07XXXXXXXX → +2547XXXXXXXX
      return '+254${digits.substring(1)}';
    }
    if (digits.startsWith('254') && digits.length >= 12) return '+$digits';
    if (digits.length >= 8 && digits.length <= 15) return '+$digits';
    return null;
  }
}
