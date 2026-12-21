#!/usr/bin/env bash
# Fetches the source of Tesseract4Android (Tesseract, Leptonica, libjpeg and
# libpng with a small Java API, Apache 2.0) into .tesseract4android, where the
# Android build includes it as the Gradle project :tesseract4android. Its
# native code is built from source with the app's NDK, the same way on the
# GitHub runner, on F-Droid (from the srclib tesseract4android@4.9.0) and
# locally, so the release stays reproducible.
set -euo pipefail

TAG=4.9.0
COMMIT=15c534717b1cb58261b58d4e4c1200c7f81f668c
DIR="$(cd "$(dirname "$0")/.." && pwd)/.tesseract4android"

if [[ ! -d "$DIR/.git" ]]; then
  git clone --quiet --depth 1 --branch "$TAG" \
    https://github.com/adaptech-cz/Tesseract4Android.git "$DIR"
fi
actual=$(git -C "$DIR" rev-parse HEAD)
if [[ "$actual" != "$COMMIT" ]]; then
  echo "Tesseract4Android in $DIR is at $actual, expected $COMMIT ($TAG)" >&2
  exit 1
fi
echo "Tesseract4Android $TAG ready in $DIR"
