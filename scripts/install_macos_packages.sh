#!/usr/bin/env bash
# Install Homebrew packages on GitHub's macOS runners and prove they are usable.
#
# Homebrew has no bottles for most of FFmpeg's dependencies on Intel macOS, so
# python@3.15 is installed as a build dependency there. Its link step collides
# with the runner image's python.org symlinks, and `brew install` then exits
# nonzero even though every requested package was installed.
set -euo pipefail

if (( $# == 0 )); then
  echo "usage: $0 PACKAGE..." >&2
  exit 2
fi

if [[ -z "${CI:-}" ]]; then
  echo "refusing to modify Homebrew links outside CI" >&2
  exit 2
fi

# Only links into the python.org framework are removed; Homebrew's own remain.
links="$(brew --prefix)/bin"
find "$links" -type l -lname '/Library/Frameworks/Python.framework/*' -print -exec rm -f {} + 2>/dev/null ||
  sudo find "$links" -type l -lname '/Library/Frameworks/Python.framework/*' -print -exec rm -f {} +

status=0
brew install "$@" || status=$?
if (( status != 0 )); then
  echo "::warning::brew install exited $status; checking each requested package"
fi

# A failed dependency link is acceptable only if everything requested works.
for package in "$@"; do
  brew list --versions "$package"
  case "$package" in
    ffmpeg) ffmpeg -hide_banner -version ;;
    pkg-config) pkg-config --version ;;
    autoconf | automake) "$package" --version ;;
    libtool) glibtool --version ;;
  esac
done
if [[ " $* " == *" ffmpeg "* && " $* " == *" pkg-config "* ]]; then
  pkg-config --print-errors --exists libavcodec libavformat libavutil libswscale
fi
