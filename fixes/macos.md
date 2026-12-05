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
