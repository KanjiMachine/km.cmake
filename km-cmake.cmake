#
# @file   km-cmake.cmake
# @author KanjiMachine
# @brief  CMake definitions shared among multiple projects.
#

cmake_minimum_required(VERSION 3.23)

# Ignore this file if included multiple times (e.g. from different sub-projects).
get_property(_KM_CMAKE_VERSION GLOBAL PROPERTY KM_CMAKE_VERSION)
if(_KM_CMAKE_VERSION)
	return()
endif()
# Set the version of this km-cmake module.
# The format is <major>[.<minor>[.<patch>]].
# <major>
#   Major version number; changes to this module that break backward compatibility must bump this number by 1 and reset the <minor> and <patch> to 0.
# <minor>
#   Minor version number; changes to this module that introduce new features without breaking backward compatibility must bump this number by 1 and reset <patch> to 0.
#   If it's 0 and <patch> has been omitted, the it can be omitted.
# <patch>
#   Patch version number; changes to this module that only fix issues in a backward-compatible way without introducing new features must bump this number by 1.
#   If it's 0 then it can be omitted.
set(_KM_CMAKE_VERSION 1.4)
set_property(GLOBAL PROPERTY KM_CMAKE_VERSION "${_KM_CMAKE_VERSION}")
message(DEBUG "Using km-cmake version ${_KM_CMAKE_VERSION}.")
unset(_KM_CMAKE_VERSION)

# Additional debug info that should be printed only once.
message(DEBUG "Target system is '${CMAKE_SYSTEM_NAME}'.")

# Declare a custom target that collects all the CMake scripts provided by this repo.
set(
	KM_CMAKE_TARGET_EXCLUDE_FROM_ALL
	OFF
	CACHE BOOL
	"Do not add the custom target 'km_cmake' to the default build target.\nIf ON and this target is not part of the dependency chain for the project, then it might not appear in the IDE."
)
mark_as_advanced(KM_CMAKE_TARGET_EXCLUDE_FROM_ALL)
if(KM_CMAKE_TARGET_EXCLUDE_FROM_ALL)
	add_custom_target(km_cmake)
else()
	add_custom_target(km_cmake ALL)
endif()
set_target_properties(
	km_cmake PROPERTIES
	PROJECT_LABEL "CMake scripts"
	FOLDER "km"
)
set(
	_KM_CMAKE_SOURCES
	"km-cmake.cmake"
	"km-dependency-provider.cmake"
	"km-package-config-components-only.cmake"
	"km-package-config-core-only.cmake"
	"km-package-config-full.cmake"
)
# Toolchain files are listed in its own directory.
include("${CMAKE_CURRENT_LIST_DIR}/km-toolchains/list.cmake")
list(TRANSFORM _KM_CMAKE_SOURCES PREPEND "${CMAKE_CURRENT_LIST_DIR}/")
target_sources(
	km_cmake
	PRIVATE
	${_KM_CMAKE_SOURCES}
	"${CMAKE_CURRENT_LIST_DIR}/README.md"
)

# Create IDE filters for source files, based on their path.
source_group(
	TREE "${CMAKE_CURRENT_LIST_DIR}"
	PREFIX "CMake files"
	FILES ${_KM_CMAKE_SOURCES}
)
unset(_KM_CMAKE_SOURCES)

# Sensible defaults for the CMAKE_INSTALL_* variables used in the install() command.
include(GNUInstallDirs)
# Helpers for package config generation.
include(CMakePackageConfigHelpers)

# Sensible defaults for CMAKE_*_OUTPUT_DIRECTORY.
# By placing all the target outputs in a common directory, it makes things easier when debugging the projects from the IDE because all the built dependencies are in a common place (no need to set PATH for them).
set(_DEFAULT_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/output/$<CONFIG>")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${_DEFAULT_OUTPUT_DIRECTORY}" CACHE PATH "Default output path for target archive artifacts. Per-config output path can be specified using $<CONFIG>.")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${_DEFAULT_OUTPUT_DIRECTORY}" CACHE PATH "Default output path for target library artifacts. Per-config output path can be specified using $<CONFIG>.")
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${_DEFAULT_OUTPUT_DIRECTORY}" CACHE PATH "Default output path for target runtime artifacts. Per-config output path can be specified using $<CONFIG>.")
set(CMAKE_PDB_OUTPUT_DIRECTORY "${_DEFAULT_OUTPUT_DIRECTORY}" CACHE PATH "Default output path for target PDB artifacts. Per-config output path can be specified using $<CONFIG>.")
unset(_DEFAULT_OUTPUT_DIRECTORY)

