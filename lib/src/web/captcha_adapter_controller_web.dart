import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart';

import '../captcha_config.dart';
import '../captcha_event.dart';
import '../captcha_javascript_error.dart';
import '../captcha_platform_controller.dart';
import 'captcha_adapter_web.dart';
import 'captcha_script_loader_web.dart';

final class CaptchaAdapterController implements CaptchaPlatformController {
  // Mirrors the script's default height of a visible widget.
  static const _visibleHeight = 118.0;

  static const _styleId = 'package-ysc-spinner-hider';
  static var _styleUsers = 0;
  static var _cCount = 0;

  final _containerId = 'package-ysc-container-${_cCount++}';

  final CaptchaConfig config;
  final CaptchaAdapterCallbacks callbacks;

  JSNumber? _widgetId;
  HTMLDivElement? _container;
  ResizeObserver? _resizeObserver;
  Completer<void>? _containerConnected;

  bool _isDisposed = false;
  bool _domReady = false;

  final _isReady = ValueNotifier<bool>(false);
  final _contentHeight = ValueNotifier<double>(_visibleHeight);

  @override
  ValueListenable<bool> get isReady => _isReady;
  ValueListenable<double> get contentHeight => _contentHeight;

  /// Creates the controller and, in the invisible mode, starts rendering
  /// SmartCaptcha right away.
  ///
  /// An invisible widget has no on-page UI of its own, so it is rendered
  /// into a hidden container attached to the document body rather than
  /// into a platform view host. This way, it doesn't depend on whether
  /// or when Flutter paints the widget (e.g., while it's off-screen).
  CaptchaAdapterController({
    required this.config,
    required this.callbacks,
    String? baseUrl,
  }) {
    if (!config.useInvisibleMode) return;

    final container = document.createElement('div') as HTMLDivElement
      ..id = _containerId
      ..style.position = 'fixed'
      ..style.top = '0'
      ..style.left = '0'
      ..style.width = '0'
      ..style.height = '0'
      ..style.overflow = 'hidden';
    document.body!.appendChild(container);
    _container = container;

    _initialize();
  }

  /// Renders the visible SmartCaptcha widget into a dedicated child of [host].
  ///
  /// The child is left unstyled so the script fully owns its size,
  /// which is then observed and exposed through [contentHeight].
  ///
  /// If called again with a different [host] (e.g., when the platform
  /// view element is recreated while this controller survives), the
  /// already-rendered SmartCaptcha container is moved into the new
  /// host instead of being re-rendered from scratch.
  void attachContainer(HTMLDivElement host) {
    if (_isDisposed || config.useInvisibleMode) return;

    host
      ..style.width = '100%'
      ..style.height = '100%';

    final container = _container;
    if (container != null) {
      host.appendChild(container);
      return;
    }

    final newContainer = document.createElement('div') as HTMLDivElement
      ..id = _containerId;
    host.appendChild(newContainer);
    _observeHeight(newContainer);
    _container = newContainer;

    _initialize();
  }

  /// Follows the size of [container] to update [contentHeight] and detect
  /// when the container gets attached to the document.
  ///
  /// A detached container has no size, so attaching it to the rendered
  /// document is reported as a resize.
  void _observeHeight(HTMLDivElement container) {
    _resizeObserver = ResizeObserver(
      ((JSArray<ResizeObserverEntry> entries, ResizeObserver _) {
        if (_isDisposed) return;
        if (container.isConnected) _completeContainerConnected();

        final sizes = entries.toDart.lastOrNull?.borderBoxSize.toDart;
        if (sizes == null || sizes.isEmpty) return;

        final height = sizes.first.blockSize;
        if (height > 0) _contentHeight.value = height;
      }).toJS,
    )..observe(container, ResizeObserverOptions(box: 'border-box'));
  }

