import 'package:flutter_test/flutter_test.dart';
import 'package:konvo/config.dart';

void main() {
  test('api base url defaults to emulator loopback', () {
    expect(AppConfig.apiBaseUrl, contains('api/v1'));
  });
}
