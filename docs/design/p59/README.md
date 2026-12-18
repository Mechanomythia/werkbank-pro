# Design for werkbank proposal #59

From the Claude Design canvas https://claude.ai/artifact/7qgibUgPaV4dg4gHStQ6jE (version 1797604970-54d1).

| Screen | Markup | PNG (1440 px, @2x) | Becomes |
| --- | --- | --- | --- |
| All apps (the Space) | `Main.dc.html` | `screens/all-apps-1440.png` | `SpaceView` |
| Inside an app | `Project.dc.html` | `screens/inside-an-app-1440.png` | `ProjectView` |
| Bubble states | `States.dc.html` | `screens/bubble-states-1440.png` | `Bubble` |

Tokens: `werkbank-pro.css` (hyad night theme; the same values as `Theme.swift`, enum `Hy`).
The PNGs were rendered from the markup with Chromium (templates expanded, fonts from Google Fonts,
the "working" pulse stopped at full strength). The `.dc.html` files are the design's source, not app code.
