@TestOn('vm')
library;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/captcha_event.dart';
import 'package:yandex_smart_captcha/src/captcha_platform_controller.dart';
import 'package:yandex_smart_captcha/src/native/captcha_adapter.dart';
import 'package:yandex_smart_captcha/src/native/captcha_adapter_controller.dart';
import 'package:yandex_smart_captcha/yandex_smart_captcha.dart';

import '../../mocks/in_app_webview_platform_fake.dart';

void main() {
  group('$CaptchaAdapterController', () {
    CaptchaAdapterController createController({
      CaptchaConfig config = const CaptchaConfig(clientKey: 'client-key'),
      CaptchaAdapterCallbacks? callbacks,
      String? baseUrl,
    }) {
      return CaptchaAdapterController(
        config: config,
        callbacks: callbacks ??
            CaptchaAdapterCallbacks(
              onChallengeSolved: (_) {},
            ),
        baseUrl: baseUrl,
      );
    }

    PlatformInAppWebViewControllerFake attachWebView(
      CaptchaAdapterController controller,
    ) {
      final wvController = PlatformInAppWebViewControllerFake()
        ..bridgeNonce = bridgeNonceFrom(controller.initialData.data);
      controller.attachWebViewController(
        InAppWebViewController.fromPlatform(platform: wvController),
      );
      return wvController;
    }

    Matcher callsWidgetMethod(String method) =>
        contains('window.smartCaptcha.$method(window.$widgetIdProp);');

    test('creates initial data with the configured document origin', () {
      final controller = createController(
        baseUrl: 'https://captcha.example',
      );

      expect(controller.initialData.baseUrl, WebUri('https://captcha.example'));
      expect(controller.initialData.data, contains('"sitekey":"client-key"'));

      controller.dispose();
    });

    test('rejects a base URL that is not a valid HTTP(S) origin', () {
      expect(
        () => createController(baseUrl: 'captcha.example'),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.name,
            'name',
            'baseUrl',
          ),
        ),
      );
    });

    test('accepts viewport scales at the supported bounds', () {
      for (final config in [
        const CaptchaConfig(
          clientKey: 'client-key',
          initialScale: 0.1,
          maximumScale: 0.1,
        ),
        const CaptchaConfig(
          clientKey: 'client-key',
          initialScale: 10.0,
          maximumScale: 10.0,
        ),
      ]) {
        final controller = createController(config: config);
        expect(
          controller.initialData.data,
          contains('initial-scale=${config.initialScale}'),
        );
        expect(
          controller.initialData.data,
          contains('maximum-scale=${config.maximumScale}'),
        );
        controller.dispose();
      }
    });

    test('delegates controller operations to the attached WebView', () async {
      final controller = createController();
      final wvController = attachWebView(controller);
      wvController.emit(CaptchaEvent.captchaReady.name);

      await controller.execute();
      await controller.reset();
      await controller.destroy();

      expect(
        wvController.evaluatedJavascriptSources,
        equals([
          callsWidgetMethod('execute'),
          callsWidgetMethod('reset'),
          callsWidgetMethod('destroy'),
        ]),
      );

      controller.dispose();
    });

    test(
      'does not allow controller operations before ready or after destroy',
      () async {
        final controller = createController();
        final wvController = attachWebView(controller);

        await controller.execute();
        await controller.reset();
        expect(wvController.evaluatedJavascriptSources, isEmpty);
        expect(controller.isReady.value, isFalse);
        expect(controller.isLoaded.value, isFalse);

        wvController.emit(CaptchaEvent.captchaReady.name);
        expect(controller.isReady.value, isTrue);
        expect(controller.isLoaded.value, isTrue);

        await controller.destroy();

        expect(controller.isReady.value, isFalse);
        expect(controller.isLoaded.value, isTrue);
        expect(
          wvController.evaluatedJavascriptSources,
          equals([callsWidgetMethod('destroy')]),
        );

        await controller.execute();
        await controller.reset();
        await controller.destroy();

        expect(controller.isReady.value, isFalse);
        expect(
          wvController.evaluatedJavascriptSources,
          equals([callsWidgetMethod('destroy')]),
        );

        controller.dispose();
      },
    );

    test('dispatches every bridge event and converts challenge tokens', () {
      final solvedTokens = <String?>[];
      var readyCalls = 0;
      var shownCalls = 0;
      var hiddenCalls = 0;
      var expiredCalls = 0;
      var networkErrorCalls = 0;
      var javaScriptErrorCalls = 0;

      final controller = createController(
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: solvedTokens.add,
          onCaptchaReady: () => readyCalls++,
          onChallengeShown: () => shownCalls++,
          onChallengeHidden: () => hiddenCalls++,
          onTokenExpired: () => expiredCalls++,
          onNetworkError: () => networkErrorCalls++,
          onJavaScriptError: (_) => javaScriptErrorCalls++,
        ),
      );
      final wvController = attachWebView(controller);

      wvController.emit(CaptchaEvent.captchaReady.name);
      wvController.emit(CaptchaEvent.challengeShown.name);
      wvController.emit(CaptchaEvent.challengeHidden.name);
      wvController.emit(CaptchaEvent.challengeSolved.name, ['token']);
      wvController.emit(CaptchaEvent.challengeSolved.name, ['']);
      wvController.emit(CaptchaEvent.challengeSolved.name, ['null']);
      wvController.emit(CaptchaEvent.challengeSolved.name);
      wvController.emit(CaptchaEvent.tokenExpired.name);
      wvController.emit(CaptchaEvent.networkError.name);
      wvController.emit(CaptchaEvent.javaScriptError.name);

      expect(controller.isReady.value, isTrue);
      expect(readyCalls, 1);
      expect(shownCalls, 1);
      expect(hiddenCalls, 1);
      expect(solvedTokens, equals(['token', null, null, null]));
      expect(expiredCalls, 1);
      expect(networkErrorCalls, 1);
      expect(javaScriptErrorCalls, 1);

      controller.dispose();
    });

    test('reports WebView evaluation failures as JavaScript errors', () async {
      final errors = <CaptchaJavaScriptError>[];
      final controller = createController(
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: (_) {},
          onJavaScriptError: errors.add,
        ),
      );
      final wvController = attachWebView(controller)
        ..evaluateJavascriptError = StateError('evaluation failed');
      wvController.emit(CaptchaEvent.captchaReady.name);

      await controller.execute();
      await controller.reset();
      await controller.destroy();

      expect(errors, hasLength(3));
      expect(errors.map((error) => error.message),
          everyElement(contains('evaluation failed')));
      expect(controller.isReady.value, isFalse);

      controller.dispose();
    });

    test('reports absent JavaScript error metadata without inventing values',
        () {
      final errors = <CaptchaJavaScriptError>[];
      final controller = createController(
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: (_) {},
          onJavaScriptError: errors.add,
        ),
      );
      final webView = attachWebView(controller);
      webView.emit(CaptchaEvent.javaScriptError.name);
      webView.emit(CaptchaEvent.javaScriptError.name, [
        {'message': 'failed', 'line': 42.0, 'col': null},
      ]);

      expect(errors, hasLength(2));
      expect(errors.first.message, isNull);
      expect(errors.first.filename, isNull);
      expect(errors.first.line, isNull);
      expect(errors.first.column, isNull);
      expect(errors.last.message, equals('failed'));
      expect(errors.last.line, equals(42));
      expect(errors.last.column, isNull);
      controller.dispose();
    });

    test('does not touch state when disposed during destroy', () async {
      final controller = createController();
      final wvController = attachWebView(controller);
      wvController.emit(CaptchaEvent.captchaReady.name);

      final pending = controller.destroy();
      controller.dispose();

      await expectLater(pending, completes);
    });

    test('allows main-frame navigations without a URL', () {
      final controller = createController();

      expect(
        controller.decideNavigation(
          NavigationAction(request: URLRequest(), isForMainFrame: true),
        ),
        NavigationActionPolicy.ALLOW,
      );

      controller.dispose();
    });

    test('matches the initial document regardless of host casing', () {
      final requestedUrls = <Uri>[];
      final controller = createController(
        baseUrl: 'HTTPS://Example.COM',
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: (_) {},
          onNavigationRequest: (url) {
            requestedUrls.add(url);
            return false;
          },
        ),
      );

      expect(
        controller.decideNavigation(
          NavigationAction(
            request: URLRequest(url: WebUri('https://example.com/')),
            isForMainFrame: true,
          ),
        ),
        NavigationActionPolicy.ALLOW,
      );
      expect(requestedUrls, isEmpty);

      controller.dispose();
    });

    test('blocks unparseable URLs without calling the navigation callback', () {
      final requestedUrls = <Uri>[];
      final controller = createController(
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: (_) {},
          onNavigationRequest: (url) {
            requestedUrls.add(url);
            return true;
          },
        ),
      );
      final url = WebUri('intent://not:valid_uri');
      expect(url.isValidUri, isFalse);

      expect(
        controller.decideNavigation(
          NavigationAction(request: URLRequest(url: url), isForMainFrame: true),
        ),
        NavigationActionPolicy.CANCEL,
      );
      expect(requestedUrls, isEmpty);

      controller.dispose();
    });

    test(
      'stops being ready when the host allows leaving the document',
      () async {
        final controller = createController(
          callbacks: CaptchaAdapterCallbacks(
            onChallengeSolved: (_) {},
            onNavigationRequest: (_) => true,
          ),
        );
        final wvController = attachWebView(controller);
        wvController.emit(CaptchaEvent.captchaReady.name);

        expect(
          controller.decideNavigation(
            NavigationAction(
              request: URLRequest(url: WebUri('https://yandex.com/legal')),
              isForMainFrame: true,
            ),
          ),
          NavigationActionPolicy.ALLOW,
        );
        expect(controller.isReady.value, isFalse);

        await controller.execute();
        expect(wvController.evaluatedJavascriptSources, isEmpty);

        controller.dispose();
      },
    );

    test('ignores bridge calls without the document nonce', () {
      final solvedTokens = <String?>[];
      var readyCalls = 0;
      final controller = createController(
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: solvedTokens.add,
          onCaptchaReady: () => readyCalls++,
        ),
      );
      final wvController = attachWebView(controller);

      wvController.emitUntrusted(CaptchaEvent.captchaReady.name);
      wvController.emitUntrusted(CaptchaEvent.captchaReady.name, ['forged']);
      wvController.emitUntrusted(CaptchaEvent.challengeSolved.name, ['forged']);
      wvController.emitUntrusted(
        CaptchaEvent.challengeSolved.name,
        ['forged', 'token'],
      );

      expect(readyCalls, isZero);
      expect(solvedTokens, isEmpty);
      expect(controller.isReady.value, isFalse);

      wvController.emitUntrusted(
        CaptchaEvent.challengeSolved.name,
        [wvController.bridgeNonce, 'token'],
      );
      expect(solvedTokens, equals(['token']));

      controller.dispose();
    });

    test('controller operations are safe before WebView attachment', () async {
      final controller = createController();

      await controller.execute();
      await controller.reset();
      await controller.destroy();

      controller.dispose();
    });

    test('dispose is idempotent and ignores late WebView events', () async {
      var readyCalls = 0;
      final controller = createController(
        callbacks: CaptchaAdapterCallbacks(
          onChallengeSolved: (_) {},
          onCaptchaReady: () => readyCalls++,
        ),
      );
      final wvController = attachWebView(controller);
      controller.dispose();
      controller.dispose();
      wvController.emit(CaptchaEvent.captchaReady.name);
      await controller.execute();

      expect(readyCalls, isZero);
      expect(wvController.evaluatedJavascriptSources, isEmpty);
    });
  });
}
