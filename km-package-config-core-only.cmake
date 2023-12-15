# Package config file generated from 'km-package-config-core-only.cmake'.
@PACKAGE_INIT@

# Include the core targets.
include("@KM_PACKAGE_NAME@-core.config")
# Include the core scripts.
file(GLOB _SCRIPTS "@KM_PACKAGE_SCRIPTS_DIR@/core/*")
foreach(_SCRIPT "${_SCRIPTS}")
	include("${_SCRIPT}")
endforeach()

# No components should have been requested.
check_required_components(@KM_PACKAGE_NAME@)
