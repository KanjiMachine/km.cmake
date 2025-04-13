# km.cmake

`CMake` library used throughout my `C++` codebase.

For the changelog, please check the repository history.

## Table of Contents

- [Module `km-cmake`](#module-km-cmake)
  - [`km_cmake_check_version()`](#km_cmake_check_version)
  - [`km_define_api_macro()`](#km_define_api_macro)
  - [`km_deploy_qt5_for_target()`](#km_deploy_qt5_for_target)
  - [`km_generate_package_config()`](#km_generate_package_config)
  - [`km_install_cmake_script()`](#km_install_cmake_script)
  - [`km_install_target()`](#km_install_target)
  - [`km_module_option()`](#km_module_option)
  - [`km_narrow_literals_use_utf8()`](#km_narrow_literals_use_utf8)
  - [`km_sources_use_utf8_by_default()`](#km_sources_use_utf8_by_default)
  - [`km_cmake`](#km_cmake)
  - [`KM_CMAKE_TARGET_EXCLUDE_FROM_ALL`](#km_cmake_target_exclude_from_all)
  - [`KM_PACKAGE_CONFIG_SUFFIX`](#km_package_config_suffix)
  - [`KM_PACKAGE_CONFIG_SUFFIX_<project>`](#km_package_config_suffix_project)
  - [`OPTION_INSTALL_DEPENDENCIES`](#option_install_dependencies)
- [Toolchains](#toolchains)
  - [Directory structure](#directory-structure)
  - [How to use the toolchains](#how-to-use-the-toolchains)
- [Dependency Provider](#dependency-provider)
  - [How to enable the dependency provider](#how-to-enable-the-dependency-provider)
  - [The `<project-name>.deps` file](#the-project-namedeps-file)
  - [`km_dependency()`](#km_dependency)
  - [`KM_DEPENDENCY_<package-name>_SOURCE_PATH`](#km_dependency_package-name_source_path)
  - [Known limitations](#known-limitations)
  - [Why?](#why)
    - [Why not using `git` submodules instead?](#why-not-using-git-submodules-instead)

## Module `km-cmake`

It's the core `CMake` module provided by this repository. It provides some `CMake` functions to share and simplify project setups. In its simplest form, it is meant to be used this way:

```cmake
# Include the 'km-cmake' module.
include(km-cmake)
# Assert the required version (e.g. 1.3).
km_cmake_check_version(1.3)
```

If you want to emit a more informative message when the module cannot not be found (e.g. because you're not satisfied with the default message produced by `CMake` in the example above), you can do the following instead:

```cmake
# Include the 'km-cmake' module.
include(km-cmake OPTIONAL)
# Check if the module has been found.
if(NOT COMMAND km_cmake_check_version)
	message(FATAL_ERROR "Failed to include the 'km-cmake' module. Make sure that it has been installed correctly or that the cache variable CMAKE_MODULE_PATH contains the directory with the 'km-cmake' module.")
endif()
# Assert the required version (e.g. 1.3).
km_cmake_check_version(1.3)
```

The cache variable `CMAKE_MODULE_PATH` is usually authored by the project itself and should not be directly changed outside by project users. It's recommended to provide a separate cache variable that projects user can configure (e.g. `KM_CMAKE_PATH`) to store the path to this repository, and then inject its value into `CMAKE_MODULE_PATH` in the main `CMakeLists.txt`.

The following sections provide a brief summary of the `CMake` functionality provided by `km-cmake`, organized by type and listed in alphabetical order. You can find more details by checking the module file itself (`km-cmake.cmake`).

### `km_cmake_check_version()`

Use this function to express the version of `km-cmake` that your project intends to use. This should be done as soon as the module has been included, as it's one of the few functions guaranteed to be always defined regardless of the available version.

The versioning scheme of `km-cmake` is `<major>.<minor>.<patch>`, where:
- `<major>` is the major version. There's no guaranteed backward compatibility between major versions, so e.g. requesting version `1.3` when `2.0` is available will cause the check to fail due to incompatible major versions.
- `<minor>` is the minor version. It can be omitted if it's `0` and `<patch>` is also `0`. Backward compatibility is guaranteed for minor version changes, as long as their major version is the same; e.g. requesting version `1.1` when `1.2` is available will work, but if the available version is `1.0` then the check will fail.
- `<patch>` is the patch version. It can be omitted if it's `0`. The same rules for `<minor>` apply here.

### `km_define_api_macro()`

Function that provides a convenient way to define the API macro for a library target. The function generates a proper `C++` API macro according to target platform and configuration (e.g. `Windows`/`Linux`/`Cygwin`, shared/static library etc.).

### `km_deploy_qt5_for_target()`

This function helps deploying `Qt` libraries used by a target.
`km_install_target()` is not sufficient for targets that use the `Qt` framework, as it doesn't handle `Qt` plugins.

This function employs tools from the `Qt` framework (e.g. `windeployqt` on `Windows`).

`Windows` is currently the only supported target platform; nothing happens on other platforms.

This function is specifically for `Qt5`. Currently, there's no equivalent version for `Qt6`.

### `km_generate_package_config()`

Generate package config files for the current project.
It's an augmented version of `install(EXPORT)`. The following additional files are generated:
- The package-level config file.
- The core config file that collects all the "core" targets (the targets that don't belong to any component).
- Per-component config files, one for each component defined by the previous `km_install_target()` calls and that includes all the targets exported as part of that component.

Call this function at the very end of the project `CMakeLists.txt` file, because only the targets that have been processed via `km_install_target()` **before** this function is called will be properly handled.

Since `km-cmake` version `1.1`, it's possible to customize the package name with the `CMake` variable `KM_PACKAGE_CONFIG_SUFFIX`, or on a per-project basis with the `CMake` variable `KM_PACKAGE_CONFIG_SUFFIX_<project>`, where `<project>` is the project name supplied to the `project()` call.

### `km_install_cmake_script()`

Install a custom script file as part of the current project's package. The `CMake` script will be automatically included when package is found by `find_package()`. The script will be automatically included for the current project.

Introduced with `km-cmake` version `1.1`.

### `km_install_target()`

Augmented version of the `CMake` command `install(TARGETS)`. Other than calling the aforementioned command, it takes care of the following:
- Generate export information for the target. It makes it possible to use the export name for target dependencies, regardless of whether the target is actually built as part of the project or not.
- Allows to specify the `find_package()` component that the target belongs to. If no component is specified, then the target will belong to the "core" and will be always available after any successful `find_package()` call.
- Install run-time dependencies according to `OPTION_INSTALL_DEPENDENCIES`.

Since `km-cmake` version `1.0.1`, the PDB files are installed only when using the `MSVC` compiler.

Since `km-cmake` version `1.1`, you can also install and export custom `CMake` scripts as part of the package with `km_install_cmake_script()`.

### `km_module_option()`

Declare a `CMake` cache option that governs the inclusion of a module within the build process. Use this function if you want to make part of your project an optional module. How the module is actually defined and included is up to the project; the cache variable should be used as discriminant in the process.

Introduced with `km-cmake` version `1.3`.

### `km_narrow_literals_use_utf8()`

Request the compiler to encode narrow string literals in UTF-8. This is a **macro**, not a function.

Introduced with `km-cmake` version `1.2`.

### `km_sources_use_utf8_by_default()`

Inform `CMake` that the source files are encoded by default in UTF-8. This is a **macro**, not a function.

Introduced with `km-cmake` version `1.2`.

### `km_cmake`

Custom target with all the files from this repository. It exists to expose the files to IDEs and make it easier to develop the module itself. If IDE folders are enabled (`CMake` global property `USE_FOLDERS`), then the target will be placed inside a folder named `km`. If you want to customize the folder where the target is placed, you can do so after calling `include(km-cmake)`.

Since `km-cmake` version `1.4`, `km_cmake` is added to the default build target (it wasn't before). It's possible to prevent this by setting the advanced `CMake` cache variable `KM_CMAKE_TARGET_EXCLUDE_FROM_ALL` to `ON`.

### `KM_CMAKE_TARGET_EXCLUDE_FROM_ALL`

Advanced `CMake` cache variable of type `BOOL` that controls whether the custom target `km_cmake` is added to the default build target or not. The default is `ON`.

Introduced with `km-cmake` version `1.4`.

### `KM_PACKAGE_CONFIG_SUFFIX`

Suffix appended to a project's name to determine its name as exported package. The suffix is applied to every project.

Introduced with `km-cmake` version `1.1`.

### `KM_PACKAGE_CONFIG_SUFFIX_<project>`

Suffix appended to *\<project\>*'s name to determine its name as exported package. The suffix only applies to the project named *\<project\>*. This variable takes precedence over the more generic `KM_PACKAGE_CONFIG_SUFFIX`.

Introduced with `km-cmake` version `1.1`.

### `OPTION_INSTALL_DEPENDENCIES`

`CMake` cache variable of type `BOOL` that controls whether run-time dependencies should be installed along with the target that requires them. Some platforms (e.g. `Windows`) follow the convention that software must be bundled with all its run-time dependencies that are not system-provided (usually because there's no package manager).

This option works together with `km_install_dependencies()`.

## Toolchains

This repository also provides some predefined `CMake` toolchain files that you can use when you want to configure your project for cross-compiling. Or not, since not every toolchain file defines a cross-compiling scenario (e.g. you simply want to use a different set of compilers).

### Directory structure

All the toolchain files are placed inside the `km-toolchains` directory, following a specific directory structure:

`km-toolchains/<host-platform>/<target-platform>/<toolset-name>.cmake`

where:

- *\<host-platform\>* is the name of the host platform, usually matching the corresponding `CMake` system name.
- *\<target-platform\>* is the name of the target platform, usually matching the corresponding `CMake` system name.
- *\<toolset-name\>* is a string denoting a specific toolset (compilers, linker etc.). Which toolsets are available depends on the host and target platform combination. There's no strict naming rule for toolsets.

### How to use the toolchains

Set the path to the toolchain file you want to use in the environment variable `CMAKE_TOOLCHAIN_FILE` or the `CMake` cache variable `CMAKE_TOOLCHAIN_FILE` before configuring the project. Check the `CMake` documentation for more details.

## Dependency Provider

This repository provides a custom dependency provider for `CMake`-based projects. This custom dependency provider allows you to transparently inject specific dependencies in source form into a project and compile those dependencies alongside the main project, as long as those dependencies follow a specific structure (it requires using the `km-cmake` module in the dependency's build system).

The project user is responsible of specifying which dependencies should be included in source form and integrated into the main project's build system. The specified dependencies will be handled specially by the dependency provider when `find_package()` is called for them. All the other dependencies will be handled as usual by `CMake` when requested via `find_package()`.

### How to enable the dependency provider

Add the path to the dependency provider script (`km-dependency-provider.cmake`) to the `CMake` cache variable `CMAKE_PROJECT_TOP_LEVEL_INCLUDES` before configuring the project. Check the `CMake` documentation for more details.

### The `<project-name>.deps` file

Each project that wants to use the custom dependency provider must express its dependencies in a special file called `<project-name>.deps`, where `<project-name>` is the name of the project passed to the `project()` function. This file must be placed in the same directory where the `CMakeLists.txt` that calls the `project()` function is located.

The deps file is a `CMake` script file that gets executed (via `include()`) by the dependency provider function whenever a `find_package()` call must be resolved and the argument package is marked for source inclusion. The file consists of a sequence of `km_dependency()` function calls that declare the project's dependencies.

### `km_dependency()`

Declare a project-level dependency between this project and a specific version of a specific package.
You can specify the package version in the following ways:
- `git` commit: Hash of a commit in the dependent package's `git` repository. The package's `git` repository must be checked out locally and its HEAD must point to the requested commit, otherwise a dependency failure will be issued.

### `KM_DEPENDENCY_<package-name>_SOURCE_PATH`

`CMake` cache variable that marks the package named *\<package-name\>* for source inclusion. The value of this variable is the path to the directory where the package's main `CMakeLists.txt` file is located. The directory will be included into the current project via `add_subdirectory()`. If the dependency uses `km_generate_package_config()` and the other related functions (e.g. `km_install_target()`), then its package content will be available to the main project as if the dependency was installed into the system and found in the standard way by `CMake`. The dependency will be actually built as part of the main project's build process, and its targets will show up in the IDE.

> **Example**: Let's suppose you have your main project (called `MyProject`) and a sub-project (called `MyDependency`) that you want to develop together with `MyProject`; assuming that the root of `MyDependency` is located at  `/path/to/MyDependency` with the main list file being `/path/to/MyDependency/CMakeLists.txt`, in order to mark `MyDependency` for source inclusion you would pass `-D KM_DEPENDENCY_MyDependency_SOURCE_PATH="/path/to/MyDependency"` to the `CMake` command line for configuring `MyProject`.

### Known limitations

Only projects that make proper use of the `CMake` module `km-cmake` in their build system (both as dependency source and target) can take advantage of this custom dependency provider. Unfortunately, there's no way to make this approach work reliably (or at all) with an arbitrary `CMake` project or a project that uses a different build system.

### Why?

Normally, to find a dependency in your `CMake` project you would do something like this:

```cmake
# Find a required dependency with a specific version.
find_package(MyRequiredDependency 1.42 REQUIRED)
# Find an optional dependency, with specific components.
find_package(MyOptionalDependency COMPONENTS AwesomeComponent OPTIONAL_COMPONENTS EvenMoreAwesomeComponent)
```

In order to find a dependency, it must have been compiled and installed into a suitable location (one that `CMake` is aware of, either implicitly or by setting certain `CMake` cache variables). If this dependency is a side project that you're working on and it's used in another project, you usually want to develop the two (or more) together within the same "project" (using this term with a slightly different meaning). The custom dependency provider allows you to include dependencies as "sub-projects" of your main project, allowing easy development of the main project and its dependencies in a single environment (IDE), and at the same time it avoids the need to build/install the dependency every time you modify its source code to suit the main project's needs (the side project is usually a library whose structure and functionality is shaped by the projects that use it).

#### Why not using `git` submodules instead?

`git` submodules are a neat way to handle dependencies in a `git` repository; they let you include a "reference" to a specific commit/tag in a different `git` repository and make it show up as a subdirectory of your repository. However, when it comes to `CMake`-based `C++` projects, `git` submodules fall short in a few common scenarios:
- **Complex dependency graphs and the diamond problem**: Let's suppose you have a project `A` that depends on project `B` and `C`, and then both projects `B` and `C` depend on project `D`. If you use `git` submodules, you would end up with two copies of project `D`, one inside `B` and the other inside `C`. While this could be intentional (and desired in some circumstances), it usually leads to certain dependencies (`D` in our example) being "built" twice, making the build process less efficient.
- **Handling of conflicting dependency versions**: Let's extend the previous scenario by adding specific version requirements to our dependencies. Let's say that `A` depends on `B` version `X` and `C` version `Y`, `B` version `X` depends on `D` version `Z`, and `C` version `Y` depends on `D` version `Z'`. This leads to `D` being available twice with two different versions (`Z` and `Z'`). While this might work fine for certain dependencies, most libraries will face issues when using multiple versions of the same library within the same project. Also, this might not be possible at all when compiling with specific configurations (e.g. static linking), due to symbol conflicts between the different versions of the same library. This scenario is of course bad, but the custom dependency manager can help detecting such situations way earlier in the build pipeline (at configure time), and potentially in a way that is much easier to understand than some cryptic linking errors (or even worse, run-time errors).
- **Unnecessary dependency to `git`**: `git` submodules are a feature of the `git` VCS (version control system). It requires both the main project and the dependencies to use `git` as VCS. If the project is moved to a different VCS (e.g. `SVN`, `Perforce`), or is hosted under multiple VCSs, then it would be necessary to implement a different approach for every VCS that hosts the project (what about no VCS at all? e.g. if you have a simple snapshot of the dependency' source code). Also, `git` tracks submodules by storing the URL of the target repository, which must be updated if the dependency is moved to a different location (what if it's moved to a different VCS entirely?). It's easier to handle multiple VCSs if the details about VCS integration are abstracted out (even if partially) by the dependency provider.

Nevertheless, there are still cases where using `git` submodules is ok (e.g. with 3rd-party dependencies that must be integrated into the project's build system in a different way; maybe the dependency doesn't even use `CMake` or has no build system at all), although it still forces your project to be versioned with `git`. If you want to avoid such restriction, then consider using `CMake`'s `ExternalProject` module (`git` might still be needed to obtain the source files of your dependency if it lives in a `git` repository, but `git` itself would be needed as a "download tool" rather than a VCS system).
