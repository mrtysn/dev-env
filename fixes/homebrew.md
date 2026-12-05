## Files stay behind after brew uninstall
- App: Homebrew
- Fix: `uninstall-app NAME` (own tool) removes the app and the files that carry its bundle id: Trash, `pkgutil --forget`, `brew uninstall --zap`
- Status: confirmed 2026-12-05
