#!/usr/bin/env bash

brew upgrade --no-ask
brew cleanup

mkdir -p "$HOME/.claude/skills" "$HOME/.codex/skills"

ln -sfn "$(dirname "$(dirname "$(readlink -f "$(brew --prefix)/bin/terminal-browser")")")/skills/default/terminal-browser" "$HOME/.claude/skills/terminal-browser"
ln -sfn "$(dirname "$(dirname "$(readlink -f "$(brew --prefix)/bin/terminal-browser")")")/skills/codex/terminal-browser" "$HOME/.codex/skills/terminal-browser"

mise upgrade
mise prune -y
