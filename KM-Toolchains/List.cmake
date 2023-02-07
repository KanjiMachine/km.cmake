#
# @file   KM-Toolchains/List.cmake
# @author KanjiMachine
# @brief  Toolchains list file.
#

set(
	KM_CMAKE_TOOLCHAINS
	# Host: Cygwin; Target: x86_64-Windows; Toolchain: MinGW-w64.
	"Cygwin/x86_64-Windows/MinGW-w64.cmake"
)
list(TRANSFORM KM_CMAKE_TOOLCHAINS PREPEND "KM-Toolchains/")
list(APPEND KM_CMAKE_SOURCES ${KM_CMAKE_TOOLCHAINS})
unset(KM_CMAKE_TOOLCHAINS)
