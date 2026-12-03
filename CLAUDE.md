# dev-env

Before committing a change to a zsh file, run every `test-*.zsh` in the repo
(`find . -name 'test-*.zsh' -not -path './.git/*'`), each as its own command, and read its exit code.
