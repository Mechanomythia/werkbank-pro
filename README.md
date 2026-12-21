# werkbank pro

A native macOS app around [werkbank](https://werkbank.hyad.app): all your apps at a glance, sized by what waits on you, and for each app its werkbank window with the Claude sessions working on it. Decided in werkbank proposal #59.

- **All apps (the Space):** one bubble per project from werkbank's `GET /api/needs-you`. A filled disc means something needs you, a pulsing ring means agents are working, a thin ring means quiet. The more waits on you, the bigger and closer to the middle. A bubble whose app has been quiet for more than a day fades: by 14 days it is at 60% size and 40% opacity and ranks as if nothing waited (apps with agents working never fade; pointing at a bubble shows it at full opacity). Order by Needs you, Activity or Name; ⌘K finds an app, Return or a click opens it. Each bubble carries the app's color: a dot, and the name in that color when it is readable on the bubble.
- **Inside an app:** the project's werkbank page fills the window, with a "↓ N sessions below" bar at its foot; scroll down (or click the bar, ⌘↓; ⌘↑ goes back) to each open Claude session (from `GET /api/sessions?project=<id>`) as its own webview on an edge, labelled with proposal and agent; a click on that label opens the proposal in the werkbank page above. Click a session to bring it forward, Close hides it until it reports again, Esc goes back to all apps.
- **Chat tab (proposal #68):** a switch in the top bar, Apps | Chat (⌘1, ⌘2; each keeps its state). A 260 px sidebar lists every project in needs-you order and color, each with General and its proposal threads (newest activity first, from `GET /api/chat-threads?project=<id>`, polled every 30 s while the tab is shown); ⌘K jumps by name. A thread with a higher `lastSeq` than the one last shown is bold with a dot (kept in UserDefaults by `ChatSeen`, no server-side state). The thread is werkbank's own page (`/p/<id>/chat?t=<n>&bare=1`, one web view per project); a link to a proposal page, or "Open proposal #n", opens it in the Apps tab. An older werkbank without the feed shows "Update werkbank".

Every werkbank and Claude view is a WKWebView, kept alive while the app runs. Only werkbank.hyad.app, hyad's sign-in (hyad.app, platform.hyad.app, auth.hyad.app) and claude.ai open inside the app; every other link opens in your browser. The design is in `docs/design/p59/`.

## Sign-in

Signed out, the app shows one "Sign in" button. It opens hyad's sign-in in the system browser sheet, so your passkeys, password manager, Google and GitHub work as in Safari; no sign-in page is shown inside the app. The app then trades the short-lived token for a one-time link that sets werkbank's normal session cookie in its web data store, and forgets the token: it stores no token.

## Build

macOS 14 or later with Xcode's command line tools:

```bash
make app                                   # dist/WerkbankPro.app, ad-hoc signed
(cd macos/WerkbankPro && swift test)       # WerkbankProCore: link policy, feeds, Space layout, hidden sessions
make test                                  # Go release tool
```

`macos/WerkbankPro/` is the Swift package: `WerkbankProCore` (no UI, tested) and the `WerkbankPro` app. Theme and fonts (Commissioner, Spline Sans Mono, Literata, OFL) come from k10s.

The app icon is drawn in `macos/WerkbankPro/icon/AppIcon.svg`; after editing it, run `node macos/WerkbankPro/icon/render.mjs` (needs Playwright) and commit the regenerated `AppIcon.iconset/`, which `build-app.sh` turns into `AppIcon.icns`.

## Release

GitHub Actions builds every pull request, and every merge to main is published as a release `v0.1.<run number>`. A manual run (Actions → build → Run workflow with `release_version`) can publish a version of your choosing; GitHub tags `vX.Y.Z`. With the signing secrets present it signs, notarises and publishes the zip plus a Sparkle appcast; the app checks for updates every 6 hours. Secrets and steps: [docs/notarization.md](docs/notarization.md).
