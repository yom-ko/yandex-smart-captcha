import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../captcha_config.dart';
import '../captcha_event.dart';
import '../captcha_javascript_error.dart';
import '../captcha_platform_controller.dart';
import 'captcha_adapter.dart';
import 'utils.dart';

final class CaptchaAdapterController implements CaptchaPlatformController {
  final CaptchaConfig config;
  final CaptchaAdapterCallbacks callbacks;
  final String? baseUrl;

  final SmartCaptcha _smartCaptcha;
  InAppWebViewController? _webViewController;
  late final InAppWebViewInitialData initialData;

  bool _isDisposed = false;

  final _isReady = ValueNotifier<bool>(false);
  final _isLoaded = ValueNotifier<bool>(false);
  final _webViewGeneration = ValueNotifier<int>(0);

  @override
  ValueListenable<bool> get isReady => _isReady;
  ValueListenable<bool> get isLoaded => _isLoaded;
  ValueListenable<int> get webViewGeneration => _webViewGeneration;

  CaptchaAdapterController({
    required this.config,
    required this.callbacks,
    required this.baseUrl,
  }) : _smartCaptcha = SmartCaptcha(config) {
    initialData = InAppWebViewInitialData(
      data: _smartCaptcha.htmlData,
      baseUrl: switch (baseUrl) {
        null => null,
        final url when isValidBaseUrl(url) => WebUri(url),
        final url => throw ArgumentError.value(
            url,
            'baseUrl',
            'Must be an absolute HTTP(S) URL with a host',
          ),
      },
    );
  }

  void attachWebViewController(InAppWebViewController controller) {
    if (_isDisposed) return;
    _webViewController = controller;

    _isReady.value = false;
    _isLoaded.value = false;

    final generation = _webViewGeneration.value;
    for (final event in CaptchaEvent.values) {
      _webViewController!.addJavaScriptHandler(
        handlerName: event.name,
        callback: (args) {
          if (generation != _webViewGeneration.value) return;
          if (args.firstOrNull != _smartCaptcha.bridgeNonce) return;
          _handleEvent(event, args.sublist(1));
        },
      );
    }
  }

  void recoverWebView(int generation) {
    if (_isDisposed || generation != _webViewGeneration.value) return;
    _webViewController = null;

    _isReady.value = false;
    _isLoaded.value = false;
    _webViewGeneration.value++;
  }

  void _handleEvent(CaptchaEvent event, List<dynamic> args) {
    if (_isDisposed) return;

    switch (event) {
      case CaptchaEvent.captchaReady:
        _isReady.value = true;
        _isLoaded.value = true;
        callbacks.onCaptchaReady?.call();
      case CaptchaEvent.challengeShown:
        callbacks.onChallengeShown?.call();
      case CaptchaEvent.challengeHidden:
        callbacks.onChallengeHidden?.call();
      case CaptchaEvent.challengeSolved:
        var token = args.firstOrNull?.toString();
        token = token == 'null' || token?.isEmpty == true ? null : token;
        callbacks.onChallengeSolved(token);
      case CaptchaEvent.tokenExpired:
        callbacks.onTokenExpired?.call();
      case CaptchaEvent.networkError:
        _isLoaded.value = true;
        callbacks.onNetworkError?.call();
      case CaptchaEvent.javaScriptError:
        _isLoaded.value = true;
        final payload = args.firstOrNull;
        final details = payload is Map ? payload : const {};
        callbacks.onJavaScriptError?.call(
          CaptchaJavaScriptError(
            filename: switch (details['filename']) {
              String value => value,
              _ => null,
            },
            message: switch (details['message']) {
              String value => value,
              _ => null,
            },
            column: errorPosition(details['col']),
            line: errorPosition(details['line']),
          ),
        );
    }
  }

  NavigationActionPolicy decideNavigation(NavigationAction action) {
    if (!action.isForMainFrame) return NavigationActionPolicy.ALLOW;

    final url = action.request.url;
    if (url == null || isInitialDocument(url.toString(), initialData.baseUrl)) {
      return NavigationActionPolicy.ALLOW;
    }

    if (!url.isValidUri) return NavigationActionPolicy.CANCEL;

    final isAllowed =
        callbacks.onNavigationRequest?.call(url.uriValue) ?? false;
    if (!isAllowed) return NavigationActionPolicy.CANCEL;

    if (!_isDisposed) _isReady.value = false;
    return NavigationActionPolicy.ALLOW;
  }

  Future<void> _callWidgetMethod(String method) async {
    final webViewController = _webViewController;
    if (_isDisposed || webViewController == null || !isReady.value) return;
    try {
      await webViewController.evaluateJavascript(
        source: _smartCaptcha.callWidgetMethod(method),
      );
    } catch (error) {
      if (_isDisposed) return;
      callbacks.onJavaScriptError?.call(
        CaptchaJavaScriptError(message: error.toString()),
      );
    }
  }

  @override
  Future<void> execute() async {
    return _callWidgetMethod('execute');
  }

  @override
  Future<void> reset() async {
    return _callWidgetMethod('reset');
  }

  @override
  Future<void> destroy() async {
    if (_isDisposed || !_isReady.value) return;
    final pending = _callWidgetMethod('destroy');
    _isReady.value = false;
    return pending;
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;

    _webViewController = null;
    _webViewGeneration.dispose();
    _isLoaded.dispose();
    _isReady.dispose();
  }
}