# Add a postfix to DEBUG builds by default.
# It allows to install both DEBUG and RELEASE artifacts (the typical configurations) on the same location.
set(CMAKE_DEBUG_POSTFIX "-d" CACHE STRING "Default postfix for target artifacts produced in DEBUG configuration.")

# Some systems (e.g. Cygwin) don't support RUNTIME_DEPENDENCY_SET in the install() command, so we need to leave that out.
# This is also true if we're cross-compiling from a system that doesn't support it (e.g. Cygwin -> Windows).
set(SYSTEMS_SUPPORTING_INSTALL_RUNTIME_DEPENDENCIES "Windows" "Darwin" "Linux")
if(NOT CMAKE_CROSSCOMPILING AND CMAKE_HOST_SYSTEM_NAME IN_LIST SYSTEMS_SUPPORTING_INSTALL_RUNTIME_DEPENDENCIES)
	option(
		OPTION_INSTALL_DEPENDENCIES
		"Install dependencies together with the built targets.\nUseful when deploying targets into environments where it's common practice to provide all of them in a single place (e.g. Windows or any other OS without a default package manager)."
		OFF
	)
else()
	# Run-time dependency installation is not supported on this platform.
	set(
		OPTION_INSTALL_DEPENDENCIES
		OFF
		CACHE INTERNAL
		"[Forced OFF due to platform and/or configuration not supporting it]\nInstall dependencies together with the built targets.\nThis is useful when deploying targets into environments where it's common practice to provide all of them in a single place (e.g. Windows or any other OS without a default package manager)."
		FORCE # Needed, otherwise the value is not overridden if it was declared as non-internal before (e.g. if provided from the command line).
	)
endif()

# Use this function to express the version of 'km-cmake' that your project intends to use.
# This should be done as soon as the module has been included, as it's one of the few functions guaranteed to be always defined regardless of the available version.
# Full synopsis: km_cmake_check_version(<version>)
# <version>
#   The version that the including list file requires. If the version of this km-cmake module is not compatible, then a fatal error occurs.
function(km_cmake_check_version VERSION)
	get_property(_KM_CMAKE_VERSION GLOBAL PROPERTY KM_CMAKE_VERSION)
	if(_KM_CMAKE_VERSION VERSION_LESS VERSION)
		message(FATAL_ERROR "The list file '${CMAKE_CURRENT_LIST_FILE}' requires 'km-cmake' version ${VERSION}, but the available version is ${_KM_CMAKE_VERSION} which is older. Please update 'km-cmake' to a more recent version.")
	endif()
	# Major version must match, as it breaks backward compatibility.
	string(REGEX MATCH "^[^.]+" _KM_CMAKE_VERSION_MAJOR "${_KM_CMAKE_VERSION}")
	string(REGEX MATCH "^[^.]+" _VERSION_MAJOR "${VERSION}")
	if(NOT _KM_CMAKE_VERSION_MAJOR EQUAL _VERSION_MAJOR)
		message(FATAL_ERROR "The list file '${CMAKE_CURRENT_LIST_FILE}' requires 'km-cmake' version ${VERSION}, but the available version is ${_KM_CMAKE_VERSION} which is not compatible due to different major version. Please upgrade the list file to the current 'km-cmake' version or use an older version of 'km-cmake'.")
	endif()
endfunction()

# Function that provides a convenient way to define the API macro for a library target.
# The function generates a proper C++ API macro according to target platform and configuration (e.g. Windows/Linux/Cygwin, shared/static library etc.).
# Full synopsis: km_define_api_macro(<target> <macro-name>)
# <target>
#   The CMake target for which the API macro will be defined.
# <macro-name>
#   The API macro name.
function(km_define_api_macro TARGET MACRO_NAME)
	get_target_property(LIBRARY_TYPE "${TARGET}" TYPE)
	message(DEBUG "Target '${TARGET}' is of type '${LIBRARY_TYPE}'.")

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

