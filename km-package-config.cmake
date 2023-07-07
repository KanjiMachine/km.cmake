# Package config file generated from 'km-package-config.cmake'.
@PACKAGE_INIT@

set(INCLUDED_COMPONENTS "")

if(@PROJECT_NAME@_FIND_COMPONENTS)
	# Try to include the specified components.
	foreach(COMPONENT ${@PROJECT_NAME@_FIND_COMPONENTS})
		set(CONFIG_FILE "@PROJECT_NAME@.${COMPONENT}-config.cmake")
		if(EXISTS "${CONFIG_FILE}")
			set(@PROJECT_NAME@_${COMPONENT}_FOUND TRUE)
			list(APPEND INCLUDED_COMPONENTS "${CONFIG_FILE}")
		endif()
	endforeach()
else()
	# No component specified. Include all the installed components.
	file(GLOB INCLUDED_COMPONENTS "@PROJECT_NAME@.*-config.cmake")
endif()

foreach(COMPONENT_FILE INCLUDED_COMPONENTS)
	include("${COMPONENT_FILE}")
endforeach()

check_required_components(@PROJECT_NAME@)
