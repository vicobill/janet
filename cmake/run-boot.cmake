set(_usage "")
if(NOT DEFINED BOOT_EXE OR "${BOOT_EXE}" STREQUAL "")
  set(_usage "${_usage}\n  BOOT_EXE : path to janet-boot executable")
endif()
if(NOT DEFINED SOURCE_DIR OR "${SOURCE_DIR}" STREQUAL "")
  set(_usage "${_usage}\n  SOURCE_DIR : janet source root directory")
endif()
if(NOT DEFINED JANET_PATH)
  set(_usage "${_usage}\n  JANET_PATH : janet module path baked into janet.c")
endif()
if(NOT DEFINED OUTPUT OR "${OUTPUT}" STREQUAL "")
  set(_usage "${_usage}\n  OUTPUT : path to write generated janet.c")
endif()
if(NOT _usage STREQUAL "")
  message(FATAL_ERROR "run-boot.cmake: missing arguments${_usage}")
endif()

get_filename_component(_janet_output_dir "${OUTPUT}" DIRECTORY)
if(NOT _janet_output_dir STREQUAL "")
  file(MAKE_DIRECTORY "${_janet_output_dir}")
endif()

execute_process(
  COMMAND "${BOOT_EXE}" "${SOURCE_DIR}" "JANET_PATH" "${JANET_PATH}"
  RESULT_VARIABLE _janet_boot_result
  OUTPUT_FILE "${OUTPUT}"
  ERROR_VARIABLE _janet_boot_error
)

if(NOT _janet_boot_result EQUAL 0)
  if(NOT "${_janet_boot_error}" STREQUAL "")
    message(FATAL_ERROR "janet-boot failed with exit code ${_janet_boot_result}\n${_janet_boot_error}")
  endif()
  message(FATAL_ERROR "janet-boot failed with exit code ${_janet_boot_result}")
endif()
