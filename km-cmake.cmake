#
# @file   km-cmake.cmake
# @author KanjiMachine
# @brief  CMake definitions shared among multiple projects.
#

cmake_minimum_required(VERSION 3.23)

# Ignore this file if included multiple times (e.g. from different sub-projects).
get_property(KM_CMAKE_INCLUDED GLOBAL PROPERTY KM_CMAKE_INCLUDED SET)
if(KM_CMAKE_INCLUDED)
	return()
endif()
set_property(GLOBAL PROPERTY KM_CMAKE_INCLUDED TRUE)

# Declare a custom target that collects all the CMake scripts provided by this repo.
add_custom_target(km_cmake)
set_target_properties(
	km_cmake PROPERTIES
	PROJECT_LABEL "CMake scripts"
	FOLDER "km"
)
set(
	KM_CMAKE_SOURCES
	"km-cmake.cmake"
	"km-dependency-provider.cmake"
	"km-package-config.cmake"
)
# Toolchain files are listed in its own directory.
include("${CMAKE_CURRENT_LIST_DIR}/km-toolchains/list.cmake")
list(TRANSFORM KM_CMAKE_SOURCES PREPEND "${CMAKE_CURRENT_LIST_DIR}/")
target_sources(
	km_cmake
	PRIVATE
	${KM_CMAKE_SOURCES}
)
# Create IDE filters for source files, based on their path.
source_group(
	TREE "${CMAKE_CURRENT_LIST_DIR}"
	PREFIX "CMake"
	FILES ${KM_CMAKE_SOURCES}
)
unset(KM_CMAKE_SOURCES)

# Sensible defaults for the CMAKE_INSTALL_* variables used in the install() command.
include(GNUInstallDirs)
# Helpers for package config generation.
include(CMakePackageConfigHelpers)

# Some systems (e.g. Cygwin) don't support RUNTIME_DEPENDENCY_SET in the install() command, so we need to leave that out.
# This is also true if we're cross-compiling from a system that doesn't support it (e.g. Cygwin -> Windows).
set(SYSTEMS_SUPPORTING_INSTALL_RUNTIME_DEPENDENCIES "Windows" "Darwin" "Linux")
if(NOT CMAKE_CROSSCOMPILING AND CMAKE_HOST_SYSTEM_NAME IN_LIST SYSTEMS_SUPPORTING_INSTALL_RUNTIME_DEPENDENCIES)
	option(
		OPTION_INSTALL_DEPENDENCIES
		"Install dependencies together with the built targets. This is useful when deploying targets into environments where it's common practice to provide all of them in a single place (e.g. Windows or any other OS without a default package manager)."
		OFF
	)
else()
	# Run-time dependency installation is not supported on this platform.
	set(
		OPTION_INSTALL_DEPENDENCIES
		OFF
		CACHE INTERNAL
		"Install dependencies together with the built targets. This is useful when deploying targets into environments where it's common practice to provide all of them in a single place (e.g. Windows or any other OS without a default package manager)."
		FORCE # Needed, otherwise the value is not overridden if it was declared as non-internal before (e.g. if provided from the command line).
	)
endif()

# Handy function that defines the API macro for a library target according to the library type and target system.
function(km_define_api_macro TARGET MACRO_NAME)
	get_target_property(LIBRARY_TYPE "${TARGET}" TYPE)
	message(DEBUG "Target '${TARGET}' is of type '${LIBRARY_TYPE}'.")
	message(DEBUG "Target system is '${CMAKE_SYSTEM_NAME}'.")

	if(LIBRARY_TYPE STREQUAL "STATIC_LIBRARY")
		# Static library.
		set(EXPORT_TYPE "static library")
		target_compile_definitions("${TARGET}" PUBLIC "${MACRO_NAME}=")
	elseif(CMAKE_SYSTEM_NAME STREQUAL "Windows" OR CMAKE_SYSTEM_NAME STREQUAL "Cygwin")
		# Shared library on a DLL platform.
		set(EXPORT_TYPE "shared library (DLL)")
		target_compile_definitions("${TARGET}" PRIVATE "${MACRO_NAME}=__declspec(dllexport)" INTERFACE "${MACRO_NAME}=__declspec(dllimport)")
	else()
		# Shared library on a non-DLL platform.
		set(EXPORT_TYPE "shared library (non-DLL)")
		target_compile_definitions("${TARGET}" PUBLIC "${MACRO_NAME}=")
	endif()

	message(STATUS "API macro '${MACRO_NAME}' configured for target '${TARGET}' as ${EXPORT_TYPE}.")
