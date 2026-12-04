#!/usr/bin/env bash

/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
# The installer does not put brew on PATH for this script
eval "$(/opt/homebrew/bin/brew shellenv)"
cd "$(dirname "$0")" || exit
brew bundle
