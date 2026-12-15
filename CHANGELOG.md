<!-- markdownlint-disable MD041 MD022 MD032 -->
## 11.0.0
- **BREAKING CHANGES:**
  - Rename `DPNBadgePosition` to `DpnBadgePosition`. The enum values are unchanged.
  - `onJavaScriptError` receives a `CaptchaJavaScriptError` with a message and source location when available. Add an argument to existing callbacks, even if they ignore the details.
  - `onNavigationRequest` receives a `Uri` instead of a `String`. Remove manual parsing or call `url.toString()` if you need a string. WebViews block unparseable URLs without invoking the callback.
  - `CaptchaConfig` now asserts viewport scale bounds at construction on all platforms, including web. Keep both scales between `0.1` and `10.0`, with the `maximumScale` value at least `initialScale`.
  - `CaptchaConfig.language` is nullable and defaults to `null`, so SmartCaptcha uses `window.navigator.language` instead of always defaulting to Russian. Set `language: CaptchaLanguage.ru` to keep the previous default.
- Report empty challenge tokens as `null` in the `onChallengeSolved` callback on all supported platforms.
- Add `CaptchaConfig.copyWith()` and redact the client key from configuration diagnostics.
- Update the example to clear solved state and offer a retry after a JavaScript error.
- Improve and expand test coverage and documentation.

## 10.0.0
- **POTENTIALLY BREAKING CHANGES:**
  - Web: invisible SmartCaptcha no longer reserves space and starts loading once the widget mounts, even off-screen.
  - Native: main-frame navigation away from SmartCaptcha is now blocked by default. To open a link externally without replacing SmartCaptcha, launch it from `onNavigationRequest` and return `false`. Return `true` only to allow the link to replace the current page in the WebView (this resets `CaptchaController.isReady`).
  - Empty or whitespace-only `clientKey` values and invalid native `baseUrl` values now throw `ArgumentError` in all builds. Mount the widget with a non-blank client key and either omit `baseUrl` or provide an absolute HTTP(S) URL with a host.
- Add `CaptchaController.reload()` to restart SmartCaptcha after a network or JavaScript error, or after calling `destroy()`.
- Native: Recreate the WebView when its content process exits and invoke `onCaptchaReady` again once SmartCaptcha is ready. Validate bridge events against the current instance.
- Web: Wait for the visible widget's container to connect to the document without polling each animation frame.
- Update the example to retry failed loads and open SmartCaptcha links externally.
- Improve and expand test coverage and documentation.

## 9.0.5
- Update the example app's dependencies.
- Improve the README.

## 9.0.4
- Update the package description.

## 9.0.3
- Native: the loading indicator is now hidden after initialization fails with a network or JS error.
- Update the example app's dependencies and README.
- Improve and expand test coverage.

## 9.0.2
- Clean up the example app to reduce the package download size.
- Improve the package and example app README-s.

## 9.0.1
- Fix compatibility with Flutter 3.50 by removing the package's dependency on `flutter/material.dart`.
- Document a temporary Android Gradle Plugin 9 workaround for `flutter_inappwebview_android`.
- Update the example app for Flutter 3.50 and Android Gradle Plugin 9.

## 9.0.0
- **POTENTIALLY BREAKING CHANGE:** On native platforms, debug assertions now reject invalid settings when initializing the widget:
  - `initialScale` and `maximumScale` must both be between `0.1` and `10.0` inclusive, and `maximumScale` must be at least `initialScale`, even when `allowUserScaling` is `false`.
  - `baseUrl`, when provided, must be an absolute HTTP(S) URL with a host.
- Improve and expand test coverage.
- Improve README and Dartdoc.

## 8.1.2
- Improve and expand test coverage.
- Improve the example app and its integration tests.
- Improve the README.

## 8.1.1
- Improve safety and robustness:
  - Native: Deny all permission requests from the WebView, as they are not applicable.
  - Web: Reuse the existing SmartCaptcha container when the platform view host is recreated.
- Improve and expand test coverage.
- Improve the example app.
- Improve the README.

