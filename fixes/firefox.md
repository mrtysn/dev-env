## Troubleshoot Mode stays on
- App: Firefox
- Fix: quit and reopen, since the mode lasts one run; or Help → Turn Troubleshoot Mode Off
- Status: confirmed 2026-12-05

## Where the screenshot tool is
- App: Firefox
- Fix: Cmd+Shift+S
- Status: confirmed 2026-12-05

## An extension still runs on a local page though localhost is excluded
- App: Firefox
- Fix: an exclusion for localhost does not cover 127.0.0.1; add a pattern for 127.0.0.1 beside it. In Dark Reader, list localhost without a port
- Status: confirmed 2026-12-05

## Google sign-in stops with Error 400
- App: Firefox
- Fix: in the ClearURLs extension's settings, untick "Prevent tracking injection over history API", then quit and reopen Firefox
- Status: confirmed 2026-11-12, ClearURLs 1.27.3
