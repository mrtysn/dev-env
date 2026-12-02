# update-all per-device settings. Copy to ~/.config/update-all/config.zsh (or the path in
# UPDATE_ALL_CONFIG) and keep only the lines this Mac needs. That file stays on the machine and
# is never committed. update-all and bu read it at the start of each run; with no file, the
# defaults below apply. _update-all-load-config in .zshrc.base describes each key.

# hold (default): a cask whose app is running is not upgraded; the end of the run lists it with
# how long it has been outdated and asks which to upgrade now. upgrade: brew quits, replaces and
# reopens running apps, as plain `brew upgrade` does.
#UPDATE_ALL_RUNNING_APPS=hold

# Per cask, overriding the line above: never, hold or upgrade. The default list is
# (opera never); assign entries one by one to keep it.
#UPDATE_ALL_CASK_MODES[docker-desktop]=hold    # an upgrade quits Docker and stops the containers
#UPDATE_ALL_CASK_MODES[rectangle]=upgrade      # a menu bar tool that may restart at any time
