# Known exclusions

These are accepted deviations, not proof of contract compliance. Apply them as described in [Check known exclusions](./SKILL.md#check-known-exclusions).

Each exclusion covers only the specific behavior described below. Check related implementation errors and misleading claims independently; an exclusion does not suppress them.

## Web script loading (including Invisible CAPTCHA)

- **Excluded:** The web adapter reuses an existing `window.smartCaptcha` or loads `captcha.js` without `render=onload&onload=...` and calls `render` after the script's `load` event. This includes using `invisible: true`.
- **Rationale:** This avoids a global `onload` function and permits script reuse. The container lacks the `smart-captcha` class, so it is not automatically rendered. Yandex's requirement to use the advanced method for Invisible CAPTCHA is already considered; equivalence of this alternative is undocumented.
- **Re-evaluate if:** Yandex explicitly states that, without `render=onload&onload=...`, `window.smartCaptcha` or `render` is unavailable, or a `render` parameter is ignored. Merely requiring the advanced method, showing its URL, or the package claiming web Invisible CAPTCHA support does not meet this condition.

This exclusion concerns the loading sequence only. It does not cover incorrect script URLs, invalid `render` parameters or their values, missing package guidance about hiding the data processing notice, or other failures on web or native.

## Numeric `WidgetId`

- **Excluded:** Web interop declares the `render` return value as `JSNumber` and passes it to widget methods, although Yandex does not specify the JavaScript type of `WidgetId`.
- **Rationale:** The numeric type reflects observed behavior, not a guarantee in Yandex's contract. Record this undocumented assumption as a source limitation.
- **Re-evaluate if:** Yandex explicitly documents that a returned `WidgetId` can be a non-numeric JavaScript value.

## On-demand token

- **Excluded:** The package does not expose `getResponse` for retrieving the current token on demand.
- **Rationale:** The package delivers the token through `onChallengeSolved`; this is not an on-demand retrieval API.
- **Re-evaluate if:** The package claims on-demand token retrieval while still not providing it. A claim that `onChallengeSolved` delivers a token does not meet this condition.

## Token normalization

- **Excluded:** Both adapters report an empty `render` `callback` string as `null` in `onChallengeSolved`. The native adapter also reports the exact bridge argument string `"null"`, or an absent argument, as `null`. All other strings are forwarded unchanged.
- **Rationale:** An empty string or the `"null"` bridge sentinel is not a usable verification token, and the nullable callback makes the absence explicit. Yandex's own advanced example treats a falsy callback value as no token (`if (token) … else …`). The public `onChallengeSolved` Dartdoc discloses the normalization. Yandex documents the callback value as a `string` but does not define when it can be empty.
- **Re-evaluate if:** Yandex documents an empty string or `"null"` as a valid verification token or explicitly requires forwarding the callback value unchanged; either adapter normalizes any other value; or the `onChallengeSolved` Dartdoc no longer discloses that a missing or empty token is reported as `null`.

Check independently that both adapters still pass a `callback` to `render` and forward non-empty tokens.

## Language fallback

- **Excluded:** The package omits `hl` when `CaptchaConfig.language` is `null`, and its docs state that `navigator.language` is used instead. The `CaptchaConfig.language` Dartdoc also states that non-Russian languages typically switch the challenge to English.
- **Rationale:** Yandex documents `window.navigator.language` as the default only for the automatic method's `data-hl` attribute and does not document a default for `render`'s `hl` or how `hl` affects the challenge language. Both claims reflect observed behavior. Record them as source limitations.
- **Re-evaluate if:** Yandex documents a different default for `render`'s `hl`, or states how `hl` affects the challenge language in a way that contradicts the package docs.

## Success event

- **Excluded:** The package does not subscribe to the SmartCaptcha `success` event.
- **Rationale:** Both adapters deliver success via the documented `render` `callback` instead. `CaptchaEvent.challengeSolved` records a reliability concern with the subscribed event.
- **Re-evaluate if:** Yandex explicitly deprecates `render`'s `callback` parameter or states that it has been removed or no longer handles successful validation.

Check that both adapters still provide and forward the `callback` independently.

## Unsubscribe function

- **Excluded:** Web interop declares `subscribe` as returning `void` and discards the returned `UnsubscribeFunction`.
- **Rationale:** The package does not unsubscribe individual listeners. Yandex documents that `destroy` removes the widget and its listeners.
- **Re-evaluate if:** The package claims per-listener unsubscription that it cannot perform, or Yandex explicitly states that `destroy` does not remove widget-created listeners.

Check widget destruction and listener cleanup independently; this exclusion does not excuse a broken `destroy` call.
