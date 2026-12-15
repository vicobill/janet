set(_usage "")
foreach(_required CLIENT SCRIPT OUTPUT)
  if(NOT DEFINED ${_required} OR "${${_required}}" STREQUAL "")
    set(_usage "${_usage}\n  ${_required}")
  endif()
endforeach()
if(NOT _usage STREQUAL "")
  message(FATAL_ERROR "janet-gen-docs.cmake: missing arguments${_usage}")
endif()

get_filename_component(_janet_docs_output_dir "${OUTPUT}" DIRECTORY)
if(NOT _janet_docs_output_dir STREQUAL "")
  file(MAKE_DIRECTORY "${_janet_docs_output_dir}")
endif()

if(NOT DEFINED WORKING_DIR OR "${WORKING_DIR}" STREQUAL "")
  set(WORKING_DIR "${CMAKE_CURRENT_LIST_DIR}/..")
endif()

execute_process(
  COMMAND "${CLIENT}" "${SCRIPT}"
  RESULT_VARIABLE _janet_docs_result
  OUTPUT_FILE "${OUTPUT}"
  ERROR_VARIABLE _janet_docs_error
  WORKING_DIRECTORY "${WORKING_DIR}"
)

if(NOT _janet_docs_result EQUAL 0)
  if(NOT "${_janet_docs_error}" STREQUAL "")
    message(FATAL_ERROR "janet docs generation failed: ${_janet_docs_error}")
  endif()
  message(FATAL_ERROR "janet docs generation failed with exit code ${_janet_docs_result}")
endif()