# Augmented version of the CMake command 'install(TARGETS)'.
# Other than calling the aforementioned command, it takes care of the following:
# - Generate export information for the target. It makes it possible to use the export name for target dependencies, regardless of whether the target is actually built as part of the project or not.
# - Allows to specify the 'find_package()' component that the target belongs to. If no component is specified, then the target will belong to the "core" and will be always available after any successful 'find_package()' call.
# - Install run-time dependencies according to OPTION_INSTALL_DEPENDENCIES.
# The PDB files are installed only when using the MSVC compiler.
# Full synopsis: km_install_target(<target> [EXPORT_NAME <export-name> [COMPONENT <component-name>]])
# <target>
#   The target to generate install rules for.
# EXPORT_NAME <export-name>
#   If this optional argument is specified, then the target will be also exported, and <export-name> will be the name of the generated imported target.
#   The target's EXPORT_NAME property will be set to this value.
#   An alias target named <export-name> will be defined; it allows depending targets to reference the installed target through its export name, regardless of whether it was built or imported.
#   Note: km_install_target() is not sufficient alone in order to import the installed target from external projects; calling km_generate_package_config() in the project's list file is required in order to generate and install the config files.
# COMPONENT <component-name>
#   If this optional argument is specified together with EXPORT_NAME, then the target will be exported as part of the component <component-name> instead of being a core target.
#   In order for external projects to use this target, they must specify the component in the find_package() call for this project; on the other side, core targets are always available when the package is included via find_package().
function(km_install_target TARGET)

	set(OPTIONS)
	set(ONE_VALUE_ARGS EXPORT_NAME COMPONENT)
	set(MULTI_VALUE_ARG)
	cmake_parse_arguments(PARAM "${OPTIONS}" "${ONE_VALUE_ARGS}" "${MULTI_VALUE_ARGS}" ${ARGN})
	if(PARAM_UNPARSED_ARGUMENTS OR PARAM_KEYWORDS_MISSING_VALUES)
		message(FATAL_ERROR "km_install_target(): Invalid arguments.")
	endif()

	if(PARAM_EXPORT_NAME)
		# Install and export the target.
		set_property(
			TARGET "${TARGET}"
			PROPERTY EXPORT_NAME "${PARAM_EXPORT_NAME}"
		)

		if(PARAM_COMPONENT)
			# Export as component target.
			set(_EXPORT_NAME "${PROJECT_NAME}-component-${PARAM_COMPONENT}")
			set(_EXPORT_MESSAGE_WHERE "target within the component '${PARAM_COMPONENT}'")
		else()
			# Export as core target.
			set(_EXPORT_NAME "${PROJECT_NAME}-core")
			set(_EXPORT_MESSAGE_WHERE "core target")
		endif()

		set(_EXPORT_ARGS EXPORT "${_EXPORT_NAME}")
		set(_EXPORT_MESSAGE " and exported as '${PARAM_EXPORT_NAME}', a ${_EXPORT_MESSAGE_WHERE}")
	else()
		# Install the target, but don't export it.
		set(_EXPORT_ARGS "")
		set(_EXPORT_MESSAGE ", but it won't be exported")
	endif()

	if(OPTION_INSTALL_DEPENDENCIES)
		# Install runtime dependencies as well.
		if(CMAKE_SYSTEM_NAME STREQUAL "Windows")
			# As of CMake 3.21, the command install(RUNTIME_DEPENDENCIES) doesn't stop the dependency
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

		set(_RUNTIME_DEPENDENCIES_ARGS RUNTIME_DEPENDENCIES ${PER_TARGET_ENVIRONMENT_PARAMS})
		set(_RUNTIME_DEPENDENCIES_MESSAGE " with its run-time dependencies")
	else()
		set(_RUNTIME_DEPENDENCIES_ARGS "")
		set(_RUNTIME_DEPENDENCIES_MESSAGE "")
	endif()

	install(
		TARGETS "${TARGET}"
		${_EXPORT_ARGS}
		${_RUNTIME_DEPENDENCIES_ARGS}
		ARCHIVE
			COMPONENT "Development"
		LIBRARY
			COMPONENT "Runtime"
		RUNTIME
			COMPONENT "Runtime"
		FILE_SET HEADERS
			COMPONENT "Development"
	)

	# Until there's a better way to detect if PDBs are supported by the generator/toolchain, we keep this bit MSVC-specific.
	if (MSVC)
		# PDB files are not installed by install(TARGETS), so we issue a separate command for that.
		get_property(
			_TYPE
			TARGET "${TARGET}"
			PROPERTY TYPE
		)
		set(_TYPES_WITH_PDB EXECUTABLE SHARED_LIBRARY MODULE_LIBRARY)
		if(_TYPE IN_LIST _TYPES_WITH_PDB)
			install(
				FILES "$<TARGET_PDB_FILE:${TARGET}>"
				DESTINATION "${CMAKE_INSTALL_BINDIR}"
				COMPONENT "Runtime"
				OPTIONAL
			)
		endif()
		unset(_TYPES_WITH_PDB)
		unset(_TYPE)
	endif()

	if(PARAM_EXPORT_NAME)
		# Generate an alias target for the export name.
		get_target_property(_TARGET_TYPE "${TARGET}" TYPE)
		if(_TARGET_TYPE STREQUAL "EXECUTABLE")
			# Create an executable alias.
			add_executable("${PARAM_EXPORT_NAME}" ALIAS "${TARGET}")
		else()
			# Create a library alias.
			add_library("${PARAM_EXPORT_NAME}" ALIAS "${TARGET}")
		endif()

		# Mark the component or the core as exported (for km_install_package_config()).
		if(PARAM_COMPONENT)
			get_property(
				_COMPONENTS
				DIRECTORY "${PROJECT_SOURCE_DIR}"
				PROPERTY KM_EXPORT_COMPONENTS
			)
			if(NOT PARAM_COMPONENT IN_LIST _COMPONENTS)
				set_property(
					DIRECTORY "${PROJECT_SOURCE_DIR}"
					APPEND PROPERTY KM_EXPORT_COMPONENTS "${PARAM_COMPONENT}"
				)
			endif()
		else()
			set_property(
				DIRECTORY "${PROJECT_SOURCE_DIR}"
				PROPERTY KM_EXPORT_CORE TRUE
			)
		endif()
	endif()

	message(STATUS "Target '${TARGET}' will be installed${_RUNTIME_DEPENDENCIES_MESSAGE}${_EXPORT_MESSAGE}.")

