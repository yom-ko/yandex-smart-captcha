import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'captcha_config.dart';
import 'captcha_javascript_error.dart';
import 'captcha_platform_controller.dart';
import 'native/captcha_adapter_controller.dart'
    if (dart.library.js_interop) 'web/captcha_adapter_controller_web.dart';
import 'native/captcha_adapter_widget.dart'
    if (dart.library.js_interop) 'web/captcha_adapter_widget_web.dart';

/// A controller for [YandexSmartCaptcha].
///
/// Provides programmatic control over the SmartCaptcha JavaScript widget
/// by exposing its imperative methods.
final class CaptchaController {
  CaptchaPlatformController? _platformController;
  VoidCallback? _reload;
  bool _isDisposed = false;
  bool _isSyncScheduled = false;

  final _isReady = ValueNotifier<bool>(false);

  /// Indicates whether the SmartCaptcha widget is ready for interaction.
  ///
  /// Becomes `true` when [YandexSmartCaptcha.onCaptchaReady] is invoked.
  /// Is `false` before the controller is attached to a widget, after [destroy]
  /// is called, while SmartCaptcha is reloaded by [reload], and once the widget
  /// is disposed or recreated. On native platforms, it also becomes `false` while
  /// SmartCaptcha is reloaded after the WebView's web content process is lost.
  ValueListenable<bool> get isReady => _isReady;

  /// Creates a controller for [YandexSmartCaptcha].
  CaptchaController();

  /// Starts user validation in invisible mode.
  ///
  /// This method should be called after [YandexSmartCaptcha.onCaptchaReady] has been invoked.
  ///
  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#execute
  Future<void> execute() async {
    await _platformController?.execute();
  }

  /// Resets the SmartCaptcha widget to its initial state.
  ///
  /// This method should be called after [YandexSmartCaptcha.onCaptchaReady] has been invoked.
  ///
  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#reset
  Future<void> reset() async {
    await _platformController?.reset();
  }

  /// Removes the SmartCaptcha widget and its associated event listeners.
  ///
  /// This method should be called after [YandexSmartCaptcha.onCaptchaReady] has been invoked.
  /// Calling [execute] or otherwise interacting with the controller after calling this method
  /// will have no effect until [reload] is called.
  ///
  /// See https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#destroy
  Future<void> destroy() async {
    await _platformController?.destroy();
  }

  /// Reloads SmartCaptcha from scratch in its initial state.
  ///
  /// Use it to retry after [YandexSmartCaptcha.onNetworkError] or
  /// [YandexSmartCaptcha.onJavaScriptError], or to restore SmartCaptcha after
  /// [destroy]. The current SmartCaptcha widget is discarded together with its
  /// state, and the script is loaded again if it isn't available yet.
  ///
  /// [isReady] stays `false` until [YandexSmartCaptcha.onCaptchaReady] is
  /// invoked again. Has no effect when the controller is not attached.
  void reload() {
    _reload?.call();
  }

  /// Releases the resources held by this controller.
  ///
  /// Call it when the controller is no longer needed, after the
  /// [YandexSmartCaptcha] it is attached to has been removed from the tree.
  /// The controller must not be used after this call.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;

    _platformController?.isReady.removeListener(_syncReady);
    _platformController = null;
    _reload = null;
    _isReady.dispose();
  }

  void _attach(CaptchaPlatformController controller, VoidCallback reload) {
    _platformController?.isReady.removeListener(_syncReady);
    _platformController = controller;
    _reload = reload;
    controller.isReady.addListener(_syncReady);
    _syncReady();
  }

  void _detach(CaptchaPlatformController controller) {
    if (identical(_platformController, controller)) {
      controller.isReady.removeListener(_syncReady);
      _platformController = null;
      _reload = null;
      _syncReady();
    }
  }

  void _syncReady() {
    if (_isDisposed) return;

    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _isReady.value = _platformController?.isReady.value ?? false;
      return;
    }

    if (_isSyncScheduled) return;
    _isSyncScheduled = true;
    binding.addPostFrameCallback((_) {
      _isSyncScheduled = false;
      _syncReady();
    });
  }
}

