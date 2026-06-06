#!/usr/bin/env bash
set -euo pipefail

mkdir -p build

OS_NAME="${OS:-$(uname -s 2>/dev/null || echo unknown)}"

case "$OS_NAME" in
  Linux*)
    echo "[asmcalc] detected Linux -> building src/lin/main.S"
    gcc -no-pie src/lin/main.S -o build/asmcalc -lX11
    echo "[asmcalc] built build/asmcalc"
    ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    echo "[asmcalc] detected Windows-like shell -> building src/win/main.S"
    gcc src/win/main.S -o build/asmcalc.exe -mwindows -luser32 -lgdi32
    echo "[asmcalc] built build/asmcalc.exe"
    ;;
  *)
    echo "Unsupported OS: $OS_NAME" >&2
    echo "Use Linux with gcc+X11, or Windows with MinGW-w64." >&2
    exit 1
    ;;
esac
