#
# @file   km-dependency-provider.cmake
# @author KanjiMachine
# @brief  Custom dependency provider.
#
# This file defines and registers a dependency provider that allows to integrate specific dependencies added via find_package() into the project itself.
# For a dependency <dep>, if the CMake variable KM_DEPENDENCY_<dep>_SOURCE_PATH is defined, then <dep> will be integrated in the project's build system, making its
# targets available to the build system; those targets are not built by default unless they are dependencies of the main project's targets.
# To use this file, add its path to the CMake variable CMAKE_PROJECT_TOP_LEVEL_INCLUDES.

# cmake_language(SET_DEPENDENCY_PROVIDER) requires 3.24.
cmake_minimum_required(VERSION 3.24)

# If the source files are version controlled with git, then we can check that the dependencies have the correct "version".
find_package(Git QUIET)

# Declare a project-level dependency between this project and a specific version of a specific package.
# You can specify the package version in the following ways:
# - Git commit: Hash of a commit in the dependent package's git repository. The package's git repository must be checked out locally and its HEAD must point to the requested commit, otherwise a dependency failure will be issued.
# Full synopsis: km_dependency(<name> <type> <version>)
# <name>
#   Name of the package that this project depends on.
# <type>
#   How the dependency's version is expressed. The following values are supported:
#     GIT_COMMIT
#       Express dependency to a specific commit in the dependent package's git repository.
#       <version> defines the hash of the git commit.
# <version>
#   The dependency's requested version. Its meaning depends on <type>.
# If TYPE is GIT_COMMIT, then VERSION should contain the git commit's full hash for the dependent package; the dependency will not be loaded if the commit doesn't match.
function(km_dependency NAME TYPE VERSION)
	string(TOUPPER "${TYPE}" TYPE)
	if(TYPE STREQUAL "GIT_COMMIT")
		string(TOLOWER "${VERSION}" COMMIT_HASH)
		set("_DEP_${NAME}_GIT_COMMIT" "${COMMIT_HASH}" PARENT_SCOPE)
	else()
		message(SEND_ERROR "km_dependency(): TYPE '${TYPE}' not supported; the dependency '${NAME}' will be ignored.")
	endif()
endfunction()

# Check that the given commit hash matches the value written in the deps file for the given dependency.
# The output var will be set to TRUE if matches, FALSE otherwise.
# This is an internal function.
function(_km_check_dependency_commit_hash DEPENDENCY_NAME DEPENDENCY_COMMIT_HASH)
	# Process the deps file if available.
	include("${PROJECT_SOURCE_DIR}/${PROJECT_NAME}.deps" OPTIONAL)

	if(DEFINED _DEP_${DEPENDENCY_NAME}_GIT_COMMIT)
		# The dependency is listed in the deps file with a git commit. Verify that the commit hash matches.
		string(TOLOWER "${DEPENDENCY_COMMIT_HASH}" COMMIT_HASH)
		if (NOT _DEP_${DEPENDENCY_NAME}_GIT_COMMIT STREQUAL "${COMMIT_HASH}")
			# Commit hash mismatch.
			message(FATAL_ERROR "_km_check_dependency_commit_hash(): Commit ${_DEP_${DEPENDENCY_NAME}_GIT_COMMIT} is required for dependency '${DEPENDENCY_NAME}', but HEAD points to ${COMMIT_HASH}. Please check out the correct commit in the dependency's workspace, then re-run CMake.'")
		endif()
	endif()
endfunction()

