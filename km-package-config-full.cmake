# Package config file generated from 'km-package-config-full.cmake'.
@PACKAGE_INIT@

# Include the core targets.
include("@KM_PACKAGE_NAME@-core.config")
# Include the core scripts.
file(GLOB _SCRIPTS "@KM_PACKAGE_SCRIPTS_DIR@/core/*")
foreach(_SCRIPT "${_SCRIPTS}")
	include("${_SCRIPT}")
endforeach()

# Include the component targets.
if(@KM_PACKAGE_NAME@_FIND_COMPONENTS)
	# Try to include the specified components.
	foreach(_COMPONENT IN LISTS @KM_PACKAGE_NAME@_FIND_COMPONENTS)
		set(_COMPONENT_CONFIG_FILE "@KM_PACKAGE_NAME@-component-${_COMPONENT}.cmake")
		if(EXISTS "${_COMPONENT_CONFIG_FILE}")
			# Include the component targets.
			include("${_COMPONENT_CONFIG_FILE}")
			# Include the component scripts.
			file(GLOB _SCRIPTS "@KM_PACKAGE_SCRIPTS_DIR@/component-${_COMPONENT}/*")
			foreach(_SCRIPT "${_SCRIPTS}")
				include("${_SCRIPT}")
			endforeach()
			set(@KM_PACKAGE_NAME@_${_COMPONENT}_FOUND TRUE)
		endif()
		unset(_COMPONENT_CONFIG_FILE)
	endforeach()
endif()

check_required_components(@KM_PACKAGE_NAME@)