endfunction()

# Install a custom script file as part of the current project's package.
# The CMake script will be automatically included when package is found by 'find_package()'.
# The script will be automatically included for the current project.
# The argument file is processed through 'configure_file()' with @ONLY, and the generated file will be placed in the build tree.
# An install rule for the generated file is produced.
# When writing a script file that will be installed through this command, please note the following:
# - The script file can use @VAR@ syntax to substitute variables at configure time (useful to embed constants generated by the configure process).
# - Avoid referring to other files through paths built by appending to CMAKE_CURRENT_LIST_DIR, since the script file is NOT executed from its original location.
# - Non-cache variables won't be visible outside the script itself, since it's included inside a function scope; avoid PARENT_SCOPE as well, since it might be unreliable.
# Full synopsis: km_install_cmake_script(<script-file> [COMPONENT <component-name>])
# <script-file>
#   Path to the CMake script file to configure and install.
# COMPONENT <component-name>
#   If this optional argument is specified, then the script file will be exported as part of the component <component-name> (it's not part of the package core).
#   In order for external projects to access the content of this script, they must specify the component in the find_package() call for this project; on the other side, core scripts are always included when the package is included via find_package().
function(km_install_cmake_script SCRIPT_FILE)

	set(OPTIONS)
	set(ONE_VALUE_ARGS COMPONENT)
	set(MULTI_VALUE_ARG)
	cmake_parse_arguments(PARAM "${OPTIONS}" "${ONE_VALUE_ARGS}" "${MULTI_VALUE_ARGS}" ${ARGN})
	if(PARAM_UNPARSED_ARGUMENTS OR PARAM_KEYWORDS_MISSING_VALUES)
		message(FATAL_ERROR "km_install_cmake_script(): Invalid arguments.")
	endif()

	cmake_path(
		ABSOLUTE_PATH SCRIPT_FILE
		NORMALIZE
		OUTPUT_VARIABLE _SCRIPT_FILE
	)
	if(NOT EXISTS "${_SCRIPT_FILE}")
		message(FATAL_ERROR "km_install_cmake_script(): Script file '${SCRIPT_FILE}' not found (looking for '${_SCRIPT_FILE}').")
	endif()

	# Determine the package name.
	set(_PACKAGE_NAME "${PROJECT_NAME}")
	if(DEFINED KM_PACKAGE_CONFIG_SUFFIX_${PROJECT_NAME})
		# Append project-specific suffix.
		set(_PACKAGE_NAME "${_PACKAGE_NAME}${KM_PACKAGE_CONFIG_SUFFIX_${PROJECT_NAME}}")
	elseif(DEFINED KM_PACKAGE_CONFIG_SUFFIX)
		# Append generic suffix.
		set(_PACKAGE_NAME "${_PACKAGE_NAME}${KM_PACKAGE_CONFIG_SUFFIX}")
	endif()
	set(_INSTALL_TREE_DESTINATION "lib/cmake/${_PACKAGE_NAME}/scripts")
	set(_BUILD_TREE_DESTINATION "${CMAKE_BINARY_DIR}/export/${_PACKAGE_NAME}-scripts")

	# Put the script file in the proper sub-directory.
	get_filename_component(_SCRIPT_FILE_NAME "${_SCRIPT_FILE}" NAME)
	if(PARAM_COMPONENT)
		set(_SCRIPT_FILE_SUBDIR "component-${PARAM_COMPONENT}")
	else()
		set(_SCRIPT_FILE_SUBDIR "core")
	endif()
	configure_file(
		"${_SCRIPT_FILE}"
		"${_BUILD_TREE_DESTINATION}/${_SCRIPT_FILE_SUBDIR}/${_SCRIPT_FILE_NAME}"
		FILE_PERMISSIONS OWNER_READ OWNER_EXECUTE GROUP_READ GROUP_EXECUTE WORLD_READ
		@ONLY
	)
	install(
		FILES "${_BUILD_TREE_DESTINATION}/${_SCRIPT_FILE_SUBDIR}/${_SCRIPT_FILE_NAME}"
		DESTINATION "${_INSTALL_TREE_DESTINATION}/${_SCRIPT_FILE_SUBDIR}"
		PERMISSIONS OWNER_READ OWNER_EXECUTE GROUP_READ GROUP_EXECUTE WORLD_READ
		COMPONENT "Development"
	)

	# Mark the component or the core as exported (for km_install_package_config()).
	if(PARAM_COMPONENT)
		get_property(
			_COMPONENTS
			DIRECTORY "${PROJECT_SOURCE_DIR}"
			PROPERTY KM_EXPORT_COMPONENTS
		)
		if(NOT PARAM_COMPONENT IN_LIST _COMPONENTS)
			set_property(
				DIRECTORY "${PROJECT_SOURCE_DIR}"
				APPEND PROPERTY KM_EXPORT_COMPONENTS "${PARAM_COMPONENT}"
			)
		endif()
	else()
		set_property(
			DIRECTORY "${PROJECT_SOURCE_DIR}"
			PROPERTY KM_EXPORT_CORE TRUE
		)
	endif()

	include("${_BUILD_TREE_DESTINATION}/${_SCRIPT_FILE_SUBDIR}/${_SCRIPT_FILE_NAME}")

