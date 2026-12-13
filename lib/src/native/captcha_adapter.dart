import 'dart:convert';
import 'dart:math';

import '../captcha_config.dart';
import '../captcha_event.dart';

const widgetIdProp = 'yscWidgetId';

final class SmartCaptcha {
  final String bridgeNonce = _generateBridgeNonce();
  late final String htmlData;

  SmartCaptcha(CaptchaConfig config) {
    const containerId = 'smart-captcha-container';

    final CaptchaConfig(
      :clientKey,
      :language,
      :alwaysShowChallenge,
      :useInvisibleMode,
      :badgePosition,
      :hideBadge,
      :useWebViewMode,
      :initialScale,
      :allowUserScaling,
      :maximumScale,
    ) = config;

    final htmlLang = language == null ? '' : ' lang="${language.name}"';

    final safeInitialScale = initialScale.clamp(0.1, 10.0);
    final safeAllowUserScaling = allowUserScaling ? 'yes' : 'no';
    final safeMaximumScale = maximumScale.clamp(0.1, 10.0);
    final safeBridgeNonce = _encodeJsValue(bridgeNonce);

    final optionsJson = _encodeJsValue({
      'sitekey': clientKey,
      if (language != null) 'hl': language.name,
      'test': alwaysShowChallenge,
      'invisible': useInvisibleMode,
      'shieldPosition': badgePosition.id,
      'hideShield': hideBadge,
      'webview': useWebViewMode,
    });

    final eventsJson = jsonEncode(
      CaptchaEvent.values
          .where((e) => e.subscribable)
          .map((e) => {'id': e.id, 'name': e.name})
          .toList(),
    );

    htmlData = '''
<!doctype html>
<html$htmlLang>
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=$safeInitialScale, user-scalable=$safeAllowUserScaling, maximum-scale=$safeMaximumScale" />
    <title></title>
    <script>
      let isNetworkErrorReported = false;

      const emit = (function () {
        const bridgeNonce = $safeBridgeNonce;
        return function (handlerName, ...args) {
          return window.flutter_inappwebview.callHandler(handlerName, bridgeNonce, ...args);
        };
      })();

      function isHandlerReady() {
        return (
          typeof window.flutter_inappwebview !== "undefined" &&
          typeof window.flutter_inappwebview.callHandler === "function"
        );
      }

      function reportNetworkError() {
        if (isNetworkErrorReported) return;

        if (isHandlerReady()) {
          isNetworkErrorReported = true;
          emit("${CaptchaEvent.networkError.name}");
        } else {
          window.addEventListener("flutterInAppWebViewPlatformReady", reportNetworkError, { once: true });
        }
      }

      function initializeCaptcha() {
        if (!window.smartCaptcha) {
          reportNetworkError();
          return;
        }

        function resultCallback(token) {
          emit("${CaptchaEvent.challengeSolved.name}", token);
        }

        try {
          const options = $optionsJson;
          options.callback = resultCallback;
          const widgetId = window.smartCaptcha.render("$containerId", options);

          window.$widgetIdProp = widgetId;
          const events = $eventsJson;
          events.forEach(function (e) {
            window.smartCaptcha.subscribe(widgetId, e.id, function (...args) {
              emit(e.name, ...args);
            });
          });

          emit("${CaptchaEvent.captchaReady.name}");
        } catch (e) {
          emit("${CaptchaEvent.javaScriptError.name}", {
            message: String(e && e.message !== undefined ? e.message : e),
          });
          return;
        }
      }

      function onLoadFunction() {
        if (isHandlerReady()) {
          initializeCaptcha();
        } else {
          window.addEventListener("flutterInAppWebViewPlatformReady", initializeCaptcha, { once: true });
        }
      }
    </script>
    <script
      src="https://smartcaptcha.cloud.yandex.ru/captcha.js?render=onload&onload=onLoadFunction"
      onerror="reportNetworkError()"
      defer
    ></script>
    <style>
      .SmartCaptcha-Spin {
        display: none !important;
      }
    </style>
  </head>
  <body>
    <div id="$containerId" style="height:118px"></div>
  </body>
</html>
''';
  }

  String callWidgetMethod(String method) => '''
try {
  window.smartCaptcha.$method(window.$widgetIdProp);
} catch (e) {
  const bridgeNonce = ${_encodeJsValue(bridgeNonce)};
  window.flutter_inappwebview.callHandler("${CaptchaEvent.javaScriptError.name}", bridgeNonce, {
    message: String(e && e.message !== undefined ? e.message : e),
  });
}''';

  static String _encodeJsValue(Object value) => jsonEncode(value)
      .replaceAll('<', r'\u003C')
      .replaceAll('>', r'\u003E')
      .replaceAll('&', r'\u0026')
      .replaceAll('\u2028', r'\u2028')
      .replaceAll('\u2029', r'\u2029');

  static String _generateBridgeNonce() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
