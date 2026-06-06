ifeq ($(OS),Windows_NT)
  TARGET_OS := windows
else
  UNAME_S := $(shell uname -s 2>/dev/null)
  ifeq ($(UNAME_S),Linux)
    TARGET_OS := linux
  else ifneq (,$(findstring MINGW,$(UNAME_S)))
    TARGET_OS := windows
  else ifneq (,$(findstring MSYS,$(UNAME_S)))
    TARGET_OS := windows
  else ifneq (,$(findstring CYGWIN,$(UNAME_S)))
    TARGET_OS := windows
  else
    TARGET_OS := unknown
  endif
endif

.PHONY: all clean

all:
ifeq ($(TARGET_OS),linux)
	mkdir -p build
	gcc -no-pie src/lin/main.S -o build/asmcalc -lX11
else ifeq ($(TARGET_OS),windows)
	if not exist build mkdir build
	gcc src/win/main.S -o build/asmcalc.exe -mwindows -luser32 -lgdi32
else
	$(error Unsupported OS. Use ./build.sh on Linux or build.bat on Windows.)
endif

clean:
	rm -rf build