# Custom dependency provider.
macro(_km_provide_dependency METHOD PACKAGE_NAME)
	# Only FIND_PACKAGE is supported.
	if(NOT "${METHOD}" STREQUAL "FIND_PACKAGE")
		message(FATAL_ERROR "_km_provide_dependency() has been invoked with a method (${METHOD}) that is not FIND_PACKAGE. This is not supported.")
	endif()

	if(KM_DEPENDENCY_${PACKAGE_NAME}_SOURCE_PATH)
		if(GIT_FOUND)
			# Git is available.
			# Check if the provided path points to a git working tree.
			execute_process(
				COMMAND
					"${GIT_EXECUTABLE}"
					rev-parse
					--is-inside-work-tree
				WORKING_DIRECTORY "${KM_DEPENDENCY_${PACKAGE_NAME}_SOURCE_PATH}"
				RESULT_VARIABLE IS_GIT_DIRECTORY
				OUTPUT_QUIET
				ERROR_QUIET
				COMMAND_ECHO NONE
			)
			if("${IS_GIT_DIRECTORY}" STREQUAL "0")
				# The directory is a git workspace. Get the HEAD commit.
				execute_process(
					COMMAND
					"${GIT_EXECUTABLE}"
						rev-parse
						HEAD
					WORKING_DIRECTORY "${KM_DEPENDENCY_${PACKAGE_NAME}_SOURCE_PATH}"
					OUTPUT_VARIABLE HEAD_COMMIT
					ERROR_QUIET
					COMMAND_ECHO NONE
					OUTPUT_STRIP_TRAILING_WHITESPACE
				)
				if("${HEAD_COMMIT}" STREQUAL "")
					# Failed to get HEAD commit.
					message(FATAL_ERROR "_km_provide_dependency(): Failed to get HEAD commit for git workspace '${KM_DEPENDENCY_${PACKAGE_NAME}_SOURCE_PATH}'.")
				endif()
				message(STATUS "HEAD of workspace for dependency '${PACKAGE_NAME}' points to commit ${HEAD_COMMIT}.")

				# Check that the commit hash matches.
				_km_check_dependency_commit_hash("${PACKAGE_NAME}" "${HEAD_COMMIT}")
			endif()
		endif()

		# Check if the package has been already integrated, to avoid including it twice.
		get_property(PACKAGE_IMPORTED GLOBAL PROPERTY "KM_DEPENDENCY_${PACKAGE_NAME}")
		if(NOT PACKAGE_IMPORTED)
			set_property(GLOBAL PROPERTY "KM_DEPENDENCY_${PACKAGE_NAME}" ON)
			# Integrate the package as part of this project. All the targets defined by the project won't be
			# built by default unless they're an actual dependency of at least one target in the main project.
			message(STATUS "Integrating external dependency '${PACKAGE_NAME}' into the current project.")
			add_subdirectory("${KM_DEPENDENCY_${PACKAGE_NAME}_SOURCE_PATH}" "${CMAKE_BINARY_DIR}/dependencies/${PACKAGE_NAME}" EXCLUDE_FROM_ALL)
		endif()

		# Mark the package as found for find_package().
		# The components check might set it to FALSE later.
		set("${PACKAGE_NAME}_FOUND" TRUE)

		set(_OPTIONS REQUIRED)
		set(_ONE_VALUE_ARGS "")
		set(_MULTI_VALUE_ARGS COMPONENTS OPTIONAL_COMPONENTS)
		cmake_parse_arguments(PARAM "${_OPTIONS}" "${_ONE_VALUE_ARGS}" "${_MULTI_VALUE_ARGS}" ${ARGN})
		unset(_MULTI_VALUE_ARGS)
		unset(_ONE_VALUE_ARGS)
		unset(_OPTIONS)

		get_property(
			_EXPORT_COMPONENTS
			DIRECTORY "${KM_DEPENDENCY_${PACKAGE_NAME}_SOURCE_PATH}"
			PROPERTY KM_EXPORT_COMPONENTS
		)
		# Check required components.
		foreach(_COMPONENT IN LISTS PARAM_COMPONENTS)
			if(_COMPONENT IN_LIST _EXPORT_COMPONENTS)
				set("${PACKAGE_NAME}_${_COMPONENT}_FOUND" TRUE)
			else()
				# Component not found.
				set("${PACKAGE_NAME}_${_COMPONENT}_FOUND" FALSE)
				set("${PACKAGE_NAME}_FOUND" FALSE)
				if(PARAM_REQUIRED)
					message(FATAL_ERROR "Project '${PROJECT_NAME}' requires component '${_COMPONENT}' from package '${PACKAGE_NAME}'. The package has been integrated into the depending project, but the required component hasn't been exported. Make sure that the project '${PACKAGE_NAME}' has been configured correctly.")
				else()
					message(AUTHOR_WARNING "Project '${PROJECT_NAME}' requested component '${_COMPONENT}' from package '${PACKAGE_NAME}'. The package has been integrated into the depending project, but the requested component hasn't been exported. Make sure that the project '${PACKAGE_NAME}' has been configured correctly.")
				endif()
			endif()
		endforeach()
		# Check optional components.
		foreach(_COMPONENT IN LISTS PARAM_OPTIONAL_COMPONENTS)
			if(_COMPONENT IN_LIST _EXPORT_COMPONENTS)
				set("${PACKAGE_NAME}_${_COMPONENT}_FOUND" TRUE)
			else()
				# Optional component not found.
				message(DEBUG "Project '${PROJECT_NAME}' requested optional component '${_COMPONENT}' from package '${PACKAGE_NAME}'. The package has been integrated into the depending project, but the requested component hasn't been exported.")
				set("${PACKAGE_NAME}_${_COMPONENT}_FOUND" FALSE)
			endif()
		endforeach()
	else()
		message(STATUS "Finding external dependency '${PACKAGE_NAME}'.")
		# Fallback to default behaviour.
	endif()
endmacro()

# Register the dependency provider.
cmake_language(
	SET_DEPENDENCY_PROVIDER _km_provide_dependency
	SUPPORTED_METHODS FIND_PACKAGE
)