## 8.1.0
- Add `CaptchaController.isReady`, a `ValueListenable` reporting whether SmartCaptcha is ready for interaction.
- Add `CaptchaController.dispose()` method that releases the controller's resources.
- Update the example app to use `isReady` and dispose the controller.
- Update README.

## 8.0.0
- **POTENTIALLY BREAKING CHANGE:**
  - Web: The `YandexSmartCaptcha` widget now automatically adjusts its height to match the underlying SmartCaptcha HTML element. This simplifies layout but may break existing layouts that rely on a fixed widget height.
- Improve and expand test coverage.
- Improve Dartdoc and README.

## 7.3.8
- Improve robustness and edge case handling:
  - Native:
    - `execute`, `reset` and `destroy` now report failures through `onJavaScriptError` instead of throwing or failing silently.
    - Navigation requests without a URL are allowed, and the `baseUrl` document is matched regardless of host casing.
    - Disposing the widget while `destroy` is in flight no longer touches disposed state.
    - Unnecessary Android file and content access are disabled in the WebView.
    - WebView console messages are logged in debug mode only.
  - Web:
    - The SmartCaptcha script is now loaded once and kept on the page. An already available `smartCaptcha` object is reused, so remounting no longer reloads the script or deletes the global object.
    - A failure while rendering SmartCaptcha now destroys the partially created widget, reports `onJavaScriptError` and cleans up, instead of leaving it half-initialized.
    - The loading spinner style is shared between widget instances and removed only after the last one is disposed.
    - `execute`, `reset` and `destroy` now report failures through `onJavaScriptError` instead of throwing.
    - The container element is verified before use.
  - Native and web: the SmartCaptcha's own loading spinner is now hidden on both platforms.
- Improve and expand test coverage.
- Improve README.

## 7.3.7
- Fix web:
  - Unmounting the widget or changing `config`/`baseUrl` no longer throws from the SmartCaptcha cleanup.
  - SmartCaptcha is now rendered only after its container is attached to the document, so additional mounts render correctly.
  - A failed SmartCaptcha script load now calls `onNetworkError` instead of throwing an unhandled error.
- Fix iOS: `onNavigationRequest` is no longer called for SmartCaptcha's own iframes and the initial document, so blocking navigation no longer prevents the captcha from loading.
- Improve and expand Dartdoc coverage.
- Improve and expand test coverage.
- Improve README.

## 7.3.6
- Fix unit tests.
- Improve README.

## 7.3.5
- Improve error handling in native implementation.
- Improve README.

## 7.3.4
- Improve core lifecycle logic.
- Improve README.
- Improve docs.

## 7.3.3
- Update screenshots.
- Improve README.

## 7.3.2
- Improve native and web implementations.
- Improve README.

## 7.3.1
- Improve README.

## 7.3.0
- Add web support using a DOM element and JavaScript interop. The public API of `YandexSmartCaptcha`, `CaptchaConfig`, and `CaptchaController` remains intact and is shared across native and web platforms.
- Improve and expand Dartdoc coverage.
- Improve and expand test coverage.
- Improve example app.
- Improve README.

## 7.2.4
- Improve example app.

## 7.2.3
- Improve README.
- Improve Dartdoc terminology.

## 7.2.2
- Update screenshots.

## 7.2.1
- Improve and expand Dartdoc coverage.

## 7.2.0
- Add new parameters to `YandexSmartCaptcha`:
  - `baseUrl` — for domain validation and resolving origin policy issues.
  - `onTokenExpired` — for handling token expiration.

## 7.1.0
- Add reset() method to `CaptchaController`.
- Improve README.

## 7.0.0
- **BREAKING CHANGE**: Reorganize parameters by layer:
  - Move all web-level settings to `CaptchaConfig`.
  - Move runtime, Flutter-level, and callback settings to `YandexSmartCaptcha`.

## 6.0.3
- Tests: Add/improve unit tests for core package logic.

## 6.0.2
- Remove `CaptchaEvent` from public API.

## 6.0.1
- Improve example app.

