import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/captcha_language.dart';

void main() {
  group('$CaptchaLanguage', () {
    test('uses language codes as enum names', () {
      expect(
        CaptchaLanguage.values.map((language) => language.name),
        equals(['ru', 'en', 'be', 'kk', 'tt', 'uk', 'uz', 'tr']),
      );
    });
  });
}
