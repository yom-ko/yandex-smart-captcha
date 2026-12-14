import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/yandex_smart_captcha.dart';

void main() {
  group('$CaptchaJavaScriptError', () {
    test('includes the message and source location in diagnostics', () {
      const error = CaptchaJavaScriptError(
        filename: 'captcha.js',
        message: 'Widget initialization failed',
        column: 17,
        line: 42,
      );

      expect(
        error.toString(),
        allOf(
          contains('filename: captcha.js'),
          contains('message: Widget initialization failed'),
          contains('column: 17'),
          contains('line: 42'),
        ),
      );
    });
  });
}
