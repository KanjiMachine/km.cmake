#
# @file   km-toolchains/Cygwin/x86_64-Windows/MinGW-w64.cmake
# @author KanjiMachine
# @brief  Toolchain file for cross-compiling Cygwin -> Windows [x86_64] with MinGW-w64.
#

# System name.
set(CMAKE_SYSTEM_NAME "Windows")

set(_TOOLCHAIN_TARGET "x86_64-w64-mingw32")

# Compilers paths.
set(CMAKE_C_COMPILER   "/usr/bin/${_TOOLCHAIN_TARGET}-gcc")
set(CMAKE_CXX_COMPILER "/usr/bin/${_TOOLCHAIN_TARGET}-g++")
set(CMAKE_RC_COMPILER  "/usr/bin/${_TOOLCHAIN_TARGET}-windres")
set(CMAKE_ASM_COMPILER "/usr/bin/${_TOOLCHAIN_TARGET}-as")
set(CMAKE_AR           "/usr/bin/${_TOOLCHAIN_TARGET}-ar")

# Sysroot.
set(CMAKE_SYSROOT "/usr/${_TOOLCHAIN_TARGET}/sys-root")
# Root path for find_*() commands.
set(CMAKE_FIND_ROOT_PATH "${CMAKE_SYSROOT}/mingw")
# Look for target, then host executables.
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM BOTH)
# Look for target libraries only.
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
# Look for target includes only.
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
# Library prefixes.
set(CMAKE_FIND_LIBRARY_PREFIXES "lib")
# Library suffixes.
set(CMAKE_FIND_LIBRARY_SUFFIXES ".a" ".dll.a")

# Although we're technically cross-compiling, Cygwin can run native Windows executables.
# When not cross-compiling, CMake can actually run the generated executables (e.g. intermediate tools, unit tests etc.).
set(CMAKE_CROSSCOMPILING FALSE)

unset(_TOOLCHAIN_TARGET)
