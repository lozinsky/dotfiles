#!/usr/bin/env bash

brew upgrade --no-ask
brew cleanup

mkdir -p "$HOME/.codex/skills"

ln -sfn "$(dirname "$(dirname "$(readlink -f "$(brew --prefix)/bin/terminal-browser")")")/skills/codex/terminal-browser" "$HOME/.codex/skills/terminal-browser"

mise upgrade
mise prune -y
