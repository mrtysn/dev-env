## New tabs open next to the current tab, not at the end
- App: iTerm2
- Fix: Settings → Appearance → Tabs → "New tabs open at end of tab bar". With the box off, Cmd+Opt+T (Shell → New Tab At End) opens one tab at the end
- Key: com.googlecode.iterm2 AddNewTabAtEndOfTabs, carried in iterm-settings.json
- Status: confirmed 2026-12-05, iTerm2 3.7.10beta2

## The selected tab is hard to tell apart with the Minimal theme
- App: iTerm2
- Fix: Settings → Advanced → search "Minimal" → "How different should the background color of the selected tab be from the others?" → raise it to about 0.3 to 0.5. The theme stays Minimal
- Key: com.googlecode.iterm2 MinimalTabStyleBackgroundColorDifference
- Status: confirmed 2026-12-05

## A script that jumps to a session opens a stray window
- App: iTerm2
- Fix: AppleScript `activate` opens a new window when the hotkey window is hidden; reveal the hotkey window and activate the process instead
- Status: stated 2026-09-19

## Tabs show the program's version number instead of anything useful
- App: iTerm2
- Fix: Settings → Profiles → Window → "Rich Tab Content…" → remove the job line, add custom lines with your own variables
- Key: Tab Content Layout and Tab Content Lines in the profile, carried in iterm-profiles/hotkey-window.json
- Status: confirmed 2026-12-22, iTerm2 3.7.11beta1

## Toggle between default and zoomed font size with one key
- App: iTerm2
- Fix: dev-env iterm-scripts/zoom_toggle.py linked into Scripts/AutoLaunch; it binds Cmd+0
- Key: com.googlecode.iterm2 GlobalKeyMap
- Status: confirmed 2026-12-21, iTerm2 3.7.10
