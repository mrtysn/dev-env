## Files stay behind after brew uninstall
- App: Homebrew
- Fix: `uninstall-app NAME` (own tool) removes the app and the files that carry its bundle id: Trash, `pkgutil --forget`, `brew uninstall --zap`
- Status: stated 2026-11-26
