@TestOn('vm')
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/captcha_event.dart';
import 'package:yandex_smart_captcha/src/native/captcha_adapter.dart';
import 'package:yandex_smart_captcha/yandex_smart_captcha.dart';

import 'mocks/in_app_webview_platform_fake.dart';

void main() {
  setUpAll(() {
    InAppWebViewPlatform.instance = InAppWebViewPlatformFake();
  });

  CaptchaConfig createConfig({
    CaptchaLanguage language = CaptchaLanguage.ru,
    bool alwaysShowChallenge = false,
    bool useInvisibleMode = false,
    DPNBadgePosition badgePosition = DPNBadgePosition.bottomRight,
    bool hideBadge = false,
    double initialScale = 1,
    bool allowUserScaling = false,
    double maximumScale = 3,
    bool useWebViewMode = true,
  }) {
    return CaptchaConfig(
      clientKey: 'client-key',
      language: language,
      alwaysShowChallenge: alwaysShowChallenge,
      useInvisibleMode: useInvisibleMode,
      badgePosition: badgePosition,
      hideBadge: hideBadge,
      initialScale: initialScale,
      allowUserScaling: allowUserScaling,
      maximumScale: maximumScale,
      useWebViewMode: useWebViewMode,
    );
  }

  YandexSmartCaptcha captchaWidget({
    required CaptchaConfig config,
    void Function(String? token)? onChallengeSolved,
    Color? backgroundColor,
    Widget? loadingIndicator,
    VoidCallback? onCaptchaReady,
    VoidCallback? onChallengeShown,
    VoidCallback? onChallengeHidden,
    VoidCallback? onTokenExpired,
    VoidCallback? onNetworkError,
    VoidCallback? onJavaScriptError,
    bool Function(Uri url)? onNavigationRequest,
    CaptchaController? controller,
    String? baseUrl,
  }) {
    return YandexSmartCaptcha(
      config: config,
      onChallengeSolved: onChallengeSolved ?? (_) {},
      backgroundColor: backgroundColor,
      loadingIndicator: loadingIndicator,
      onCaptchaReady: onCaptchaReady,
      onChallengeShown: onChallengeShown,
      onChallengeHidden: onChallengeHidden,
      onTokenExpired: onTokenExpired,
      onNetworkError: onNetworkError,
      onJavaScriptError: onJavaScriptError,
      onNavigationRequest: onNavigationRequest,
      controller: controller,
      baseUrl: baseUrl,
    );
  }

  /// Pumps a [YandexSmartCaptcha] widget and returns the
  /// [PlatformInAppWebViewControllerFake] backing its WebView,
  /// so tests can inspect the generated HTML, simulate JavaScript
  /// events, and verify evaluated JavaScript sources.
  Future<PlatformInAppWebViewControllerFake> pumpCaptcha(
    WidgetTester tester, {
    required CaptchaConfig config,
    void Function(String? token)? onChallengeSolved,
    Color? backgroundColor,
    Widget? loadingIndicator,
    VoidCallback? onCaptchaReady,
    VoidCallback? onChallengeShown,
    VoidCallback? onChallengeHidden,
    VoidCallback? onTokenExpired,
    VoidCallback? onNetworkError,
    VoidCallback? onJavaScriptError,
    bool Function(Uri url)? onNavigationRequest,
    CaptchaController? controller,
    String? baseUrl,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: captchaWidget(
          config: config,
          onChallengeSolved: onChallengeSolved,
          backgroundColor: backgroundColor,
          loadingIndicator: loadingIndicator,
          onCaptchaReady: onCaptchaReady,
          onChallengeShown: onChallengeShown,
          onChallengeHidden: onChallengeHidden,
          onTokenExpired: onTokenExpired,
          onNetworkError: onNetworkError,
          onJavaScriptError: onJavaScriptError,
          onNavigationRequest: onNavigationRequest,
          controller: controller,
          baseUrl: baseUrl,
        ),
      ),
    );

    final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
    final platformWidget = webView.platform as PlatformInAppWebViewWidgetFake;
    return platformWidget.controller;
  }

  Matcher callsWidgetMethod(String method) =>
      contains('window.smartCaptcha.$method(window.$widgetIdProp);');

  group('$CaptchaController', () {
    test('does nothing before it is attached to a WebView', () async {
      final captchaController = CaptchaController();

      await captchaController.execute();
      await captchaController.reset();
      await captchaController.destroy();
      captchaController.reload();
    });

    testWidgets('reload loads SmartCaptcha again after a network error',
        (tester) async {
      var readyCalls = 0;
      final captchaController = CaptchaController();
      final oldWebViewController = await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: captchaController,
        loadingIndicator: const Text('Loading'),
        onCaptchaReady: () => readyCalls++,
      );
      oldWebViewController.emit(CaptchaEvent.networkError.name);
      await tester.pump();
      expect(find.text('Loading'), findsNothing);

      captchaController.reload();
      await tester.pump();

      final newWebViewController = (tester
              .widget<InAppWebView>(find.byType(InAppWebView))
              .platform as PlatformInAppWebViewWidgetFake)
          .controller;
      expect(newWebViewController, isNot(same(oldWebViewController)));
      expect(find.text('Loading'), findsOneWidget);

      oldWebViewController.emit(CaptchaEvent.captchaReady.name);
      expect(readyCalls, isZero);
      expect(captchaController.isReady.value, isFalse);

      newWebViewController.emit(CaptchaEvent.captchaReady.name);
      await tester.pump();

      expect(readyCalls, equals(1));
      expect(captchaController.isReady.value, isTrue);
      expect(find.text('Loading'), findsNothing);
      await captchaController.execute();
      expect(oldWebViewController.evaluatedJavascriptSources, isEmpty);
      expect(
        newWebViewController.evaluatedJavascriptSources.single,
        callsWidgetMethod('execute'),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      captchaController.dispose();
    });

    testWidgets('reload restores SmartCaptcha after destroy', (tester) async {
      final captchaController = CaptchaController();
      final webViewController = await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: captchaController,
      );
      webViewController.emit(CaptchaEvent.captchaReady.name);
      await captchaController.destroy();
      expect(captchaController.isReady.value, isFalse);

      captchaController.reload();
      await tester.pump();
      (tester.widget<InAppWebView>(find.byType(InAppWebView)).platform
              as PlatformInAppWebViewWidgetFake)
          .controller
          .emit(CaptchaEvent.captchaReady.name);

      expect(captchaController.isReady.value, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      captchaController.dispose();
    });

    testWidgets('reload has no effect after the widget is removed',
        (tester) async {
      final captchaController = CaptchaController();
      await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: captchaController,
      );
      await tester.pumpWidget(const SizedBox.shrink());

      captchaController.reload();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(captchaController.isReady.value, isFalse);
      captchaController.dispose();
    });

    testWidgets('execute runs SmartCaptcha execute script', (tester) async {
      final captchaController = CaptchaController();
      final webViewController = await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: captchaController,
      );
      await tester.pump();
      webViewController.emit(CaptchaEvent.captchaReady.name);

      await captchaController.execute();

      expect(
        webViewController.evaluatedJavascriptSources,
        equals([callsWidgetMethod('execute')]),
      );
    });

    testWidgets('reset runs SmartCaptcha reset script', (tester) async {
      final captchaController = CaptchaController();
      final webViewController = await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: captchaController,
      );
      await tester.pump();
      webViewController.emit(CaptchaEvent.captchaReady.name);

      await captchaController.reset();

      expect(
        webViewController.evaluatedJavascriptSources,
        equals([callsWidgetMethod('reset')]),
      );
    });

    testWidgets('destroy runs SmartCaptcha destroy script', (tester) async {
      final captchaController = CaptchaController();
      final webViewController = await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: captchaController,
      );
      await tester.pump();
      webViewController.emit(CaptchaEvent.captchaReady.name);

      await captchaController.destroy();

      expect(
        webViewController.evaluatedJavascriptSources,
        equals([callsWidgetMethod('destroy')]),
      );
    });

    testWidgets('moves WebView control to a replacement WebView controller',
        (tester) async {
      final oldController = CaptchaController();
      final newController = CaptchaController();
      final webViewController = await pumpCaptcha(
        tester,
        config: createConfig(),
        controller: oldController,
      );
      await tester.pump();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: captchaWidget(
            config: createConfig(),
            controller: newController,
          ),
        ),
      );
      final replacementWebView =
          tester.widget<InAppWebView>(find.byType(InAppWebView));
      final replacementWebViewController =
          (replacementWebView.platform as PlatformInAppWebViewWidgetFake)
              .controller;
      replacementWebViewController.emit(CaptchaEvent.captchaReady.name);

      await oldController.execute();
      expect(webViewController.evaluatedJavascriptSources, isEmpty);

      await newController.execute();
      expect(
        replacementWebViewController.evaluatedJavascriptSources,
        equals([callsWidgetMethod('execute')]),
      );
    });

    testWidgets('updates callbacks when widget properties change',
        (tester) async {
      final config = createConfig();
      var initialReadyCalls = 0;
      var updatedReadyCalls = 0;
      final webViewController = await pumpCaptcha(
        tester,
        config: config,
        onCaptchaReady: () => initialReadyCalls++,
      );
      await tester.pump();

      webViewController.emit(CaptchaEvent.captchaReady.name);
      expect(initialReadyCalls, equals(1));

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: captchaWidget(
            config: config,
            onCaptchaReady: () => updatedReadyCalls++,
          ),
        ),
      );
      await tester.pump();

      webViewController.emit(CaptchaEvent.captchaReady.name);

      expect(initialReadyCalls, equals(1));
      expect(updatedReadyCalls, equals(1));
    });

    testWidgets(
      'recreates the adapter when configuration or base URL changes',
      (tester) async {
        final captchaController = CaptchaController();
        final oldWebViewController = await pumpCaptcha(
          tester,
          config: createConfig(language: CaptchaLanguage.ru),
          controller: captchaController,
          baseUrl: 'https://old.example.com',
        );
        await tester.pump();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: captchaWidget(
              config: createConfig(language: CaptchaLanguage.en),
              controller: captchaController,
              baseUrl: 'https://new.example.com',
            ),
          ),
        );
        await tester.pump();

        final replacementWebView =
            tester.widget<InAppWebView>(find.byType(InAppWebView));
        final replacementWebViewController =
            (replacementWebView.platform as PlatformInAppWebViewWidgetFake)
                .controller;
        final replacementHtml =
            replacementWebView.platform.params.initialData?.data ?? '';

        expect(replacementHtml, contains('"hl":"en"'));
        expect(
          replacementWebView.platform.params.initialData?.baseUrl,
          WebUri('https://new.example.com'),
        );

        replacementWebViewController.emit(CaptchaEvent.captchaReady.name);
        await captchaController.execute();

        expect(oldWebViewController.evaluatedJavascriptSources, isEmpty);
        expect(
          replacementWebViewController.evaluatedJavascriptSources,
          equals([callsWidgetMethod('execute')]),
        );
      },
    );

    testWidgets(
      'detaches its WebView controller when disposed',
      (tester) async {
        final captchaController = CaptchaController();
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();

        await tester.pumpWidget(const SizedBox.shrink());
        await captchaController.destroy();

        expect(webViewController.evaluatedJavascriptSources, isEmpty);
      },
    );

    group('isReady', () {
      test('is false before it is attached to a WebView', () {
        final captchaController = CaptchaController();

        expect(captchaController.isReady.value, isFalse);

        captchaController.dispose();
      });

      testWidgets('becomes true and notifies when SmartCaptcha is ready',
          (tester) async {
        final captchaController = CaptchaController();
        var notifications = 0;
        captchaController.isReady.addListener(() => notifications++);
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();

        expect(captchaController.isReady.value, isFalse);

        webViewController.emit(CaptchaEvent.captchaReady.name);

        expect(captchaController.isReady.value, isTrue);
        expect(notifications, equals(1));

        await tester.pumpWidget(const SizedBox.shrink());
        captchaController.dispose();
      });

      testWidgets('becomes false after destroy', (tester) async {
        final captchaController = CaptchaController();
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();
        webViewController.emit(CaptchaEvent.captchaReady.name);

        await captchaController.destroy();

        expect(captchaController.isReady.value, isFalse);

        await tester.pumpWidget(const SizedBox.shrink());
        captchaController.dispose();
      });

      testWidgets('becomes false when the widget is disposed', (tester) async {
        final captchaController = CaptchaController();
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();
        webViewController.emit(CaptchaEvent.captchaReady.name);

        await tester.pumpWidget(const SizedBox.shrink());

        expect(captchaController.isReady.value, isFalse);

        captchaController.dispose();
      });

      testWidgets('stays false until the recreated adapter is ready',
          (tester) async {
        final captchaController = CaptchaController();
        final oldWebViewController = await pumpCaptcha(
          tester,
          config: createConfig(language: CaptchaLanguage.ru),
          controller: captchaController,
        );
        await tester.pump();
        oldWebViewController.emit(CaptchaEvent.captchaReady.name);
        expect(captchaController.isReady.value, isTrue);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: captchaWidget(
              config: createConfig(language: CaptchaLanguage.en),
              controller: captchaController,
            ),
          ),
        );
        await tester.pump();

        expect(captchaController.isReady.value, isFalse);

        final replacementWebView =
            tester.widget<InAppWebView>(find.byType(InAppWebView));
        (replacementWebView.platform as PlatformInAppWebViewWidgetFake)
            .controller
            .emit(CaptchaEvent.captchaReady.name);

        expect(captchaController.isReady.value, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        captchaController.dispose();
      });

      testWidgets(
        'recovers after the WebView content process is lost',
        (tester) async {
          var readyCalls = 0;
          final captchaController = CaptchaController();
          final oldWebViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            controller: captchaController,
            onCaptchaReady: () => readyCalls++,
          );
          await tester.pump();
          oldWebViewController.emit(CaptchaEvent.captchaReady.name);
          expect(captchaController.isReady.value, isTrue);

          (tester.widget<InAppWebView>(find.byType(InAppWebView)).platform
                  as PlatformInAppWebViewWidgetFake)
              .simulateRenderProcessGone();
          await tester.pump();

          expect(captchaController.isReady.value, isFalse);
          await captchaController.execute();
          expect(oldWebViewController.evaluatedJavascriptSources, isEmpty);

          final replacementWebViewController = (tester
                  .widget<InAppWebView>(find.byType(InAppWebView))
                  .platform as PlatformInAppWebViewWidgetFake)
              .controller;
          replacementWebViewController.emit(CaptchaEvent.captchaReady.name);

          expect(readyCalls, 2);
          expect(captchaController.isReady.value, isTrue);

          await captchaController.execute();
          expect(
            replacementWebViewController.evaluatedJavascriptSources.single,
            contains('execute'),
          );

          await tester.pumpWidget(const SizedBox.shrink());
          captchaController.dispose();
        },
      );

      testWidgets('moves to the replacement controller', (tester) async {
        final oldController = CaptchaController();
        final newController = CaptchaController();
        final config = createConfig();
        final webViewController = await pumpCaptcha(
          tester,
          config: config,
          controller: oldController,
        );
        await tester.pump();
        webViewController.emit(CaptchaEvent.captchaReady.name);
        expect(oldController.isReady.value, isTrue);
        expect(newController.isReady.value, isFalse);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: captchaWidget(config: config, controller: newController),
          ),
        );

        expect(oldController.isReady.value, isFalse);

        final replacementWebView =
            tester.widget<InAppWebView>(find.byType(InAppWebView));
        (replacementWebView.platform as PlatformInAppWebViewWidgetFake)
            .controller
            .emit(CaptchaEvent.captchaReady.name);

        expect(oldController.isReady.value, isFalse);
        expect(newController.isReady.value, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        oldController.dispose();
        newController.dispose();
      });

      testWidgets('is not updated after the controller is disposed',
          (tester) async {
        final captchaController = CaptchaController();
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();

        captchaController.dispose();
        webViewController.emit(CaptchaEvent.captchaReady.name);
        await tester.pumpWidget(const SizedBox.shrink());

        expect(tester.takeException(), isNull);
      });

      group('with a listener outside the captcha subtree', () {
        Widget readyListenerApp(
          CaptchaController controller, {
          bool showCaptcha = true,
          CaptchaConfig? config,
        }) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: controller.isReady,
                  builder: (_, isReady, __) => Text('ready=$isReady'),
                ),
                if (showCaptcha)
                  Expanded(
                    child: captchaWidget(
                      config: config ?? createConfig(),
                      controller: controller,
                    ),
                  ),
              ],
            ),
          );
        }

        Future<void> emitReady(WidgetTester tester) async {
          final webView =
              tester.widget<InAppWebView>(find.byType(InAppWebView));
          (webView.platform as PlatformInAppWebViewWidgetFake)
              .controller
              .emit(CaptchaEvent.captchaReady.name);
          await tester.pump();
        }

        testWidgets('rebuilds when SmartCaptcha becomes ready', (tester) async {
          final captchaController = CaptchaController();
          await tester.pumpWidget(readyListenerApp(captchaController));
          await tester.pump();
          expect(find.text('ready=false'), findsOneWidget);

          await emitReady(tester);

          expect(find.text('ready=true'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          captchaController.dispose();
        });

        testWidgets('is notified without errors when the widget is removed',
            (tester) async {
          final captchaController = CaptchaController();
          await tester.pumpWidget(readyListenerApp(captchaController));
          await tester.pump();
          await emitReady(tester);

          await tester.pumpWidget(
            readyListenerApp(captchaController, showCaptcha: false),
          );

          expect(tester.takeException(), isNull);
          expect(captchaController.isReady.value, isFalse);

          await tester.pump();

          expect(find.text('ready=false'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          captchaController.dispose();
        });

        testWidgets(
          'is notified without errors when the adapter is recreated',
          (tester) async {
            final captchaController = CaptchaController();
            await tester.pumpWidget(readyListenerApp(captchaController));
            await tester.pump();
            await emitReady(tester);

            await tester.pumpWidget(
              readyListenerApp(
                captchaController,
                config: createConfig(language: CaptchaLanguage.en),
              ),
            );

            expect(tester.takeException(), isNull);
            expect(captchaController.isReady.value, isFalse);

            await tester.pump();

            expect(find.text('ready=false'), findsOneWidget);

            await emitReady(tester);

            expect(find.text('ready=true'), findsOneWidget);

            await tester.pumpWidget(const SizedBox.shrink());
            captchaController.dispose();
          },
        );

        testWidgets(
          'is notified without errors when the controller is replaced',
          (tester) async {
            final oldController = CaptchaController();
            final newController = CaptchaController();
            await tester.pumpWidget(readyListenerApp(oldController));
            await tester.pump();
            await emitReady(tester);

            await tester.pumpWidget(readyListenerApp(newController));

            expect(tester.takeException(), isNull);

            await tester.pump();
            await emitReady(tester);

            expect(oldController.isReady.value, isFalse);
            expect(newController.isReady.value, isTrue);

            await tester.pumpWidget(const SizedBox.shrink());
            oldController.dispose();
            newController.dispose();
          },
        );
      });
    });
  });

  group('$YandexSmartCaptcha', () {
    test('stores its configuration, widget properties, and callbacks', () {
      final config = createConfig();
      void onChallengeSolved(String? token) {}
      const backgroundColor = Color(0xFFF44336);
      const loadingIndicator = SizedBox.shrink();
      void onCaptchaReady() {}
      void onChallengeShown() {}
      void onChallengeHidden() {}
      void onTokenExpired() {}
      void onNetworkError() {}
      void onJavaScriptError() {}
      bool onNavigationRequest(Uri url) => true;
      final controller = CaptchaController();
      const baseUrl = 'https://example.com';

      final widget = YandexSmartCaptcha(
        config: config,
        onChallengeSolved: onChallengeSolved,
        backgroundColor: backgroundColor,
        loadingIndicator: loadingIndicator,
        onCaptchaReady: onCaptchaReady,
        onChallengeShown: onChallengeShown,
        onChallengeHidden: onChallengeHidden,
        onTokenExpired: onTokenExpired,
        onNetworkError: onNetworkError,
        onJavaScriptError: onJavaScriptError,
        onNavigationRequest: onNavigationRequest,
        controller: controller,
        baseUrl: baseUrl,
      );

      expect(widget.config, same(config));
      expect(widget.config.clientKey, equals('client-key'));
      expect(widget.onChallengeSolved, same(onChallengeSolved));
      expect(widget.backgroundColor, same(backgroundColor));
      expect(widget.controller, same(controller));
      expect(widget.onCaptchaReady, same(onCaptchaReady));
      expect(widget.onChallengeShown, same(onChallengeShown));
      expect(widget.onChallengeHidden, same(onChallengeHidden));
      expect(widget.onTokenExpired, same(onTokenExpired));
      expect(widget.onNetworkError, same(onNetworkError));
      expect(widget.onJavaScriptError, same(onJavaScriptError));
      expect(widget.onNavigationRequest, same(onNavigationRequest));
      expect(widget.loadingIndicator, same(loadingIndicator));
      expect(widget.baseUrl, equals(baseUrl));
    });

    test('creates a state for the widget', () {
      final widget = YandexSmartCaptcha(
        config: createConfig(),
        onChallengeSolved: (_) {},
      );

      expect(widget.createState(), isA<State<YandexSmartCaptcha>>());
    });

    group('generated WebView HTML', () {
      testWidgets('reflects the widget configuration', (tester) async {
        await pumpCaptcha(
          tester,
          config: createConfig(
            language: CaptchaLanguage.en,
            badgePosition: DPNBadgePosition.topLeft,
            useInvisibleMode: true,
            useWebViewMode: false,
          ),
        );

        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
        final html = webView.platform.params.initialData?.data ?? '';

        expect(html, contains('"sitekey":"client-key"'));
        expect(html, contains('"hl":"en"'));
        expect(html, contains('"shieldPosition":"top-left"'));
        expect(html, contains('"invisible":true'));
        expect(html, contains('"webview":false'));
      });

      testWidgets('converts allowUserScaling true to "yes"', (tester) async {
        await pumpCaptcha(
          tester,
          config: createConfig(allowUserScaling: true),
        );
        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));

        expect(
          webView.platform.params.initialData?.data,
          contains('user-scalable=yes'),
        );
      });

      testWidgets('converts allowUserScaling false to "no"', (tester) async {
        await pumpCaptcha(
          tester,
          config: createConfig(),
        );
        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));

        expect(
          webView.platform.params.initialData?.data,
          contains('user-scalable=no'),
        );
      });

      testWidgets('renders the configured viewport scales', (tester) async {
        await pumpCaptcha(
          tester,
          config: createConfig(initialScale: 2.0, maximumScale: 3.5),
        );

        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
        final html = webView.platform.params.initialData?.data ?? '';

        expect(html, contains('initial-scale=2.0'));
        expect(html, contains('maximum-scale=3.5'));
      });
    });

    group('WebView configuration', () {
      Widget wrap(Widget child) => Directionality(
            textDirection: TextDirection.ltr,
            child: child,
          );

      testWidgets(
        'asserts invalid native viewport scales when the widget is mounted',
        (tester) async {
          await tester.pumpWidget(
            wrap(
              captchaWidget(
                config: const CaptchaConfig(
                  clientKey: 'client-key',
                  initialScale: 20.0,
                ),
              ),
            ),
          );

          expect(tester.takeException(), isA<AssertionError>());

          await tester.pumpWidget(const SizedBox.shrink());
          expect(tester.takeException(), isNull);
        },
      );

      for (final (description, argument, config, baseUrl) in [
        (
          'an empty client key',
          'clientKey',
          const CaptchaConfig(clientKey: ''),
          null,
        ),
        (
          'a blank client key',
          'clientKey',
          const CaptchaConfig(clientKey: ' \t\n'),
          null,
        ),
        (
          'an invalid native base URL',
          'baseUrl',
          const CaptchaConfig(clientKey: 'client-key'),
          'captcha.example',
        ),
      ]) {
        final throwsArgumentError = isA<ArgumentError>().having(
          (e) => e.name,
          'name',
          argument,
        );

        testWidgets(
          'rejects $description when the widget is mounted',
          (tester) async {
            await tester.pumpWidget(
              wrap(captchaWidget(config: config, baseUrl: baseUrl)),
            );

            expect(tester.takeException(), throwsArgumentError);
            expect(find.byType(InAppWebView), findsNothing);

            await tester.pumpWidget(const SizedBox.shrink());
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          'rejects $description when the widget is updated',
          (tester) async {
            await tester.pumpWidget(
              wrap(captchaWidget(config: createConfig())),
            );
            expect(find.byType(InAppWebView), findsOneWidget);

            await tester.pumpWidget(
              wrap(captchaWidget(config: config, baseUrl: baseUrl)),
            );

            expect(tester.takeException(), throwsArgumentError);
            expect(find.byType(InAppWebView), findsNothing);

            await tester.pumpWidget(const SizedBox.shrink());
            expect(tester.takeException(), isNull);
          },
        );
      }

      testWidgets(
        'detaches the previous controller when an update is rejected',
        (tester) async {
          final previous = CaptchaController();
          final replacement = CaptchaController();
          var previousCallbackCalls = 0;
          var replacementCallbackCalls = 0;
          addTearDown(previous.dispose);
          addTearDown(replacement.dispose);

          final webView = await pumpCaptcha(
            tester,
            config: createConfig(),
            controller: previous,
            onChallengeSolved: (_) => previousCallbackCalls++,
          );
          webView.emit(CaptchaEvent.captchaReady.name, []);
          expect(previous.isReady.value, isTrue);

          await tester.pumpWidget(
            wrap(
              captchaWidget(
                config: const CaptchaConfig(clientKey: ''),
                controller: replacement,
                onChallengeSolved: (_) => replacementCallbackCalls++,
              ),
            ),
          );
          expect(tester.takeException(), isA<ArgumentError>());
          expect(previous.isReady.value, isFalse);

          webView.emit(CaptchaEvent.challengeSolved.name, ['token']);
          expect(previousCallbackCalls, 0);
          expect(replacementCallbackCalls, 0);

          await tester.pumpWidget(const SizedBox.shrink());
          expect(tester.takeException(), isNull);
          expect(previous.isReady.value, isFalse);
          expect(replacement.isReady.value, isFalse);
        },
      );

      testWidgets(
        'uses about:blank when no base URL is provided',
        (tester) async {
          await pumpCaptcha(tester, config: createConfig());

          final webView =
              tester.widget<InAppWebView>(find.byType(InAppWebView));

          expect(webView.platform.params.initialData?.baseUrl, isNull);
        },
      );

      testWidgets('uses the configured base URL', (tester) async {
        await pumpCaptcha(
          tester,
          config: createConfig(),
          baseUrl: 'https://example.com',
        );

        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));

        expect(
          webView.platform.params.initialData?.baseUrl,
          WebUri('https://example.com'),
        );
      });

      testWidgets('uses the expected WebView settings', (tester) async {
        await pumpCaptcha(tester, config: createConfig());

        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
        final settings = webView.platform.params.initialSettings!;

        expect(settings.transparentBackground, isTrue);
        expect(settings.useShouldOverrideUrlLoading, isTrue);
        expect(settings.mediaPlaybackRequiresUserGesture, isFalse);
        expect(settings.allowsInlineMediaPlayback, isTrue);
      });

      testWidgets('denies every requested WebView permission', (tester) async {
        final webViewController =
            await pumpCaptcha(tester, config: createConfig());

        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
        final request = PermissionRequest(
          origin: WebUri('https://captcha.example'),
          resources: [PermissionResourceType.CAMERA],
        );
        final response = await webView.platform.params.onPermissionRequest!(
          InAppWebViewController.fromPlatform(platform: webViewController),
          request,
        );

        expect(response?.action, equals(PermissionResponseAction.DENY));
        expect(response?.resources, isEmpty);
      });

      testWidgets('blocks navigation by default', (tester) async {
        final webViewController =
            await pumpCaptcha(tester, config: createConfig());

        final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
        final policy = await webView.platform.params.shouldOverrideUrlLoading!(
          InAppWebViewController.fromPlatform(platform: webViewController),
          NavigationAction(
            request: URLRequest(url: WebUri('https://captcha.example')),
            isForMainFrame: true,
          ),
        );

        expect(policy, equals(NavigationActionPolicy.CANCEL));
      });

      testWidgets(
        'uses the navigation callback decision and URL',
        (tester) async {
          Uri? requestedUrl;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onNavigationRequest: (url) {
              requestedUrl = url;
              return false;
            },
          );

          final webView =
              tester.widget<InAppWebView>(find.byType(InAppWebView));
          final policy =
              await webView.platform.params.shouldOverrideUrlLoading!(
            InAppWebViewController.fromPlatform(platform: webViewController),
            NavigationAction(
              request: URLRequest(url: WebUri('https://captcha.example/path')),
              isForMainFrame: true,
            ),
          );

          expect(
            requestedUrl,
            equals(Uri.parse('https://captcha.example/path')),
          );
          expect(requestedUrl, isNot(isA<WebUri>()));
          expect(policy, equals(NavigationActionPolicy.CANCEL));
        },
      );

      testWidgets(
        'always allows subframe and initial document navigations',
        (tester) async {
          final requestedUrls = <Uri>[];
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            baseUrl: 'https://example.com',
            onNavigationRequest: (url) {
              requestedUrls.add(url);
              return false;
            },
          );

          final webView =
              tester.widget<InAppWebView>(find.byType(InAppWebView));
          final platformController =
              InAppWebViewController.fromPlatform(platform: webViewController);

          Future<NavigationActionPolicy?> navigate(
            String url, {
            required bool isForMainFrame,
          }) {
            return webView.platform.params.shouldOverrideUrlLoading!(
              platformController,
              NavigationAction(
                request: URLRequest(url: WebUri(url)),
                isForMainFrame: isForMainFrame,
              ),
            );
          }

          expect(
            await navigate('about:blank', isForMainFrame: true),
            equals(NavigationActionPolicy.ALLOW),
          );
          expect(
            await navigate('about:srcdoc', isForMainFrame: false),
            equals(NavigationActionPolicy.ALLOW),
          );
          expect(
            await navigate('https://example.com', isForMainFrame: true),
            equals(NavigationActionPolicy.ALLOW),
          );
          expect(
            await navigate('https://example.com/', isForMainFrame: true),
            equals(NavigationActionPolicy.ALLOW),
          );
          expect(
            await navigate(
              'https://smartcaptcha.cloud.yandex.ru/checkbox.html',
              isForMainFrame: false,
            ),
            equals(NavigationActionPolicy.ALLOW),
          );
          expect(requestedUrls, isEmpty);

          expect(
            await navigate('https://example.com/other', isForMainFrame: true),
            equals(NavigationActionPolicy.CANCEL),
          );
          expect(
            requestedUrls,
            equals([Uri.parse('https://example.com/other')]),
          );
        },
      );
    });

    group('event wiring', () {
      testWidgets('shows the loading indicator until captchaReady fires',
          (tester) async {
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          loadingIndicator: const Text('Loading'),
        );

        expect(find.text('Loading'), findsOneWidget);

        webViewController.emit(CaptchaEvent.captchaReady.name);
        await tester.pump();

        expect(find.text('Loading'), findsNothing);
      });

      testWidgets(
        'shows the loading indicator again when the WebView is recreated',
        (tester) async {
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            loadingIndicator: const Text('Loading'),
          );
          webViewController.emit(CaptchaEvent.captchaReady.name);
          await tester.pump();

          expect(find.text('Loading'), findsNothing);

          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: captchaWidget(
                config: createConfig(),
                loadingIndicator: const Text('Loading'),
              ),
            ),
          );
          await tester.pump();

          expect(find.text('Loading'), findsOneWidget);
        },
      );

      testWidgets('calls onCaptchaReady when captchaReady fires',
          (tester) async {
        var calls = 0;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onCaptchaReady: () => calls++,
        );

        webViewController.emit(CaptchaEvent.captchaReady.name);

        expect(calls, equals(1));
      });

      testWidgets(
          'keeps the loading indicator hidden after repeated ready events',
          (tester) async {
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          loadingIndicator: const Text('Loading'),
        );

        webViewController.emit(CaptchaEvent.captchaReady.name);
        await tester.pump();
        webViewController.emit(CaptchaEvent.captchaReady.name);
        await tester.pump();

        expect(find.text('Loading'), findsNothing);
      });

      testWidgets('calls onChallengeShown when challengeShown fires',
          (tester) async {
        var calls = 0;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onChallengeShown: () => calls++,
        );

        webViewController.emit(CaptchaEvent.challengeShown.name);

        expect(calls, equals(1));
      });

      testWidgets('calls onChallengeHidden when challengeHidden fires',
          (tester) async {
        var calls = 0;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onChallengeHidden: () => calls++,
        );

        webViewController.emit(CaptchaEvent.challengeHidden.name);

        expect(calls, equals(1));
      });

      testWidgets('calls onTokenExpired when tokenExpired fires',
          (tester) async {
        var calls = 0;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onTokenExpired: () => calls++,
        );

        webViewController.emit(CaptchaEvent.tokenExpired.name);

        expect(calls, equals(1));
      });

      testWidgets('calls onNetworkError when networkError fires',
          (tester) async {
        var calls = 0;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onNetworkError: () => calls++,
        );

        webViewController.emit(CaptchaEvent.networkError.name);

        expect(calls, equals(1));
      });

      testWidgets('calls onJavaScriptError when javaScriptError fires',
          (tester) async {
        var calls = 0;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onJavaScriptError: () => calls++,
        );

        webViewController.emit(CaptchaEvent.javaScriptError.name);

        expect(calls, equals(1));
      });

      testWidgets('ignores optional event callbacks when they are omitted',
          (tester) async {
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
        );

        webViewController.emit(CaptchaEvent.challengeShown.name);
        webViewController.emit(CaptchaEvent.challengeHidden.name);
        webViewController.emit(CaptchaEvent.tokenExpired.name);
        webViewController.emit(CaptchaEvent.networkError.name);
        webViewController.emit(CaptchaEvent.javaScriptError.name);

        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'calls onChallengeSolved with the token from challengeSolved',
        (tester) async {
          String? receivedToken;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeSolved: (token) => receivedToken = token,
          );

          webViewController
              .emit(CaptchaEvent.challengeSolved.name, ['a-token']);

          expect(receivedToken, equals('a-token'));
        },
      );

      testWidgets(
        'calls onChallengeSolved with null when the token is the string "null"',
        (tester) async {
          String? receivedToken = 'not-null';
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeSolved: (token) => receivedToken = token,
          );

          webViewController.emit(CaptchaEvent.challengeSolved.name, ['null']);

          expect(receivedToken, isNull);
        },
      );

      testWidgets('calls onChallengeSolved with null when no token is passed',
          (tester) async {
        String? receivedToken = 'not-null';
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onChallengeSolved: (token) => receivedToken = token,
        );

        webViewController.emit(CaptchaEvent.challengeSolved.name, []);

        expect(receivedToken, isNull);
      });

      testWidgets('stringifies a non-string challenge token', (tester) async {
        String? receivedToken;
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          onChallengeSolved: (token) => receivedToken = token,
        );

        webViewController.emit(CaptchaEvent.challengeSolved.name, [42]);

        expect(receivedToken, equals('42'));
      });
    });

    group('rendering', () {
      testWidgets(
        'does not render a background when no color is configured',
        (tester) async {
          await pumpCaptcha(tester, config: createConfig());

          expect(find.byType(ColoredBox), findsNothing);
        },
      );

      testWidgets(
        'renders the configured background color',
        (tester) async {
          const backgroundColor = Color(0xFFF44336);
          await pumpCaptcha(
            tester,
            config: createConfig(),
            backgroundColor: backgroundColor,
          );

          final coloredBox = tester.widget<ColoredBox>(find.byType(ColoredBox));
          expect(coloredBox.color, equals(backgroundColor));
        },
      );

      testWidgets(
        'does not render a loading indicator when none is provided',
        (tester) async {
          await pumpCaptcha(tester, config: createConfig());

          expect(find.text('Loading'), findsNothing);
        },
      );
    });
  });
}