endfunction()

# Handy function for installing targets and their associated export files.
# The namespace for exported targets can be customized with KM_EXPORT_NAMESPACE.
# The path where the package file will be installed can be customized with KM_CMAKE_INSTALL_PREFIX.
# If OPTION_INSTALL_DEPENDENCIES is ON, then an additional install rule is created for installing runtime
# dependencies of TARGET. This is useful for platform where it's common practice to deploy programs
# together with their dependencies, like Windows.
function(km_install_target TARGET)
	# Get a proper sub-module name.
	# Try with the following, in order: export name, project label, target name.
	get_target_property(MODULE_NAME "${TARGET}" EXPORT_NAME)
	if(NOT MODULE_NAME)
		get_target_property(MODULE_NAME "${TARGET}" PROJECT_LABEL)
		if(NOT MODULE_NAME)
			set(MODULE_NAME "${TARGET}")
		endif()
	endif()

	if(OPTION_INSTALL_DEPENDENCIES)
		set(RUNTIME_DEPENDENCY_SET_ARGS RUNTIME_DEPENDENCY_SET "${PROJECT_NAME}.${MODULE_NAME}")
	endif()

	# Install the target.
	install(
		TARGETS "${TARGET}"
		EXPORT "${PROJECT_NAME}.${MODULE_NAME}"
		${RUNTIME_DEPENDENCY_SET_ARGS}
		ARCHIVE
			COMPONENT "Development"
		LIBRARY
			COMPONENT "Runtime"
		RUNTIME
			COMPONENT "Runtime"
		FILE_SET HEADERS
			COMPONENT "Development"
	)

	# Install the export file for this module.
	message(STATUS "Config file exported for '${TARGET}' as '${PROJECT_NAME}.${MODULE_NAME}-config.cmake'.")
	install(
		EXPORT "${PROJECT_NAME}.${MODULE_NAME}"
		DESTINATION "${KM_CMAKE_INSTALL_PREFIX}"
		NAMESPACE "${KM_EXPORT_NAMESPACE}"
		FILE "${PROJECT_NAME}.${MODULE_NAME}-config.cmake"
	)

	# Generate the build-tree-specific export file for this module.
	export(
		EXPORT "${PROJECT_NAME}.${MODULE_NAME}"
		NAMESPACE "${KM_EXPORT_NAMESPACE}"
		FILE "${CMAKE_BINARY_DIR}/export/${PROJECT_NAME}.${MODULE_NAME}-config.cmake"
	)

	# If we've been included as external dependency, then create an alias target named after the export name.
	# Dependent projects can still refer to the alias target even when not imported.
	if(NOT PROJECT_IS_TOP_LEVEL)
		# Get the full export name for TARGET, including the namespace.
		get_target_property(EXPORT_NAME "${TARGET}" EXPORT_NAME)
		if(NOT EXPORT_NAME)
			set(EXPORT_NAME "${TARGET}")
		endif()
		set(EXPORT_NAME "${KM_EXPORT_NAMESPACE}${EXPORT_NAME}")
		message(STATUS "Exporting alias target '${EXPORT_NAME}' that points to build target '${TARGET}'.")

		get_target_property(TARGET_TYPE "${TARGET}" TYPE)
		if(TARGET_TYPE STREQUAL "EXECUTABLE")
			# Create an executable alias.
			add_executable("${EXPORT_NAME}" ALIAS "${TARGET}")
		else()
			# Create a library alias.
			add_library("${EXPORT_NAME}" ALIAS "${TARGET}")
		endif()
	endif()

	# Install runtime dependencies.
	if(OPTION_INSTALL_DEPENDENCIES)
		message(STATUS "Run-time dependencies for '${TARGET}' will be installed together with the target.")
		if(CMAKE_SYSTEM_NAME STREQUAL "Windows")
			# As of CMake 3.21, the command install(RUNTIME_DEPENDENCY_SET) doesn't stop the dependency
			# resolution process when reaching system libraries and also fails to resolve special
			# dependencies called API sets. API sets are special identifiers that are resolved by the
			# library loader at runtime (they aren't actual files, so that's why the resolution process
			# can't find them); Windows uses this feature to allow free reorganization of the
			# implementation of certain core API functions (e.g. they can be moved to different DLLs).
			# The former problem is solved by telling the resolution process to stop when encountering
			# DLLs found in the system directory (%WINDIR%); the latter is solved by filtering the
			# API sets identifiers through a regex.
			set(
				PER_TARGET_ENVIRONMENT_PARAMS
				PRE_EXCLUDE_REGEXES
					# CMake automatically converts the DLL name to lowercase, for easy matching.
					"^api-ms-"
					"^ext-ms-"
					"^devicelockhelpers\\.dll$"
					"^emclient\\.dll$"
					"^hvsifiletrust\\.dll$"
					"^ieshims\\.dll$"
				POST_EXCLUDE_REGEXES
					# However, it doesn't do the same for the rest of the path, so in this case we need to.
					# construct a regex that does a case-insensitive match.
					# We're using an hard-coded path to the Windows directory, which makes things simpler but
					# isn't really nice. To solve this issue, we would need to generate the regex from the value
					# of the environment variable WINDIR, but I don't think it's worth doing it for 2 reasons:
					# - The code to generate the regex is very tedious;
					# - It's very uncommon for %WINDIR% to have a value other than "C:\Windows".
					"^[Cc]:[\\/][Ww][Ii][Nn][Dd][Oo][Ww][Ss][\\/]"
			)
		endif()

		install(
			RUNTIME_DEPENDENCY_SET "${PROJECT_NAME}.${MODULE_NAME}"
			${PER_TARGET_ENVIRONMENT_PARAMS}
			LIBRARY
				COMPONENT "Runtime"
			RUNTIME
				COMPONENT "Runtime"
		)
	endif()