endfunction()

# Generate package config files for the current project.
# It's an augmented version of `install(EXPORT)`. The following additional files are generated:
# - The package-level config file.
# - The core config file that collects all the "core" targets (the targets that don't belong to any component).
# - Per-component config files, one for each component defined by the previous `km_install_target()` calls and that includes all the targets exported as part of that component.
# Call this function at the very end of the project `CMakeLists.txt` file, because only the targets that have been processed via `km_install_target()` BEFORE this function is called will be properly handled.
# It's possible to customize the package name with the CMake variable 'KM_PACKAGE_CONFIG_SUFFIX', or on a per-project basis with the CMake variable 'KM_PACKAGE_CONFIG_SUFFIX_<project>', where <project> is the project name supplied to the 'project()' call.
# KM_PACKAGE_CONFIG_SUFFIX
#   Suffix appended to a project's name to determine its name as exported package. The suffix is applied to every project.
# KM_PACKAGE_CONFIG_SUFFIX_<project>
#   Same as KM_PACKAGE_CONFIG_SUFFIX, but the suffix is applied only to the project named <project>. This variable takes precedence over KM_PACKAGE_CONFIG_SUFFIX.
# The generated config files comes in 2 flavors: install-tree and build-tree.
# - Install-tree config files are used to import the project package from the install tree. Rules for installing those files in the correct destination will be generated.
# - Build-tree config are similar to install-tree config files, but they specifically for the current build tree. Those files are generated inside an "export" subdirectory under the root binary tree and won't be installed.
# Full synopsis: km_generate_package_config()
function(km_generate_package_config)

	# Determine the package name.
	set(_PACKAGE_NAME "${PROJECT_NAME}")
	if(DEFINED KM_PACKAGE_CONFIG_SUFFIX_${PROJECT_NAME})
		# Append project-specific suffix.
		set(_PACKAGE_NAME "${_PACKAGE_NAME}${KM_PACKAGE_CONFIG_SUFFIX_${PROJECT_NAME}}")
	elseif(DEFINED KM_PACKAGE_CONFIG_SUFFIX)
		# Append generic suffix.
		set(_PACKAGE_NAME "${_PACKAGE_NAME}${KM_PACKAGE_CONFIG_SUFFIX}")
	endif()

	# Determine how to generate the package config file.
	get_property(
		_EXPORT_CORE
		DIRECTORY "${PROJECT_SOURCE_DIR}"
		PROPERTY KM_EXPORT_CORE
	)
	get_property(
		_EXPORT_COMPONENTS
		DIRECTORY "${PROJECT_SOURCE_DIR}"
		PROPERTY KM_EXPORT_COMPONENTS
	)
	if(_EXPORT_CORE AND _EXPORT_COMPONENTS)
		set(_PACKAGE_CONFIG_PROTOTYPE_SUFFIX "full")
		message(STATUS "Exporting core and component targets for project '${PROJECT_NAME}' as package '${_PACKAGE_NAME}'.")
	elseif(_EXPORT_CORE)
		set(_PACKAGE_CONFIG_PROTOTYPE_SUFFIX "core-only")
		message(STATUS "Exporting core targets for project '${PROJECT_NAME}' as package '${_PACKAGE_NAME}'.")
	elseif(_EXPORT_COMPONENTS)
		set(_PACKAGE_CONFIG_PROTOTYPE_SUFFIX "components-only")
		message(STATUS "Exporting component targets for project '${PROJECT_NAME}' as package '${_PACKAGE_NAME}'.")
	else()
		# Nothing to export. Stop here.
		message(STATUS "Nothing to export for project '${PROJECT_NAME}'.")
		return()
	endif()

	set(_INSTALL_TREE_DESTINATION "lib/cmake/${_PACKAGE_NAME}")
	set(_BUILD_TREE_DESTINATION "${CMAKE_BINARY_DIR}/export")

	# Generate install-tree and build-tree package config files.
	set(KM_PACKAGE_NAME "${_PACKAGE_NAME}")
	set(KM_PACKAGE_SCRIPTS_DIR "scripts")
	configure_package_config_file(
		"${CMAKE_CURRENT_FUNCTION_LIST_DIR}/km-package-config-${_PACKAGE_CONFIG_PROTOTYPE_SUFFIX}.cmake"
		"${PROJECT_BINARY_DIR}/${_PACKAGE_NAME}-config.cmake"
		INSTALL_DESTINATION "${_INSTALL_TREE_DESTINATION}"
		NO_SET_AND_CHECK_MACRO
	)
	set(KM_PACKAGE_SCRIPTS_DIR "${_PACKAGE_NAME}-scripts")
	configure_package_config_file(
		"${CMAKE_CURRENT_FUNCTION_LIST_DIR}/km-package-config-${_PACKAGE_CONFIG_PROTOTYPE_SUFFIX}.cmake"
		"${_BUILD_TREE_DESTINATION}/${_PACKAGE_NAME}-config.cmake"
		INSTALL_DESTINATION "${_BUILD_TREE_DESTINATION}"
		NO_SET_AND_CHECK_MACRO
	)
	unset(KM_PACKAGE_SCRIPTS_DIR)
	unset(KM_PACKAGE_NAME)

	# Create an install rule for the install-tree package config file.
	install(
		FILES
			"${PROJECT_BINARY_DIR}/${_PACKAGE_NAME}-config.cmake"
		DESTINATION "${_INSTALL_TREE_DESTINATION}"
	)

	if (_EXPORT_CORE)
		# Generate install-tree and build-tree config files to import the core targets.
		install(
			EXPORT "${PROJECT_NAME}-core"
			DESTINATION "${_INSTALL_TREE_DESTINATION}"
			FILE "${_PACKAGE_NAME}-core.cmake"
		)
		export(
			EXPORT "${PROJECT_NAME}-core"
			FILE "${_BUILD_TREE_DESTINATION}/${_PACKAGE_NAME}-core.cmake"
		)
	endif()

	foreach(_COMPONENT IN LISTS _EXPORT_COMPONENTS)
		# Generate install-tree and build-tree config files to import the component targets.
		install(
			EXPORT "${PROJECT_NAME}-component-${_COMPONENT}"
			DESTINATION "${_INSTALL_TREE_DESTINATION}"
			FILE "${_PACKAGE_NAME}-component-${_COMPONENT}.cmake"
		)
		export(
			EXPORT "${PROJECT_NAME}-component-${_COMPONENT}"
			FILE "${_BUILD_TREE_DESTINATION}/${_PACKAGE_NAME}-component-${_COMPONENT}.cmake"
		)
	endforeach()

