# werkbank pro

A native macOS app around [werkbank](https://werkbank.hyad.app): all your apps at a glance, sized by what waits on you, and for each app its werkbank window with the Claude sessions working on it. Decided in werkbank proposal #59.

- **All apps (the Space):** one bubble per project from werkbank's `GET /api/needs-you`. A filled disc means something needs you, a pulsing ring means agents are working, a thin ring means quiet. The more waits on you, the bigger and closer to the middle. Order by Needs you, Activity or Name; ⌘K finds an app, Return or a click opens it.
- **Inside an app:** the project's werkbank page on top, and below it each open Claude session (from `GET /api/sessions?project=<id>`) as its own webview on an edge, labelled with proposal and agent. Click a session to bring it forward, Close hides it until it reports again, Esc goes back to all apps.

Every werkbank and Claude view is a WKWebView, kept alive while the app runs. Only werkbank.hyad.app, hyad's sign-in (hyad.app, platform.hyad.app, auth.hyad.app) and claude.ai open inside the app; every other link opens in your browser. The design is in `docs/design/p59/`.

## Sign-in

"Sign in" opens the system sheet with hyad's sign-in, so your passkeys, password manager, Google and GitHub work as in Safari. The app then trades the short-lived token for a one-time link that sets werkbank's normal session cookie in its web data store, and forgets the token: it stores no token. Email and password still work in the sign-in view below the button, and "Open in browser" is there too.

## Build

macOS 14 or later with Xcode's command line tools:

```bash
make app                                   # dist/WerkbankPro.app, ad-hoc signed
(cd macos/WerkbankPro && swift test)       # WerkbankProCore: link policy, feeds, Space layout, hidden sessions
make test                                  # Go release tool
```

`macos/WerkbankPro/` is the Swift package: `WerkbankProCore` (no UI, tested) and the `WerkbankPro` app. Theme and fonts (Commissioner, Spline Sans Mono, Literata, OFL) come from k10s.

## Release

GitHub Actions builds every pull request and push to main. A release is a manual run: Actions → build → Run workflow with `release_version`; GitHub tags `vX.Y.Z`. With the signing secrets present it signs, notarises and publishes the zip plus a Sparkle appcast; the app checks for updates every 6 hours. Secrets and steps: [docs/notarization.md](docs/notarization.md).
