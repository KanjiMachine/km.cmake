# Package config file generated from 'km-package-config-full.cmake'.
@PACKAGE_INIT@

# Include the core targets.
include("@PROJECT_NAME@-core.config")

# Include the component targets.
if(@PROJECT_NAME@_FIND_COMPONENTS)
	# Try to include the specified components.
	foreach(_COMPONENT IN LISTS @PROJECT_NAME@_FIND_COMPONENTS)
		set(_COMPONENT_CONFIG_FILE "@PROJECT_NAME@-component-${_COMPONENT}.cmake")
		if(EXISTS "${_COMPONENT_CONFIG_FILE}")
			include("${_COMPONENT_CONFIG_FILE}")
			set(@PROJECT_NAME@_${_COMPONENT}_FOUND TRUE)
		endif()
		unset(_COMPONENT_CONFIG_FILE)
	endforeach()
endif()

check_required_components(@PROJECT_NAME@)
