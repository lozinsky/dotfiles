#!/usr/bin/env bash

brew upgrade --no-ask
brew cleanup

ln -sfn "$(dirname "$(dirname "$(readlink -f "$(brew --prefix)/bin/terminal-browser")")")/skills/default/terminal-browser" "$HOME/.claude/skills/terminal-browser"

mise upgrade
mise prune -y
