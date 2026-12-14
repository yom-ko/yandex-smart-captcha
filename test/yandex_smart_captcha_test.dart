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
    DpnBadgePosition badgePosition = DpnBadgePosition.bottomRight,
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
    void Function(CaptchaJavaScriptError error)? onJavaScriptError,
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

  PlatformInAppWebViewControllerFake webViewControllerOf(WidgetTester tester) {
    final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
    return (webView.platform as PlatformInAppWebViewWidgetFake).controller;
  }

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
    void Function(CaptchaJavaScriptError error)? onJavaScriptError,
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

    return webViewControllerOf(tester);
  }

  Matcher callsWidgetMethod(String method) =>
      contains('window.smartCaptcha.$method(window.$widgetIdProp);');

  group('$CaptchaController', () {
    test('does nothing before it is attached to a WebView', () async {
      final captchaController = CaptchaController();
      addTearDown(captchaController.dispose);

      await expectLater(captchaController.execute(), completes);
      await expectLater(captchaController.reset(), completes);
      await expectLater(captchaController.destroy(), completes);
      expect(captchaController.reload, returnsNormally);
      expect(captchaController.isReady.value, isFalse);
    });

    testWidgets(
      'reload reloads SmartCaptcha after a network error',
      (tester) async {
        var readyCalls = 0;
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);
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

        final newWebViewController = webViewControllerOf(tester);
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
      },
    );

    testWidgets('reload restores SmartCaptcha after destroy', (tester) async {
      final captchaController = CaptchaController();
      addTearDown(captchaController.dispose);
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
      webViewControllerOf(tester).emit(CaptchaEvent.captchaReady.name);

      expect(captchaController.isReady.value, isTrue);
    });

    testWidgets(
      'reload has no effect after the widget is removed',
      (tester) async {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);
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
      },
    );

    testWidgets(
      'runs SmartCaptcha execute, reset, and destroy methods',
      (tester) async {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );

        await tester.pump();
        webViewController.emit(CaptchaEvent.captchaReady.name);

        await captchaController.execute();
        await captchaController.reset();
        await captchaController.destroy();

        expect(
          webViewController.evaluatedJavascriptSources,
          equals([
            callsWidgetMethod('execute'),
            callsWidgetMethod('reset'),
            callsWidgetMethod('destroy'),
          ]),
        );
      },
    );

    testWidgets(
      'hands the ready WebView over to a replacement controller',
      (tester) async {
        final oldController = CaptchaController();
        addTearDown(oldController.dispose);
        final newController = CaptchaController();
        addTearDown(newController.dispose);

        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: oldController,
        );
        await tester.pump();

        webViewController.emit(CaptchaEvent.captchaReady.name);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: captchaWidget(
              config: createConfig(),
              controller: newController,
            ),
          ),
        );
        await tester.pump();

        expect(webViewControllerOf(tester), same(webViewController));
        expect(oldController.isReady.value, isFalse);
        expect(newController.isReady.value, isTrue);

        await oldController.execute();
        expect(webViewController.evaluatedJavascriptSources, isEmpty);

        await newController.execute();
        expect(
          webViewController.evaluatedJavascriptSources,
          equals([callsWidgetMethod('execute')]),
        );
      },
    );

    testWidgets(
      'updates callbacks when widget properties change',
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
      },
    );

    testWidgets(
      'recreates the adapter when configuration or base URL changes',
      (tester) async {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);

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
        final replacementHtml =
            replacementWebView.platform.params.initialData?.data ?? '';
        final replacementWebViewController = webViewControllerOf(tester);

        expect(
          replacementWebViewController,
          isNot(same(oldWebViewController)),
        );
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
      'does not run methods after the widget is removed',
      (tester) async {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);
        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();

        webViewController.emit(CaptchaEvent.captchaReady.name);
        expect(captchaController.isReady.value, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await captchaController.execute();
        await captchaController.reset();
        await captchaController.destroy();

        expect(webViewController.evaluatedJavascriptSources, isEmpty);
      },
    );

    group('isReady', () {
      test('is false before it is attached to a WebView', () {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);

        expect(captchaController.isReady.value, isFalse);
      });

      testWidgets(
        'becomes true when SmartCaptcha is ready',
        (tester) async {
          final captchaController = CaptchaController();
          addTearDown(captchaController.dispose);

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
        },
      );

      testWidgets('becomes false when the widget is destroyed', (tester) async {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);

        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();

        webViewController.emit(CaptchaEvent.captchaReady.name);

        await captchaController.destroy();

        expect(captchaController.isReady.value, isFalse);
      });

      testWidgets('becomes false when the widget is disposed', (tester) async {
        final captchaController = CaptchaController();
        addTearDown(captchaController.dispose);

        final webViewController = await pumpCaptcha(
          tester,
          config: createConfig(),
          controller: captchaController,
        );
        await tester.pump();

        webViewController.emit(CaptchaEvent.captchaReady.name);

        await tester.pumpWidget(const SizedBox.shrink());

        expect(captchaController.isReady.value, isFalse);
      });

      testWidgets(
        'stays false until the recreated adapter is ready',
        (tester) async {
          final captchaController = CaptchaController();
          addTearDown(captchaController.dispose);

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

          webViewControllerOf(tester).emit(CaptchaEvent.captchaReady.name);

          expect(captchaController.isReady.value, isTrue);
        },
      );

      testWidgets(
        'recovers after the WebView content process is lost',
        (tester) async {
          var readyCalls = 0;
          final captchaController = CaptchaController();
          addTearDown(captchaController.dispose);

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

          final replacementWebViewController = webViewControllerOf(tester);

          replacementWebViewController.emit(CaptchaEvent.captchaReady.name);

          expect(readyCalls, 2);
          expect(captchaController.isReady.value, isTrue);

          await captchaController.execute();
          expect(
            replacementWebViewController.evaluatedJavascriptSources,
            equals([callsWidgetMethod('execute')]),
          );
        },
      );

      testWidgets(
        'is not updated after the controller is disposed',
        (tester) async {
          final captchaController = CaptchaController();
          addTearDown(captchaController.dispose);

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
        },
      );

      group('with a listener outside the SmartCaptcha subtree', () {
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
          webViewControllerOf(tester).emit(CaptchaEvent.captchaReady.name);
          await tester.pump();
        }

        testWidgets('rebuilds when SmartCaptcha becomes ready', (tester) async {
          final captchaController = CaptchaController();
          addTearDown(captchaController.dispose);
          await tester.pumpWidget(readyListenerApp(captchaController));
          await tester.pump();

          expect(find.text('ready=false'), findsOneWidget);

          await emitReady(tester);

          expect(find.text('ready=true'), findsOneWidget);
        });

        testWidgets(
          'is notified without errors when the widget is removed',
          (tester) async {
            final captchaController = CaptchaController();
            addTearDown(captchaController.dispose);

            await tester.pumpWidget(readyListenerApp(captchaController));
            await tester.pump();

            await emitReady(tester);

            await tester.pumpWidget(
              readyListenerApp(
                captchaController,
                showCaptcha: false,
              ),
            );

            expect(tester.takeException(), isNull);
            expect(captchaController.isReady.value, isFalse);

            await tester.pump();

            expect(find.text('ready=false'), findsOneWidget);
          },
        );

        testWidgets(
          'is notified without errors when the adapter is recreated',
          (tester) async {
            final captchaController = CaptchaController();
            addTearDown(captchaController.dispose);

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
          },
        );

        testWidgets(
          'is notified without errors when the controller is replaced',
          (tester) async {
            final oldController = CaptchaController();
            addTearDown(oldController.dispose);
            final newController = CaptchaController();
            addTearDown(newController.dispose);

            await tester.pumpWidget(readyListenerApp(oldController));
            await tester.pump();

            await emitReady(tester);

            await tester.pumpWidget(readyListenerApp(newController));
            await tester.pump();

            expect(tester.takeException(), isNull);
            expect(newController.isReady.value, isTrue);
            expect(oldController.isReady.value, isFalse);
            expect(find.text('ready=true'), findsOneWidget);
          },
        );
      });
    });
  });

  group('$YandexSmartCaptcha', () {
    testWidgets('passes the configuration to the WebView HTML', (tester) async {
      await pumpCaptcha(
        tester,
        config: createConfig(
          language: CaptchaLanguage.en,
          badgePosition: DpnBadgePosition.topLeft,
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

    group('WebView configuration', () {
      Widget wrap(Widget child) => Directionality(
            textDirection: TextDirection.ltr,
            child: child,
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
          webView.emit(CaptchaEvent.captchaReady.name);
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
        expect(settings.allowContentAccess, isFalse);
        expect(settings.allowFileAccess, isFalse);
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

          expect(requestedUrl, isNot(isA<WebUri>()));
          expect(
            requestedUrl,
            equals(Uri.parse('https://captcha.example/path')),
          );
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
      testWidgets(
        'shows the loading indicator until captchaReady fires',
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
        },
      );

      testWidgets(
        'keeps the loading indicator hidden across rebuilds and shows it '
        'again when the adapter is recreated',
        (tester) async {
          Widget build(CaptchaLanguage language) => Directionality(
                textDirection: TextDirection.ltr,
                child: captchaWidget(
                  config: createConfig(language: language),
                  loadingIndicator: const Text('Loading'),
                ),
              );

          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(language: CaptchaLanguage.ru),
            loadingIndicator: const Text('Loading'),
          );

          webViewController.emit(CaptchaEvent.captchaReady.name);

          await tester.pump();
          expect(find.text('Loading'), findsNothing);

          await tester.pumpWidget(build(CaptchaLanguage.ru));
          await tester.pump();

          expect(webViewControllerOf(tester), same(webViewController));
          expect(find.text('Loading'), findsNothing);

          await tester.pumpWidget(build(CaptchaLanguage.en));
          await tester.pump();

          expect(webViewControllerOf(tester), isNot(same(webViewController)));
          expect(find.text('Loading'), findsOneWidget);
        },
      );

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
        },
      );

      testWidgets(
        'calls onCaptchaReady when captchaReady fires',
        (tester) async {
          var calls = 0;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onCaptchaReady: () => calls++,
          );

          webViewController.emit(CaptchaEvent.captchaReady.name);

          expect(calls, equals(1));
        },
      );

      testWidgets(
        'calls onChallengeShown when challengeShown fires',
        (tester) async {
          var calls = 0;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeShown: () => calls++,
          );

          webViewController.emit(CaptchaEvent.challengeShown.name);

          expect(calls, equals(1));
        },
      );

      testWidgets(
        'calls onChallengeHidden when challengeHidden fires',
        (tester) async {
          var calls = 0;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeHidden: () => calls++,
          );

          webViewController.emit(CaptchaEvent.challengeHidden.name);

          expect(calls, equals(1));
        },
      );

      testWidgets(
        'calls onTokenExpired when tokenExpired fires',
        (tester) async {
          var calls = 0;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onTokenExpired: () => calls++,
          );

          webViewController.emit(CaptchaEvent.tokenExpired.name);

          expect(calls, equals(1));
        },
      );

      testWidgets(
        'calls onNetworkError when networkError fires',
        (tester) async {
          var calls = 0;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onNetworkError: () => calls++,
          );

          webViewController.emit(CaptchaEvent.networkError.name);

          expect(calls, equals(1));
        },
      );

      testWidgets(
        'calls onJavaScriptError when javaScriptError fires',
        (tester) async {
          CaptchaJavaScriptError? receivedError;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onJavaScriptError: (error) => receivedError = error,
          );

          webViewController.emit(CaptchaEvent.javaScriptError.name, [
            {
              'filename': 'captcha.js',
              'message': 'failed',
              'col': 7,
              'line': 42
            },
          ]);

          expect(receivedError?.filename, equals('captcha.js'));
          expect(receivedError?.message, equals('failed'));
          expect(receivedError?.column, equals(7));
          expect(receivedError?.line, equals(42));
        },
      );

      testWidgets(
        'ignores optional event callbacks when they are omitted',
        (tester) async {
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
          );

          webViewController.emit(CaptchaEvent.captchaReady.name);
          webViewController.emit(CaptchaEvent.challengeShown.name);
          webViewController.emit(CaptchaEvent.challengeHidden.name);
          webViewController.emit(CaptchaEvent.tokenExpired.name);
          webViewController.emit(CaptchaEvent.networkError.name);
          webViewController.emit(CaptchaEvent.javaScriptError.name);

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'calls onChallengeSolved with the token from challengeSolved',
        (tester) async {
          String? receivedToken;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeSolved: (token) => receivedToken = token,
          );

          webViewController.emit(
            CaptchaEvent.challengeSolved.name,
            ['a-token'],
          );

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

      testWidgets(
        'calls onChallengeSolved with null when the token is empty',
        (tester) async {
          String? receivedToken = 'not-null';
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeSolved: (token) => receivedToken = token,
          );

          webViewController.emit(CaptchaEvent.challengeSolved.name, ['']);

          expect(receivedToken, isNull);
        },
      );

      testWidgets(
        'calls onChallengeSolved with null when no token is passed',
        (tester) async {
          String? receivedToken = 'not-null';
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeSolved: (token) => receivedToken = token,
          );

          webViewController.emit(CaptchaEvent.challengeSolved.name, []);

          expect(receivedToken, isNull);
        },
      );

      testWidgets(
        'stringifies a non-string challenge token',
        (tester) async {
          String? receivedToken;
          final webViewController = await pumpCaptcha(
            tester,
            config: createConfig(),
            onChallengeSolved: (token) => receivedToken = token,
          );

          webViewController.emit(CaptchaEvent.challengeSolved.name, [42]);

          expect(receivedToken, equals('42'));
        },
      );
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
    });
  });
}
