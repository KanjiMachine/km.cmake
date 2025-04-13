#
# @file   km-toolchains/list.cmake
# @author KanjiMachine
# @brief  Toolchains list file.
#

set(
	_KM_CMAKE_TOOLCHAIN_FILES
	# This file.
	"list.cmake"
	# Host: Cygwin; Target: x86_64-Windows; Toolchain: MinGW-w64.
	"Cygwin/x86_64-Windows/MinGW-w64.cmake"
)
list(TRANSFORM _KM_CMAKE_TOOLCHAIN_FILES PREPEND "km-toolchains/")
list(APPEND _KM_CMAKE_SOURCES ${_KM_CMAKE_TOOLCHAIN_FILES})
unset(_KM_CMAKE_TOOLCHAIN_FILES)
