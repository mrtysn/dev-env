## Screen Mirroring icon stays in the menu bar
- App: macOS
- Fix: System Settings → Control Center → Menu Bar Only → Screen Mirroring → Don't Show
- Key: com.apple.controlcenter ScreenMirroring (current host), carried in macos/system-settings
- Status: confirmed 2026-12-05, macOS 15

## The Dock is not drawn on a screen though its process runs
- App: macOS
- Fix: `killall Dock`; macOS starts it again. Cause unknown. On macOS 27 this works only sometimes
- Status: confirmed 2026-12-05, macOS 15

## Skipping Screen Time when setting up a new Mac
- App: macOS
- Fix: "Set Up Later" on the Screen Time screen of Setup Assistant; afterwards System Settings → Screen Time
- Status: confirmed 2026-12-05, macOS 15

## An app shows twice in Launchpad but only one copy is on disk
- App: macOS
- Fix: back up the Launchpad database (`com.apple.dock.launchpad/db/db` under `getconf DARWIN_USER_DIR`), delete the old entry's row from its `items` table with `sqlite3`, then `killall Dock`. An entry whose bundle id changed can outlive the change and follow a moved app. The layout is kept
- Status: confirmed 2026-12-14, macOS 15

## Web pages look frozen, or Spaces fade instead of sliding
- App: macOS
- Fix: System Settings → Accessibility → Display → "Reduce motion" (off is the macOS default). Browsers pass it to pages. `defaults write` to this domain is refused from a terminal; `defaults read` works
- Key: com.apple.universalaccess reduceMotion
- Status: stated 2026-12-20, macOS 15

## An app reports "Siri and Dictation are disabled"
- App: macOS
- Fix: System Settings → Keyboard → Dictation switch, then "Enable" in the consent box
- Key: com.apple.assistant.support Dictation Enabled
- Status: confirmed 2026-12-21
