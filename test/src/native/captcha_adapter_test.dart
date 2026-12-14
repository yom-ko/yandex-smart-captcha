@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/captcha_config.dart';
import 'package:yandex_smart_captcha/src/captcha_event.dart';
import 'package:yandex_smart_captcha/src/captcha_language.dart';
import 'package:yandex_smart_captcha/src/dpn_badge_position.dart';
import 'package:yandex_smart_captcha/src/native/captcha_adapter.dart';

void main() {
  SmartCaptcha createCaptcha({
    String clientKey = 'client-key',
    CaptchaLanguage language = CaptchaLanguage.en,
    bool alwaysShowChallenge = false,
    bool useInvisibleMode = false,
    DpnBadgePosition badgePosition = DpnBadgePosition.bottomRight,
    bool hideBadge = false,
    double initialScale = 1,
    bool allowUserScaling = false,
    double maximumScale = 3,
    bool useWebViewMode = true,
  }) {
    return SmartCaptcha(
      CaptchaConfig(
        clientKey: clientKey,
        language: language,
        alwaysShowChallenge: alwaysShowChallenge,
        useInvisibleMode: useInvisibleMode,
        badgePosition: badgePosition,
        hideBadge: hideBadge,
        initialScale: initialScale,
        allowUserScaling: allowUserScaling,
        maximumScale: maximumScale,
        useWebViewMode: useWebViewMode,
      ),
    );
  }

  List<Map<String, dynamic>> subscribedEventsFrom(String html) {
    final match = RegExp(r'const events = (\[[\s\S]*?\]);').firstMatch(html);

    expect(match, isNotNull);
    return (jsonDecode(match!.group(1)!) as List<dynamic>)
        .cast<Map<String, dynamic>>();
  }

  Map<String, String> viewportFrom(String html) {
    final match =
        RegExp(r'<meta name="viewport" content="([^"]*)" />').firstMatch(html);

    expect(match, isNotNull);
    return {
      for (final entry in match!.group(1)!.split(', '))
        entry.split('=').first: entry.split('=').last,
    };
  }

  Map<String, dynamic> widgetOptionsFrom(String html) {
    final match = RegExp(r'const options = (\{[^\n]*\});').firstMatch(html);

    expect(match, isNotNull);
    return jsonDecode(match!.group(1)!) as Map<String, dynamic>;
  }

  group('$SmartCaptcha', () {
    group('HTML structure', () {
      test('contains the document structure and captcha container', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('<!doctype html>'));
        expect(html, contains('<html lang="en">'));
        expect(html, contains('<head>'));
        expect(html, contains('</head>'));
        expect(html, contains('<body>'));
        expect(html, contains('</body>'));
        expect(
          html,
          contains(
            '<div id="smart-captcha-container" style="height:118px"></div>',
          ),
        );
      });

      test('contains charset, viewport, and SmartCaptcha script tags', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('<meta charset="utf-8" />'));
        expect(
          viewportFrom(html),
          equals({
            'width': 'device-width',
            'initial-scale': '1.0',
            'user-scalable': 'no',
            'maximum-scale': '3.0',
          }),
        );
        expect(
          html,
          contains(
            'src="https://smartcaptcha.cloud.yandex.ru/captcha.js?render=onload&onload=onLoadFunction"',
          ),
        );
        expect(html, contains('defer'));
      });

      test('hides the SmartCaptcha loading spinner', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('.SmartCaptcha-Spin'));
        expect(
          html,
          contains('display: none !important;'),
        );
      });
    });

    group('configuration', () {
      test('leaves the language unset when there is no override', () {
        final html =
            SmartCaptcha(const CaptchaConfig(clientKey: 'client-key')).htmlData;

        expect(html, contains('<html>'));
        expect(widgetOptionsFrom(html), isNot(contains('hl')));
      });

      test('serializes all widget configuration', () {
        final html = createCaptcha(
          clientKey: 'test-key',
          language: CaptchaLanguage.ru,
          alwaysShowChallenge: true,
          useInvisibleMode: true,
          badgePosition: DpnBadgePosition.topLeft,
          hideBadge: true,
          initialScale: 1.5,
          allowUserScaling: true,
          maximumScale: 4,
          useWebViewMode: false,
        ).htmlData;

        expect(html, contains('<html lang="ru">'));
        expect(
          widgetOptionsFrom(html),
          equals({
            'sitekey': 'test-key',
            'hl': 'ru',
            'test': true,
            'invisible': true,
            'shieldPosition': 'top-left',
            'hideShield': true,
            'webview': false,
          }),
        );
        expect(
          viewportFrom(html),
          equals({
            'width': 'device-width',
            'initial-scale': '1.5',
            'user-scalable': 'yes',
            'maximum-scale': '4.0',
          }),
        );
      });

      test('escapes JavaScript string configuration values', () {
        final html = createCaptcha(
          clientKey: 'key"\\</script><script>\u2028\u2029',
        ).htmlData;

        expect(
          html,
          contains(
            r'"sitekey":"key\"\\\u003C/script\u003E\u003Cscript\u003E\u2028\u2029"',
          ),
        );
        expect(html, isNot(contains('</script><script>')));
        expect(
          widgetOptionsFrom(html)['sitekey'],
          equals('key"\\</script><script>\u2028\u2029'),
        );
      });

      test('serializes enum configuration into HTML and SmartCaptcha options',
          () {
        final html = createCaptcha(
          language: CaptchaLanguage.tr,
          badgePosition: DpnBadgePosition.centerLeft,
        ).htmlData;

        expect(html, contains('<html lang="tr">'));
        final options = widgetOptionsFrom(html);
        expect(options['hl'], equals('tr'));
        expect(options['shieldPosition'], equals('center-left'));
      });

      test('serializes viewport scales at the supported bounds', () {
        final minimum = viewportFrom(
          createCaptcha(initialScale: 0.1, maximumScale: 0.1).htmlData,
        );
        final maximum = viewportFrom(
          createCaptcha(initialScale: 10, maximumScale: 10).htmlData,
        );

        expect(minimum['initial-scale'], equals('0.1'));
        expect(minimum['maximum-scale'], equals('0.1'));
        expect(maximum['initial-scale'], equals('10.0'));
        expect(maximum['maximum-scale'], equals('10.0'));
      });
    });

    group('event wiring', () {
      test('reports a missing SmartCaptcha script before rendering', () {
        final html = createCaptcha().htmlData;

        final guard = RegExp(
          r'if \(!window\.smartCaptcha\) \{\s*reportNetworkError\(\);\s*return;\s*\}',
        ).firstMatch(html);

        expect(guard, isNotNull);
        expect(
          guard!.start,
          lessThan(
            html.indexOf('const widgetId = window.smartCaptcha.render('),
          ),
        );
      });

      test(
        'reports a SmartCaptcha script load failure through the ready bridge',
        () {
          final html = createCaptcha().htmlData;

          expect(html, contains('let isNetworkErrorReported = false;'));
          expect(html, contains('if (isNetworkErrorReported) return;'));
          expect(html, contains('function isHandlerReady()'));
          expect(
            html,
            contains('typeof window.flutter_inappwebview !== "undefined"'),
          );
          expect(
            html,
            contains(
                'typeof window.flutter_inappwebview.callHandler === "function"'),
          );
          expect(html, contains('isNetworkErrorReported = true;'));
          expect(
            html,
            contains('emit("${CaptchaEvent.networkError.name}");'),
          );
          expect(
            html,
            contains(
              'window.addEventListener('
              '"flutterInAppWebViewPlatformReady", '
              'reportNetworkError, { once: true });',
            ),
          );
          expect(
            html,
            isNot(contains('setTimeout(reportNetworkError')),
          );
          expect(
            html,
            contains(
              'onerror="reportNetworkError()"',
            ),
          );
        },
      );

      test('waits for the native bridge before initializing the widget', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('function initializeCaptcha()'));
        expect(html, contains('if (isHandlerReady())'));
        expect(html, contains('initializeCaptcha();'));
        expect(
          html,
          contains(
            'window.addEventListener("flutterInAppWebViewPlatformReady", '
            'initializeCaptcha, { once: true });',
          ),
        );
      });

      test(
        'reports initialization exceptions through the JavaScript error event',
        () {
          final html = createCaptcha().htmlData;

          expect(html, contains('try {'));
          expect(html, contains('} catch (e) {'));
          expect(
            html,
            contains('emit("${CaptchaEvent.javaScriptError.name}", {'),
          );
          expect(
            html,
            contains(
                'message: String(e && e.message !== undefined ? e.message : e)'),
          );
        },
      );

      test('forwards the solved token as the bridge event payload', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('function resultCallback(token)'));
        expect(html, contains('options.callback = resultCallback;'));
        expect(
          html,
          contains('emit("${CaptchaEvent.challengeSolved.name}", token);'),
        );
      });

      test('reports readiness after subscribing to SmartCaptcha events', () {
        final html = createCaptcha().htmlData;
        final readyIndex =
            html.indexOf('emit("${CaptchaEvent.captchaReady.name}");');

        expect(readyIndex, isNonNegative);
        expect(
          readyIndex,
          greaterThan(html.indexOf('window.smartCaptcha.subscribe(')),
        );
      });

      test('passes a per-document nonce as the first bridge argument', () {
        final captcha = createCaptcha();
        final html = captcha.htmlData;

        expect(captcha.bridgeNonce, matches(RegExp(r'^[0-9a-f]{32}$')));
        expect(captcha.bridgeNonce, isNot(createCaptcha().bridgeNonce));
        expect(
          html,
          contains('const bridgeNonce = "${captcha.bridgeNonce}";'),
        );
        expect(
          html,
          contains(
            'window.flutter_inappwebview.callHandler'
            '(handlerName, bridgeNonce, ...args);',
          ),
        );
        expect(
          'window.flutter_inappwebview.callHandler('.allMatches(html),
          hasLength(1),
          reason: 'Every bridge call must go through emit()',
        );
      });

      test('subscribes to exactly the native SmartCaptcha events', () {
        final html = createCaptcha().htmlData;

        expect(
          subscribedEventsFrom(html),
          equals([
            {'id': 'challenge-visible', 'name': 'challengeShown'},
            {'id': 'challenge-hidden', 'name': 'challengeHidden'},
            {'id': 'token-expired', 'name': 'tokenExpired'},
            {'id': 'network-error', 'name': 'networkError'},
            {'id': 'javascript-error', 'name': 'javaScriptError'},
          ]),
        );
      });

      test('renders and subscribes widget using configured container', () {
        final html = createCaptcha().htmlData;

        expect(
          html,
          contains(
            'const widgetId = window.smartCaptcha.render("smart-captcha-container", options);',
          ),
        );
        expect(html, contains('window.$widgetIdProp = widgetId;'));

        expect(html, contains('emit(e.name, ...args);'));
        expect(html, contains('function (...args)'));
        expect(html, contains('window.smartCaptcha.subscribe(widgetId, e.id'));
      });
    });
  });

  group('SmartCaptcha.callWidgetMethod', () {
    test('calls the method on the rendered widget', () {
      expect(
        createCaptcha().callWidgetMethod('execute'),
        contains('window.smartCaptcha.execute(window.$widgetIdProp)'),
      );
    });

    test('reports failures through the JavaScript error event', () {
      final captcha = createCaptcha();
      final source = captcha.callWidgetMethod('reset');

      expect(
        source,
        contains('const bridgeNonce = "${captcha.bridgeNonce}";'),
      );
      expect(
        source,
        contains(
          'window.flutter_inappwebview.callHandler'
          '("${CaptchaEvent.javaScriptError.name}", bridgeNonce, {',
        ),
      );
      expect(
        source,
        contains(
            'message: String(e && e.message !== undefined ? e.message : e)'),
      );
    });
  });
}