## 6.0.0
- **BREAKING CHANGE**:
  - Remove `setReadyCallback()` method and `isReady` getter from `CaptchaController`. Use the `onCaptchaReady` callback on `YandexSmartCaptcha` widget instead.
  - Rename `onCaptchaLoaded` callback to `onCaptchaReady` for better semantic clarity.
- Improve `YandexSmartCaptcha` widget layout.
- Improve and expand Dartdoc coverage across all public APIs.

## 5.0.4
- Improve example app.

## 5.0.3
- Tests: Improve example app tests.

## 5.0.2
- Tests: Add unit tests for core package logic.

## 5.0.1
- Refactor: Improve code organization for better maintainability.

## 5.0.0
- **BREAKING CHANGE**: API overhaul: rename several `CaptchaConfig` options for better declarativeness and consistency:
  - `invisibleMode` → `useInvisibleMode`
  - `dpnBadgePosition` → `badgePosition`
  - `hideDPNBadge` → `hideBadge`
  - `initialContentScale` → `initialScale`
  - `userScalableContent` → `allowUserScaling`
  - `maximumContentScale` → `maximumScale`
  - `webViewMode` → `useWebViewMode`
- Refactor and optimize core package logic.
- Reduce package download size to ~40 KB by excluding unnecessary assets and example binaries.

## 4.0.0
- **BREAKING CHANGE**: Bump minimum Dart SDK constraint to `>=3.5.0` and Flutter to `>=3.24.0`.
- Clean and improve Example

## 3.1.9
- Update repository URLs

## 3.1.8
- Chore

## 3.1.7
- Chore

## 3.1.6
- Chore

## 3.1.5
- Improve README

## 3.1.4
- Improve README

## 3.1.3
- Improve README
- Improve Doc comments

## 3.1.2
- Improve README

## 3.1.1
- Improve Doc comments

## 3.1.0
- Add options to control the HTML viewport scaling behavior: `initialContentScale`, `userScalableContent`, and `maximumContentScale`.

## 3.0.2
- Improve README

## 3.0.1
- Improve README

## 3.0.0
- BREAKING CHANGE: Major API overhaul: Rename most configuration options to make them more sensible, declarative, and consistent. Since the migration is straightforward, the old names were removed without a deprecation period.
- BREAKING CHANGE: Make the token parameter in the `onChallengeSolved` (formerly `onTokenReceived`) callback nullable.
- Improve Doc comments

## 2.0.26
- Add disposal of the loading state's ValueNotifier in the `YandexSmartCaptcha` widget.
- Improve Example

## 2.0.25
- Minor fixes/improvements

## 2.0.24
- Add tests to the Example app

## 2.0.22
- BREAKING CHANGE: Rename the `siteKey` configuration option to `clientKey` to avoid confusion. Since the migration is straightforward, the old name has been removed without a deprecation period.
- Improve Example

## 1.0.19
- Remove the `async` attribute from the SmartCaptcha `script` tag.
- Improve Doc comments
- Improve Example

## 1.0.18
- Improve Doc comments
- Minor fixes/improvements

## 1.0.17
- Rename the package repository to `yandex_smart_captcha` to avoid confusion.

## 1.0.16
- Fix spelling in README

## 1.0.15
- Fix code formatting one more time (sorry)

## 1.0.14
- Compress screenshots

## 1.0.13
- Fix code formatting

## 1.0.12
- Try to fix pub.dev analysis

## 1.0.11
- Improve README

## 1.0.10
- Improve README

## 1.0.9
- Improve Doc comments
- Minor fixes/improvements

## 1.0.8
- Update Example for iOS
- Improve package metadata

## 1.0.7
- Fix screenshots for README

## 1.0.6
- Add screenshots for README

## 1.0.5
- Remove disposal of `_inAppWebViewController` in the `YandexSmartCaptcha` widget.

## 1.0.4
- Cleanup CHANGELOG

## 1.0.3
- Add disposal of `_inAppWebViewController` in the `YandexSmartCaptcha` widget.
- Improve Example

## 1.0.2
- Fixes to improve pub points

## 1.0.1
- Chore

## 1.0.0
- Initial version