endfunction()

# This function generates the package config file for the current project and adds a rule
# to install such file. The following variables are used by the function:
# - PROJECT_NAME: The package name.
# - KM_CMAKE_INSTALL_PREFIX: Where the generated package config file will be installed.
function(km_generate_package_config)
	# Generate the package config file in the build tree.
	# This file can be used for both build and install tree.
	configure_package_config_file(
		"${CMAKE_CURRENT_FUNCTION_LIST_DIR}/km-package-config.cmake"
		"${CMAKE_BINARY_DIR}/export/${PROJECT_NAME}-config.cmake"
		INSTALL_DESTINATION "${KM_CMAKE_INSTALL_PREFIX}"
	)
	# Create an install rule for the package config file.
	install(
		FILES
			"${CMAKE_BINARY_DIR}/export/${PROJECT_NAME}-config.cmake"
		DESTINATION "${KM_CMAKE_INSTALL_PREFIX}"
	)
endfunction()

# This function helps deploying Qt libraries used by TARGET. This function is specifically for Qt 5.
# Deployment of Qt libraries is more complex than the dependency-based approach used by
# km_install_target(), as Qt requires plugins which cannot be found that way since they are
# loaded at runtime by the Qt framework.
# This function adds a custom post-build step to TARGET to deploy the libraries in the target's
# runtime directory, and an install step that does a similar thing, but deploys them into the
# installation directory. It makes use of utilities provided by Qt (windeployqt on Windows).
# This function currently supports only Windows targets, and it does nothing on other platforms.
function(km_deploy_qt5_for_target TARGET)
	# All the utilities are in the same path as qmake; we get that path through the Qt5::qmake import
	# target.
	if (NOT TARGET Qt5::qmake)
		message(FATAL_ERROR "Cannot find target Qt5::qmake. Please include the Qt5 framework package.")
		return()
	endif()
	get_target_property(QMAKE_IMPORTED_LOCATION Qt5::qmake IMPORTED_LOCATION)
	get_filename_component(QT_DIR "${QMAKE_IMPORTED_LOCATION}" DIRECTORY)

	# Only Windows is currently supported.
	if (WIN32)
		find_program(WINDEPLOYQT_COMMAND windeployqt HINTS "${QT_DIR}" REQUIRED)
		set(
			WINDEPLOYQT_COMMON_OPTIONS
			--verbose 1
			--no-quick-import
			--no-system-d3d-compiler
			--no-compiler-runtime
			--no-webkit2
			--no-angle
			--no-translations
		)

		# Custom post-build step. It allows to run the target without explicitly adding the path to the Qt
		# libraries to the PATH environment variable.
		message(STATUS "Qt libraries will be deployed into output directory for target '${TARGET}'.")
		add_custom_command(
			TARGET "${TARGET}"
			POST_BUILD
			COMMAND "${CMAKE_COMMAND}" -E
				env PATH="${QT_DIR}"
				"${WINDEPLOYQT_COMMAND}"
					${WINDEPLOYQT_COMMON_OPTIONS}
					"$<$<CONFIG:Debug>:--pdb>" # Deploy PDBs for debug builds.
					"$<TARGET_FILE:${TARGET}>"
			COMMENT "Deploying Qt5 runtime into target output directory."
		)

		# Custom install step (only if installing dependencies is enabled). It deploys the Qt libraries into
		# the install location.
		if (OPTION_INSTALL_DEPENDENCIES)
			# We need to invoke windeployqt also when installing. To do so, we use a custom installation code step.
			message(STATUS "Qt libraries will be deployed into install directory for '${TARGET}'.")
			install(CODE "
				# Build the install path where the Qt framework files will be deployed.
				# We can't use the value of CMAKE_INSTALL_FULL_BINDIR because the destination can be relocated
				# when the install command is invoked. We must build it using the value of CMAKE_INSTALL_PREFIX at
				# install time.
				set(INSTALL_FULL_BINDIR \"${CMAKE_INSTALL_BINDIR}\")
				cmake_path(
					ABSOLUTE_PATH INSTALL_FULL_BINDIR
					BASE_DIRECTORY \"\${CMAKE_INSTALL_PREFIX}\"
					NORMALIZE
					OUTPUT_VARIABLE INSTALL_FULL_BINDIR
				)
				# Deploy Qt framework files through windeployqt.
				message(STATUS \"Deploying Qt framework files via windeployqt to install path '\${INSTALL_FULL_BINDIR}'.\")
				execute_process(
					COMMAND \"\${CMAKE_COMMAND}\" -E
						env PATH=\"${QT_DIR}\"
						\"${WINDEPLOYQT_COMMAND}\"
							${WINDEPLOYQT_COMMON_OPTIONS}
							# The install directory is different than the build directory.
							# We still use the target file in the build directory because we can be sure that it exists when we
							# run the command.
							--dir \"\${INSTALL_FULL_BINDIR}\"
							\"$<TARGET_FILE:${TARGET}>\"
					COMMAND_ERROR_IS_FATAL ANY
				)
			" COMPONENT "Runtime")
		endif()
	endif()
endfunction()