endfunction()

# This function helps deploying Qt libraries used by a target.
# 'km_install_target()' is not sufficient for targets that use the Qt framework, as it doesn't handle Qt plugins.
# A custom post-build step is added to the target to deploy the Qt dependencies in the target's build tree.
# It also adds an install step that does a similar thing in the installation tree.
# This function employs tools from the Qt framework (e.g. 'windeployqt' on Windows).
# Windows is currently the only supported target platform; nothing happens on other platforms.
# This function is specifically for Qt5. Currently, there's no equivalent version for Qt6.
# Full synopsis: km_deploy_qt5_for_target(<target>)
# <target>
#   The target for which Qt5 dependencies will be deployed.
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

# Inform CMake that the source files are encoded by default in UTF-8.
# This is a macro, not a function.
# Full synopsis: km_sources_use_utf8_by_default(<language>...)
# <language>
#   The language that this setting is applied to.
#   Any language supported by the 'project()' command can be supplied here.
#   More than one language can be specified.
macro(km_sources_use_utf8_by_default)
	if("x${ARGV}x" STREQUAL "xx")
		message(FATAL_ERROR "km_sources_use_utf8_by_default(): No language specified.")
	endif()

	foreach(_LANGUAGE "${ARGV}")
		add_compile_options(
			"$<$<COMPILE_LANG_AND_ID:${_LANGUAGE},MSVC>:/source-charset:utf-8>"
			"$<$<COMPILE_LANG_AND_ID:${_LANGUAGE},Clang,GNU>:-finput-charset=utf-8>"
		)
	endforeach()

	message(STATUS "Sources in directory '${CMAKE_CURRENT_SOURCE_DIR}' and below are by default encoded in UTF-8. This applies to the following languages: ${ARGV}.")
