import 'dart:js_interop';

import '../captcha_javascript_error.dart';

@JS('smartCaptcha')
external SmartCaptcha? get smartCaptcha;

extension type SmartCaptcha._(JSObject _) implements JSObject {
  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#render
  external JSNumber render(String containerId, SmartCaptchaOptions options);

  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#subscribe
  external void subscribe(JSNumber widgetId, String event, JSFunction callback);

  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#execute
  external void execute([JSNumber? widgetId]);

  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#reset
  external void reset([JSNumber? widgetId]);

  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#destroy
  external void destroy([JSNumber? widgetId]);
}

extension type SmartCaptchaOptions._(JSObject _) implements JSObject {
  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#render
  external factory SmartCaptchaOptions({
    String sitekey,
    bool test,
    bool invisible,
    String shieldPosition,
    bool hideShield,
    bool webview,
    JSFunction callback,
  });

  external set hl(String language);
}

extension type SmartCaptchaJavaScriptError(JSObject _) implements JSObject {
  external JSAny? get filename;
  external JSAny? get message;
  external JSAny? get col;
  external JSAny? get line;

  static CaptchaJavaScriptError decode(JSAny? payload) {
    if (payload == null || !payload.typeofEquals('object')) {
      return const CaptchaJavaScriptError();
    }

    final details = SmartCaptchaJavaScriptError(payload as JSObject);
    return decodeJavaScriptErrorDetails(
      filename: _errorField(details.filename),
      message: _errorField(details.message),
      column: _errorField(details.col),
      line: _errorField(details.line),
    );
  }

  static Object? _errorField(JSAny? value) => value != null &&
          (value.typeofEquals('string') || value.typeofEquals('number'))
      ? value.dartify()
      : null;
}