/// A Flutter widget that configures and displays Yandex SmartCaptcha.
///
/// On Android and iOS, it hosts SmartCaptcha in a native WebView. On the web,
/// it renders SmartCaptcha into a browser DOM element at this widget's location
/// and sizes itself to the height reported by the underlying HTML element.
/// In invisible mode on the web, it takes no space and SmartCaptcha is loaded
/// as soon as the widget is mounted, even if the widget is off-screen.
/// The challenge UI / overlay are fully controlled by Yandex.
class YandexSmartCaptcha extends StatefulWidget {
  /// The configuration for this SmartCaptcha instance.
  final CaptchaConfig config;

  /// Called when the user successfully solves a challenge.
  ///
  /// Provides the verification token. A token extraction failure
  /// (e.g., resulting in an empty token string) is reported as `null`.
  final void Function(String? token) onChallengeSolved;

  /// The background color of the widget container on native platforms.
  ///
  /// Ignored on the web, where the browser document controls presentation.
  final Color? backgroundColor;

  /// A custom widget displayed while SmartCaptcha is initializing on native platforms.
  /// It is hidden when initialization succeeds or fails.
  ///
  /// Ignored on the web, where the browser document controls presentation.
  final Widget? loadingIndicator;

  /// Called when SmartCaptcha is fully loaded and initialized.
  ///
  /// On native platforms, if the WebView's web content process crashes or is
  /// terminated by the system, SmartCaptcha is reloaded in a new WebView in
  /// its initial state, and this callback is invoked again once it's ready.
  final VoidCallback? onCaptchaReady;

  /// Called when the challenge popup becomes visible.
  ///
  /// SmartCaptcha does not guarantee that this callback is paired with
  /// [onChallengeHidden]. For example, [onChallengeShown] may not be called
  /// when the widget is tapped just after reset.
  final VoidCallback? onChallengeShown;

  /// Called when the challenge popup is hidden or dismissed.
  ///
  /// SmartCaptcha does not guarantee that this callback is paired with
  /// [onChallengeShown]. For example, [onChallengeHidden] may not be called
  /// after the challenge is successfully solved.
  final VoidCallback? onChallengeHidden;

  /// Called when the validation token expires after the challenge is successfully solved.
  final VoidCallback? onTokenExpired;

  /// Called when a network error occurs while loading or executing the SmartCaptcha script.
  ///
  /// SmartCaptcha does not retry by itself. Call [CaptchaController.reload]
  /// to load it again, for example, once the connection is restored.
  final VoidCallback? onNetworkError;

  /// Called when a JavaScript error occurs while loading or executing the SmartCaptcha script.
  ///
  /// Call [CaptchaController.reload] to load SmartCaptcha again.
  ///
  /// Receives the error details supplied by SmartCaptcha, or a message
  /// for exceptions caught while loading or invoking the widget.
  ///
  /// Notify the user of a critical error and do not treat the challenge as
  /// completed. Error details may be unavailable (see [CaptchaJavaScriptError]).
  final void Function(CaptchaJavaScriptError error)? onJavaScriptError;

  /// Intercepts main-frame navigations inside the native WebView.
  ///
  /// Return `true` to allow navigation, or `false` to block it.
  /// When omitted, every such navigation is blocked.
  ///
  /// Called only for main-frame navigations away from the SmartCaptcha document,
  /// such as the links in the widget's help menu. SmartCaptcha's own iframes
  /// and the initial `about:blank` or [baseUrl] document are always allowed,
  /// while URLs that [Uri.parse] cannot parse are always blocked.
  ///
  /// An allowed request replaces SmartCaptcha with the new page, so
  /// [CaptchaController.isReady] becomes `false`. On Android, the callback is
  /// also called for each server redirect of an allowed request. To open a link
  /// outside the app instead, use the `url_launcher` package and return `false`.
  ///
  /// Ignored on the web, where the browser controls navigation.
  final bool Function(Uri url)? onNavigationRequest;