endmacro()

# Request the compiler to encode narrow string literals in UTF-8.
# This is a macro, not a function.
# Full synopsis: km_narrow_literals_use_utf8(<language>...)
# <language>
#   The language that this setting is applied to.
#   Any language supported by the 'project()' command can be supplied here.
#   More than one language can be specified.
macro(km_narrow_literals_use_utf8)
	if("x${ARGV}x" STREQUAL "xx")
		message(FATAL_ERROR "km_narrow_literals_use_utf8(): No language specified.")
	endif()

	foreach(_LANGUAGE "${ARGV}")
		add_compile_options(
			"$<$<COMPILE_LANG_AND_ID:${_LANGUAGE},MSVC>:/execution-charset:utf-8>"
			"$<$<COMPILE_LANG_AND_ID:${_LANGUAGE},Clang,GNU>:-fexec-charset=utf-8>"
		)
	endforeach()

	message(STATUS "Targets in directory '${CMAKE_CURRENT_SOURCE_DIR}' and below will use UTF-8 for narrow literals. This applies to the following languages: ${ARGV}.")
endmacro()

function(_km_normalize_module_option_value VALUE OUTPUT_VAR EXECUTABLE)
	string(TOUPPER "${VALUE}" _VALUE)
	set(_IGNORE_VALUES "EXCLUDE" "OFF" "FALSE")
	if(EXECUTABLE)
		set(_INCLUDE_VALUES "INCLUDE" "ON" "TRUE")
	else()
		set(_INCLUDE_VALUES "AUTO" "INCLUDE" "ON" "TRUE")
	endif()
	if("${_VALUE}" IN_LIST _IGNORE_VALUES)
		set("${OUTPUT_VAR}" "EXCLUDE" PARENT_SCOPE)
	elseif("${_VALUE}" IN_LIST _INCLUDE_VALUES)
		set("${OUTPUT_VAR}" "INCLUDE" PARENT_SCOPE)
	elseif(NOT EXECUTABLE AND "${_VALUE}" STREQUAL "SHARED")
		set("${OUTPUT_VAR}" "SHARED" PARENT_SCOPE)
	elseif(NOT EXECUTABLE AND "${_VALUE}" STREQUAL "STATIC")
		set("${OUTPUT_VAR}" "STATIC" PARENT_SCOPE)
	else()
		message(FATAL_ERROR "km_module_option(): Invalid module option value '${VALUE}'.")
	endif()
endfunction()

