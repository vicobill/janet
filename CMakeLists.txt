cmake_minimum_required(VERSION 3.22)

set(JANET_VERSION_STRING_DEFAULT "1.43.1")
set(JANET_VERSION_STRING "${JANET_VERSION_STRING_DEFAULT}" CACHE STRING
  "Janet full version string (major.minor.patch[-extra])")
if(NOT JANET_VERSION_STRING MATCHES "^([0-9]+)\\.([0-9]+)\\.([0-9]+)([-+].*)?$")
  message(FATAL_ERROR
    "JANET_VERSION_STRING must be major.minor.patch[-extra], got '${JANET_VERSION_STRING}'")
endif()
set(JANET_VERSION_NUMERIC "${CMAKE_MATCH_1}.${CMAKE_MATCH_2}.${CMAKE_MATCH_3}")
set(JANET_VERSION_EXTRA_VALUE "${CMAKE_MATCH_4}")

project(janet VERSION "${JANET_VERSION_NUMERIC}" LANGUAGES C)

set(CMAKE_C_STANDARD 99)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

include(janet-options)
include(janet-platform)
include(GNUInstallDirs)

set(JANET_ROOT_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
set(JANET_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/src")
set(JANET_INSTALL_JANET_PATH
  "${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_LIBDIR}/janet")

include(jenet-gen-confh)

set(JANET_CORE_HEADERS
  "src/core/features.h"
  "src/core/util.h"
  "src/core/state.h"
  "src/core/gc.h"
  "src/core/vector.h"
  "src/core/fiber.h"
  "src/core/regalloc.h"
  "src/core/compile.h"
  "src/core/emit.h"
  "src/core/symcache.h")

set(JANET_CORE_SRCS
  "src/core/abstract.c"
  "src/core/array.c"
  "src/core/asm.c"
  "src/core/buffer.c"
  "src/core/bytecode.c"
  "src/core/capi.c"
  "src/core/cfuns.c"
  "src/core/compile.c"
  "src/core/corelib.c"
  "src/core/debug.c"
  "src/core/emit.c"
  "src/core/ev.c"
  "src/core/ffi.c"
  "src/core/fiber.c"
  "src/core/filewatch.c"
  "src/core/gc.c"
  "src/core/inttypes.c"
  "src/core/io.c"
  "src/core/marsh.c"
  "src/core/math.c"
  "src/core/net.c"
  "src/core/os.c"
  "src/core/parse.c"
  "src/core/peg.c"
  "src/core/pp.c"
  "src/core/regalloc.c"
  "src/core/run.c"
  "src/core/specials.c"
  "src/core/state.c"
  "src/core/string.c"
  "src/core/strtod.c"
  "src/core/struct.c"
  "src/core/symcache.c"
  "src/core/table.c"
  "src/core/tuple.c"
  "src/core/util.c"
  "src/core/value.c"
  "src/core/vector.c"
  "src/core/vm.c"
  "src/core/wrap.c")

set(JANET_BOOT_SRCS
  "src/boot/array_test.c"
  "src/boot/boot.c"
  "src/boot/buffer_test.c"
  "src/boot/number_test.c"
  "src/boot/system_test.c"
  "src/boot/table_test.c")

set(JANET_MAINCLIENT_SRCS
  "src/mainclient/shell.c")

include(janet-bootstrap)
include(janet-gen-amalg)

function(janet_add_public_include_dirs target)
  target_include_directories(${target} PUBLIC
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/src/include>"
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}>"
    "$<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>")
endfunction()

add_library(janet_object OBJECT "${JANET_JANETC}")
target_include_directories(janet_object PRIVATE ${JANET_INCLUDE_DIRS})
target_compile_features(janet_object PRIVATE c_std_99)
target_compile_options(janet_object PRIVATE
  ${JANET_BASE_COMPILE_OPTIONS}
  ${JANET_TARGET_COMPILE_OPTIONS})
target_compile_definitions(janet_object PRIVATE ${JANET_BASE_COMPILE_DEFINITIONS})
set_target_properties(janet_object PROPERTIES POSITION_INDEPENDENT_CODE ON)

if(JANET_BUILD_STATIC)
  add_library(janet_static STATIC $<TARGET_OBJECTS:janet_object>)
  janet_add_public_include_dirs(janet_static)
  target_compile_features(janet_static PUBLIC c_std_99)
  target_link_libraries(janet_static PUBLIC ${JANET_SYSTEM_LIBS} ${JANET_THREAD_LIBS})
  set_target_properties(janet_static PROPERTIES OUTPUT_NAME janet)
  if(MSVC)
    set_target_properties(janet_static PROPERTIES ARCHIVE_OUTPUT_NAME janet_static)
  endif()
  if(JANET_PLATFORM_IOS AND JANET_IOS_FRAMEWORK)
    set_target_properties(janet_static PROPERTIES
      FRAMEWORK TRUE
      MACOSX_FRAMEWORK_IDENTIFIER "org.janetlang.janet"
      MACOSX_FRAMEWORK_SHORT_VERSION_STRING "${JANET_VERSION_NUMERIC}"
      MACOSX_FRAMEWORK_BUNDLE_VERSION "${JANET_VERSION_NUMERIC}")
  endif()
  add_library(janet::janet_static ALIAS janet_static)
endif()

if(JANET_BUILD_SHARED)
  add_library(janet_shared SHARED $<TARGET_OBJECTS:janet_object>)
  janet_add_public_include_dirs(janet_shared)
  target_compile_features(janet_shared PUBLIC c_std_99)
  target_link_libraries(janet_shared PUBLIC ${JANET_SYSTEM_LIBS} ${JANET_THREAD_LIBS})
  target_link_options(janet_shared PRIVATE
    ${JANET_TARGET_LINK_OPTIONS}
    ${JANET_RDYNNAMIC_LINK_OPTIONS}
    ${JANET_UNDEFINED_LINK_OPTIONS})
  set_target_properties(janet_shared PROPERTIES
    OUTPUT_NAME janet
    VERSION "${JANET_VERSION_NUMERIC}"
    SOVERSION "${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}")
  add_library(janet::janet_shared ALIAS janet_shared)
endif()

if(TARGET janet_shared)
  add_library(janet::janet ALIAS janet_shared)
elseif(TARGET janet_static)
  add_library(janet::janet ALIAS janet_static)
endif()

if(JANET_BUILD_CLI)
  set(_janet_cli_sources ${JANET_MAINCLIENT_SRCS})
  if(WIN32)
    list(APPEND _janet_cli_sources "${CMAKE_CURRENT_SOURCE_DIR}/janet_win.rc")
  endif()

  add_executable(janet ${_janet_cli_sources})
  janet_configure_common_target(janet)

  if(JANET_BUILD_SHARED)
    target_link_libraries(janet PRIVATE janet_shared)
    target_compile_definitions(janet PRIVATE JANET_DLL_IMPORT)
  else()
    target_sources(janet PRIVATE $<TARGET_OBJECTS:janet_object>)
    target_link_libraries(janet PRIVATE ${JANET_SYSTEM_LIBS} ${JANET_THREAD_LIBS})
  endif()

  set(JANET_NATIVE_CLIENT_TARGET janet)
endif()

if(NOT JANET_NATIVE_CLIENT_TARGET AND "${JANET_NATIVE_CLIENT}" STREQUAL "")
  if(JANET_BUILD_TESTS OR JANET_BUILD_DOCS)
    if(CMAKE_CROSSCOMPILING)
      message(FATAL_ERROR
        "Cross build needs JANET_NATIVE_CLIENT for docs/tests, or disable them")
    endif()
    add_executable(janet-native $<TARGET_OBJECTS:janet_object> ${JANET_MAINCLIENT_SRCS})
    janet_configure_common_target(janet-native)
    target_link_libraries(janet-native PRIVATE ${JANET_SYSTEM_LIBS} ${JANET_THREAD_LIBS})
    set(JANET_NATIVE_CLIENT_TARGET janet-native)
  endif()
endif()

if(JANET_NATIVE_CLIENT_TARGET)
  set(JANET_NATIVE_CLIENT_COMMAND "${JANET_NATIVE_CLIENT_TARGET}")
else()
  set(JANET_NATIVE_CLIENT_COMMAND "${JANET_NATIVE_CLIENT}")
endif()

if(JANET_BUILD_DOCS)
  set(JANET_DOC_HTML "${CMAKE_CURRENT_BINARY_DIR}/doc.html")
  set(_janet_doc_client "${JANET_NATIVE_CLIENT_COMMAND}")
  if(JANET_NATIVE_CLIENT_TARGET)
    set(_janet_doc_client "$<TARGET_FILE:${JANET_NATIVE_CLIENT_TARGET}>")
  endif()
  set(_janet_doc_deps "${CMAKE_CURRENT_SOURCE_DIR}/tools/gendoc.janet")
  if(JANET_NATIVE_CLIENT_TARGET)
    list(APPEND _janet_doc_deps "${JANET_NATIVE_CLIENT_TARGET}")
  endif()
  add_custom_command(OUTPUT "${JANET_DOC_HTML}"
    COMMAND "${CMAKE_COMMAND}"
      "-DCLIENT=${_janet_doc_client}"
      "-DSCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/tools/gendoc.janet"
      "-DOUTPUT=${JANET_DOC_HTML}"
      "-DWORKING_DIR=${CMAKE_CURRENT_SOURCE_DIR}"
      -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/janet-gen-docs.cmake"
    DEPENDS ${_janet_doc_deps}
    COMMENT "Generating doc.html"
    VERBATIM)
  add_custom_target(docs DEPENDS "${JANET_DOC_HTML}")
endif()

if(JANET_BUILD_TESTS)
  enable_testing()
  set(JANET_TEST_FILES
    "test/suite-array.janet"
    "test/suite-asm.janet"
    "test/suite-boot.janet"
    "test/suite-buffer.janet"
    "test/suite-bundle.janet"
    "test/suite-capi.janet"
    "test/suite-cfuns.janet"
    "test/suite-compile.janet"
    "test/suite-corelib.janet"
    "test/suite-debug.janet"
    "test/suite-ev.janet"
    "test/suite-ev2.janet"
    "test/suite-ffi.janet"
    "test/suite-filewatch.janet"
    "test/suite-inttypes.janet"
    "test/suite-io.janet"
    "test/suite-marsh.janet"
    "test/suite-math.janet"
    "test/suite-net.janet"
    "test/suite-os.janet"
    "test/suite-parse.janet"
    "test/suite-peg.janet"
    "test/suite-pp.janet"
    "test/suite-specials.janet"
    "test/suite-string.janet"
    "test/suite-strtod.janet"
    "test/suite-struct.janet"
    "test/suite-symcache.janet"
    "test/suite-table.janet"
    "test/suite-tuple.janet"
    "test/suite-unknown.janet"
    "test/suite-value.janet"
    "test/suite-vm.janet")
  include(janet-run-tests)
endif()

if(JANET_NATIVE_CLIENT_COMMAND)
  add_custom_target(repl
    COMMAND "${JANET_NATIVE_CLIENT_COMMAND}"
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    USES_TERMINAL)
endif()

include(janet-install)
