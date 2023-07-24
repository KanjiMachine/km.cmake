# Package config file generated from 'km-package-config-core-only.cmake'.
@PACKAGE_INIT@

# Include the core targets.
include("@PROJECT_NAME@-core.config")

# No components should have been requested.
check_required_components(@PROJECT_NAME@)