# Declare a CMake cache option that governs the inclusion of a module within the build process.
# Use this function if you want to make part of your project an optional module.
# How the module is actually defined and included is up to the project; the cache variable should be used as discriminant in the process.
# Full synopsis: km_module_option(<name> <default-value> [EXECUTABLE] [DESCRIPTION <description>] [OUTPUT_VAR <output-var-name>])
# <name>
#   Name of the option. A CMake cache entry with this exact name will be created.
# <default-value>
#   The default value of the option. It must be one of the following:
#     EXCLUDE, OFF, FALSE
#       The module is excluded from the build.
#     AUTO, INCLUDE, ON, TRUE
#       The module is included in the build.
#       BUILD_SHARED_LIBS should be honoured when building the module.
#       If EXECUTABLE is SET, then AUTO is not a valid value, but INCLUDE, ON and TRUE are valid.
#     SHARED
#       The module is included in the build.
#       The module should be built as shared library regardless of the value of BUILD_SHARED_LIBS.
#       This option is not included if EXECUTABLE is set.
#     STATIC
#       The module is included in the build.
#       The module should be built as static library regardless of the value BUILD_SHARED_LIBS.
#       This option is not included if EXECUTABLE is set.
# EXECUTABLE
#   If present, then option values that are not meaningful for executables will be omitted and not considered valid.
# DESCRIPTION <description>
#   Optional description for the cache variable.
# OUTPUT_VAR <output-var-name>
#   If present, then the following variables will be set in the caller's scope:
#     <output-var-name>_ENABLED
#       BOOL variable set to ON if the module is enabled by the cache option (either AUTO, INCLUDE, ON, TRUE, SHARED or STATIC).
#     <output-var-name>_LIBRARY_TYPE
#       The library type that should be chosen when building the module.
#       This variable is set only if the module is enabled by the cache option and EXECUTABLE is absent.
#       It's set to STATIC if the cache option is STATIC.
#       It's set to SHARED if the cache option is SHARED.
#       It's set to an empty string in any other case.
function(km_module_option NAME DEFAULT_VALUE)
	set(OPTIONS EXECUTABLE)
	set(ONE_VALUE_ARGS DESCRIPTION OUTPUT_VAR)
	set(MULTI_VALUE_ARG)
	cmake_parse_arguments(PARAM "${OPTIONS}" "${ONE_VALUE_ARGS}" "${MULTI_VALUE_ARGS}" ${ARGN})
	if(PARAM_UNPARSED_ARGUMENTS OR PARAM_KEYWORDS_MISSING_VALUES)
		message(FATAL_ERROR "km_module_option(): Invalid arguments.")
	endif()
	_km_normalize_module_option_value("${DEFAULT_VALUE}" _DEFAULT_VALUE "${PARAM_EXECUTABLE}")
	set("${NAME}" "${_DEFAULT_VALUE}" CACHE STRING "${PARAM_DESCRIPTION}")
	if(PARAM_EXECUTABLE)
		set(_STRINGS "EXCLUDE" "INCLUDE")
	else()
		set(_STRINGS "EXCLUDE" "AUTO" "SHARED" "STATIC")
	endif()
	set_property(
		CACHE "${NAME}"
		PROPERTY STRINGS ${_STRINGS}
	)
	_km_normalize_module_option_value("$CACHE{${NAME}}" _VALUE "${PARAM_EXECUTABLE}")
	if(DEFINED PARAM_OUTPUT_VAR)
		unset("${PARAM_OUTPUT_VAR}_LIBRARY_TYPE" PARENT_SCOPE)
		if("${_VALUE}" STREQUAL "EXCLUDE")
			set("${PARAM_OUTPUT_VAR}_ENABLED" OFF PARENT_SCOPE)
		elseif("${_VALUE}" STREQUAL "INCLUDE")
			set("${PARAM_OUTPUT_VAR}_ENABLED" ON PARENT_SCOPE)
			if(NOT PARAM_EXECUTABLE)
				set("${PARAM_OUTPUT_VAR}_LIBRARY_TYPE" "" PARENT_SCOPE)
			endif()
		elseif("${_VALUE}" STREQUAL "SHARED")
			set("${PARAM_OUTPUT_VAR}_ENABLED" ON PARENT_SCOPE)
			if(NOT PARAM_EXECUTABLE)
				set("${PARAM_OUTPUT_VAR}_LIBRARY_TYPE" "SHARED" PARENT_SCOPE)
			endif()
		elseif("${_VALUE}" STREQUAL "STATIC")
			set("${PARAM_OUTPUT_VAR}_ENABLED" ON PARENT_SCOPE)
			if(NOT PARAM_EXECUTABLE)
				set("${PARAM_OUTPUT_VAR}_LIBRARY_TYPE" "STATIC" PARENT_SCOPE)
			endif()
		endif()
	endif()
endfunction()
