import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/captcha_javascript_error.dart'
    show decodeJavaScriptErrorDetails;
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

  test('decodes integral JavaScript error locations', () {
    final error = decodeJavaScriptErrorDetails(column: 7, line: 42.0);

    expect(error.column, equals(7));
    expect(error.line, equals(42));
  });

  test('omits JavaScript error locations that are not integral numbers', () {
    for (final value in [null, '42', 1.5, double.nan, double.infinity]) {
      expect(
        decodeJavaScriptErrorDetails(line: value).line,
        isNull,
        reason: '$value',
      );
    }
  });
}