  Future<void> _initialize() async {
    try {
      await _setupDom();
    } catch (_) {
      if (!_isDisposed) callbacks.onNetworkError?.call();
      return _cleanupDom();
    }
    if (_isDisposed) return _cleanupDom();

    await _waitUntilContainerConnected();
    if (_isDisposed) return _cleanupDom();

    final captcha = smartCaptcha;
    if (captcha == null || _container == null) {
      callbacks.onNetworkError?.call();
      return _cleanupDom();
    }

    try {
      final options = SmartCaptchaOptions(
        sitekey: config.clientKey,
        test: config.alwaysShowChallenge,
        invisible: config.useInvisibleMode,
        shieldPosition: config.badgePosition.id,
        hideShield: config.hideBadge,
        webview: false,
        callback: _onChallengeSolved.toJS,
      );
      if (config.language case final language?) options.hl = language.name;

      _widgetId = captcha.render(_containerId, options);

      for (final event in CaptchaEvent.values.where((e) => e.subscribable)) {
        captcha.subscribe(
          _widgetId!,
          event.id,
          (([JSObject? payload]) => _handleEvent(event, payload)).toJS,
        );
      }
    } catch (error) {
      callbacks.onJavaScriptError?.call(
        CaptchaJavaScriptError(message: error.toString()),
      );
      _destroyJSWidget();
      return _cleanupDom();
    }

    _isReady.value = true;
    callbacks.onCaptchaReady?.call();
  }

  void _onChallengeSolved(JSString? token) {
    if (_isDisposed) return;
    final value = token?.toDart;
    callbacks.onChallengeSolved(value?.isEmpty == true ? null : value);
  }

  void _handleEvent(CaptchaEvent event, [JSObject? payload]) {
    if (_isDisposed) return;

    switch (event) {
      case CaptchaEvent.captchaReady:
        break;
      case CaptchaEvent.challengeShown:
        callbacks.onChallengeShown?.call();
      case CaptchaEvent.challengeHidden:
        callbacks.onChallengeHidden?.call();
      case CaptchaEvent.challengeSolved:
        break;
      case CaptchaEvent.tokenExpired:
        callbacks.onTokenExpired?.call();
      case CaptchaEvent.networkError:
        callbacks.onNetworkError?.call();
      case CaptchaEvent.javaScriptError:
        final details =
            payload == null ? null : SmartCaptchaJavaScriptError(payload);
        callbacks.onJavaScriptError?.call(
          CaptchaJavaScriptError(
            filename: details?.filename,
            message: details?.message,
            column: details?.col,
            line: details?.line,
          ),
        );
    }
  }

  /// Completes once the container is attached to the document,
  /// as reported by the observer set up in [_observeHeight],
  /// or once this controller is disposed.
  Future<void> _waitUntilContainerConnected() {
    if (_isDisposed || _container?.isConnected != false) {
      return Future<void>.value();
    }
    return (_containerConnected ??= Completer<void>()).future;
  }

  void _completeContainerConnected() {
    final connected = _containerConnected;
    _containerConnected = null;
    connected?.complete();
  }

  Future<void> _setupDom() async {
    await ensureCaptchaObject();
    _domReady = true;
    _styleUsers++;

    if (document.getElementById(_styleId) == null) {
      final styleElement = document.createElement('style')
        ..id = _styleId
        ..textContent = '''
.SmartCaptcha-Spin {
  display: none !important;
}''';
      document.head!.appendChild(styleElement);
    }
  }

  void _cleanupDom() {
    if (!_domReady) return;
    _domReady = false;

    if (--_styleUsers == 0) {
      document.getElementById(_styleId)?.remove();
    }
  }

  void _destroyJSWidget() {
    final widgetId = _widgetId;
    _widgetId = null;
    if (widgetId == null) return;

    try {
      smartCaptcha?.destroy(widgetId);
    } catch (_) {
      // A failing destroy must not break cleanup.
    }
  }

  void _callWidgetMethod(void Function(SmartCaptcha, JSNumber) method) {
    if (_isDisposed || _widgetId == null || !_isReady.value) return;
    final captcha = smartCaptcha;
    if (captcha == null) return;

    try {
      method(captcha, _widgetId!);
    } catch (error) {
      callbacks.onJavaScriptError?.call(
        CaptchaJavaScriptError(message: error.toString()),
      );
    }
  }

  @override
  Future<void> execute() async {
    _callWidgetMethod((captcha, id) => captcha.execute(id));
  }

  @override
  Future<void> reset() async {
    _callWidgetMethod((captcha, id) => captcha.reset(id));
  }

  @override
  Future<void> destroy() async {
    _callWidgetMethod((captcha, id) => captcha.destroy(id));
    if (_isDisposed || !_isReady.value) return;
    _widgetId = null;
    _isReady.value = false;
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;

    _resizeObserver?.disconnect();
    _resizeObserver = null;
    _completeContainerConnected();

    _destroyJSWidget();
    if (config.useInvisibleMode) _container?.remove();
    _contentHeight.dispose();
    _isReady.dispose();
    _cleanupDom();
  }
}