  /// An optional controller for programmatically interacting with the SmartCaptcha instance.
  final CaptchaController? controller;

  /// An HTTP(S) URL used by the native WebView as the document origin.
  ///
  /// Commonly used for domain validation and resolving origin policy issues.
  ///
  /// Ignored on the web, where the browser's current origin is always used.
  final String? baseUrl;

  /// Creates a Yandex SmartCaptcha widget.
  const YandexSmartCaptcha({
    super.key,
    required this.config,
    required this.onChallengeSolved,
    this.backgroundColor,
    this.loadingIndicator,
    this.onCaptchaReady,
    this.onChallengeShown,
    this.onChallengeHidden,
    this.onTokenExpired,
    this.onNetworkError,
    this.onJavaScriptError,
    this.onNavigationRequest,
    this.controller,
    this.baseUrl,
  });

  @override
  State<YandexSmartCaptcha> createState() => _YandexSmartCaptchaState();
}

class _YandexSmartCaptchaState extends State<YandexSmartCaptcha> {
  late final CaptchaAdapterCallbacks _callbacks;
  late CaptchaAdapterController _adapterController;

  @override
  void initState() {
    super.initState();

    _callbacks = CaptchaAdapterCallbacks(
      onChallengeSolved: widget.onChallengeSolved,
    );
    _syncCallbacks();

    _adapterController = _createAdapterController();
    widget.controller?._attach(_adapterController, _reload);
  }

  @override
  void didUpdateWidget(YandexSmartCaptcha oldWidget) {
    super.didUpdateWidget(oldWidget);

    _syncCallbacks();

    final configChanged = oldWidget.config != widget.config ||
        oldWidget.baseUrl != widget.baseUrl;
    final controllerChanged = oldWidget.controller != widget.controller;

    if (configChanged) {
      _recreateAdapterController(oldWidget.controller);
    } else if (controllerChanged) {
      oldWidget.controller?._detach(_adapterController);
      widget.controller?._attach(_adapterController, _reload);
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _recreateAdapterController(widget.controller));
  }

  void _recreateAdapterController(CaptchaController? oldController) {
    oldController?._detach(_adapterController);
    _adapterController.dispose();
    _adapterController = _createAdapterController();
    widget.controller?._attach(_adapterController, _reload);
  }

  @override
  void dispose() {
    widget.controller?._detach(_adapterController);
    _adapterController.dispose();

    super.dispose();
  }

  void _syncCallbacks() {
    _callbacks.update(
      onChallengeSolved: widget.onChallengeSolved,
      onCaptchaReady: widget.onCaptchaReady,
      onChallengeShown: widget.onChallengeShown,
      onChallengeHidden: widget.onChallengeHidden,
      onTokenExpired: widget.onTokenExpired,
      onNetworkError: widget.onNetworkError,
      onJavaScriptError: widget.onJavaScriptError,
      onNavigationRequest: widget.onNavigationRequest,
    );
  }

  CaptchaAdapterController _createAdapterController() {
    final clientKey = widget.config.clientKey;
    if (clientKey.trim().isEmpty) {
      throw ArgumentError.value(clientKey, 'clientKey', 'Must not be empty');
    }

    return CaptchaAdapterController(
      config: widget.config,
      callbacks: _callbacks,
      baseUrl: widget.baseUrl,
    );
  }

  @override
  Widget build(BuildContext context) => CaptchaAdapterWidget(
        key: ObjectKey(_adapterController),
        controller: _adapterController,
        backgroundColor: widget.backgroundColor,
        loadingIndicator: widget.loadingIndicator,
      );
}
