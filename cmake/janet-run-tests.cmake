include_guard(GLOBAL)

if(NOT DEFINED JANET_NATIVE_CLIENT_TARGET AND (NOT DEFINED JANET_NATIVE_CLIENT OR "${JANET_NATIVE_CLIENT}" STREQUAL ""))
  message(FATAL_ERROR "CTest requires JANET_NATIVE_CLIENT or JANET_NATIVE_CLIENT_TARGET")
endif()

if(DEFINED JANET_NATIVE_CLIENT_TARGET AND NOT "${JANET_NATIVE_CLIENT_TARGET}" STREQUAL "")
  set(_janet_test_client "${JANET_NATIVE_CLIENT_TARGET}")
else()
  set(_janet_test_client "${JANET_NATIVE_CLIENT}")
endif()

foreach(_janet_test IN LISTS JANET_TEST_FILES)
  add_test(NAME "${_janet_test}"
    COMMAND "${_janet_test_client}" "${CMAKE_CURRENT_SOURCE_DIR}/${_janet_test}")
  set_tests_properties("${_janet_test}" PROPERTIES
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}")
endforeach()
