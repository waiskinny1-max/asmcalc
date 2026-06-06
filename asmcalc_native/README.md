# ASM DeskCalc

A small native GUI calculator written in x86-64 assembly, split by platform:

```text
src/
  lin/main.S   # Linux/X11 GUI + calculator engine
  win/main.S   # Windows/Win32 GUI + calculator engine
```

The project avoids the usual glossy SaaS/dashboard look. It uses plain native widgets or primitive drawing: flat window, rectangular buttons, no gradients, no landing-page chrome, no web stack.

## Build: autodetect

### Linux

Dependencies:

```bash
sudo apt install gcc libx11-dev make
```

Build and run:

```bash
./build.sh
./build/asmcalc
```

`build.sh` detects Linux and builds `src/lin/main.S` against X11.

### Windows

Dependencies:

- MinGW-w64 with `gcc` available in PATH.

Build from Command Prompt:

```bat
build.bat
build\asmcalc.exe
```

Or from Git Bash / MSYS2:

```bash
./build.sh
./build/asmcalc.exe
```

`build.sh` detects `MINGW`, `MSYS`, `CYGWIN`, or `Windows_NT` and builds `src/win/main.S` against Win32 `user32`/`gdi32`.

## Features

- Native GUI, no browser, no Electron, no SaaS-style skin.
- Four operators: `+`, `-`, `*`, `/`.
- Decimal input.
- Sign toggle.
- Delete and clear.
- Division-by-zero displays `Err`.

## Build status of this package

- Linux source was compile-checked here with GCC and X11 linkage.
- Windows source was syntax-checked with GNU assembler syntax, but not linked here because MinGW-w64 is not installed in this Linux container.

## Design note

The point is not to imitate a polished app template. The interface is deliberately utilitarian: native window, rigid grid, simple labels, and mechanical layout.
