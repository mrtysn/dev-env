## Spotify opens a blank black window after a spicetify apply
- App: Spotify
- Fix: `brew reinstall --cask spotify` (keeps login and library). `spicetify restore` refuses with "version and backup mismatched" and says to reinstall. Do not run `spicetify backup apply` straight away: spicetify 2.46.7 on Spotify 1.3.14.3042 is the combination that left the blank window
- Status: confirmed 2026-12-19, Spotify 1.3.14.3042
