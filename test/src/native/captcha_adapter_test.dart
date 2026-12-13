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
    DPNBadgePosition badgePosition = DPNBadgePosition.bottomRight,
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
        expect(html, contains('width=device-width'));
        expect(html, contains(RegExp(r'initial-scale=1(?:\.0)?')));
        expect(html, contains('user-scalable=no'));
        expect(html, contains(RegExp(r'maximum-scale=3(?:\.0)?')));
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
          badgePosition: DPNBadgePosition.topLeft,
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
        expect(html, contains('initial-scale=1.5'));
        expect(html, contains('user-scalable=yes'));
        expect(html, contains(RegExp(r'maximum-scale=4(?:\.0)?')));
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
          badgePosition: DPNBadgePosition.centerLeft,
        ).htmlData;

        expect(html, contains('<html lang="tr">'));
        final options = widgetOptionsFrom(html);
        expect(options['hl'], equals('tr'));
        expect(options['shieldPosition'], equals('center-left'));
      });

      test('serializes user scaling as a safe yes-or-no value', () {
        final enabledHtml = createCaptcha(allowUserScaling: true).htmlData;
        final disabledHtml = createCaptcha().htmlData;

        expect(enabledHtml, contains('user-scalable=yes'));
        expect(disabledHtml, contains('user-scalable=no'));
      });

      test('serializes valid viewport scale values', () {
        final html = createCaptcha(
          initialScale: 2.0,
          maximumScale: 3.5,
        ).htmlData;

        expect(html, contains('initial-scale=2.0'));
        expect(html, contains('maximum-scale=3.5'));
      });

      test('clamps viewport scales to the supported range', () {
        final belowMinimum = createCaptcha(
          initialScale: 0,
          maximumScale: -1,
        ).htmlData;
        final aboveMaximum = createCaptcha(
          initialScale: 20,
          maximumScale: 11,
        ).htmlData;

        expect(belowMinimum, contains('initial-scale=0.1'));
        expect(belowMinimum, contains('maximum-scale=0.1'));
        expect(aboveMaximum, contains('initial-scale=10.0'));
        expect(aboveMaximum, contains('maximum-scale=10.0'));
      });
    });

    group('event wiring', () {
      test('reports a missing SmartCaptcha script before rendering', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('if (!window.smartCaptcha)'));
        expect(html, contains('"${CaptchaEvent.networkError.name}"'));
        expect(html, contains('return;'));
        expect(
          html.indexOf('return;'),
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
            contains('emit("${CaptchaEvent.javaScriptError.name}");'),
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

      test('contains captchaReady event handler', () {
        final html = createCaptcha().htmlData;

        expect(html, contains('emit("${CaptchaEvent.captchaReady.name}");'));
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
          equals(
            CaptchaEvent.values
                .where((event) => event.subscribable)
                .map((event) => {'id': event.id, 'name': event.name})
                .toList(),
          ),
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

        expect(html, contains('emit(e.name);'));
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
          '("${CaptchaEvent.javaScriptError.name}", bridgeNonce);',
        ),
      );
    });
  });
}
