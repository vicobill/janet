include_guard(GLOBAL)
include(ExternalProject)

set(JANET_BOOT_TARGET "")
set(JANET_BOOT_STAMP "")
set(JANET_BOOT_DEPENDS "")
set(JANET_NATIVE_CLIENT_TARGET "")

if(CMAKE_HOST_WIN32)
  set(JANET_HOST_EXECUTABLE_SUFFIX ".exe")
else()
  set(JANET_HOST_EXECUTABLE_SUFFIX "")
endif()

macro(janet_add_in_tree_boot)
  add_executable(janet-boot ${JANET_CORE_SRCS} ${JANET_BOOT_SRCS})
  target_compile_definitions(janet-boot PRIVATE JANET_BOOTSTRAP)
  janet_configure_common_target(janet-boot)
  target_link_libraries(janet-boot PRIVATE ${JANET_SYSTEM_LIBS} ${JANET_THREAD_LIBS})

  set(JANET_BOOT_TARGET janet-boot)
  set(JANET_BOOT_EXECUTABLE "$<TARGET_FILE:janet-boot>")
  set(JANET_BOOT_DEPENDS janet-boot)
endmacro()

if(NOT JANET_CROSS_NATIVE_TOOLS AND NOT CMAKE_CROSSCOMPILING)
  janet_add_in_tree_boot()
  return()
endif()

if(JANET_CROSS_NATIVE_TOOLS)
  janet_add_in_tree_boot()
  return()
endif()

if(JANET_BOOT_EXECUTABLE)
  if(NOT EXISTS "${JANET_BOOT_EXECUTABLE}")
    message(FATAL_ERROR "JANET_BOOT_EXECUTABLE does not exist: ${JANET_BOOT_EXECUTABLE}")
  endif()
  if(JANET_NATIVE_CLIENT AND NOT EXISTS "${JANET_NATIVE_CLIENT}")
    message(FATAL_ERROR "JANET_NATIVE_CLIENT does not exist: ${JANET_NATIVE_CLIENT}")
  endif()
  return()
endif()

if(NOT JANET_HOST_C_COMPILER)
  if(DEFINED ENV{CC} AND NOT "$ENV{CC}" STREQUAL "")
    get_filename_component(_janet_env_cc "$ENV{CC}" ABSOLUTE)
    get_filename_component(_janet_target_cc "${CMAKE_C_COMPILER}" ABSOLUTE)
    if(_janet_env_cc STREQUAL _janet_target_cc)
      message(FATAL_ERROR
        "CC resolves to the target compiler (${CMAKE_C_COMPILER}). "
        "Set JANET_HOST_C_COMPILER to an explicit host compiler, or pass "
        "JANET_BOOT_EXECUTABLE from a native build.")
    endif()
    set(JANET_HOST_C_COMPILER "$ENV{CC}")
  else()
    message(FATAL_ERROR
      "Cross build requires JANET_BOOT_EXECUTABLE (preferred) or JANET_HOST_C_COMPILER. "
      "Refusing to use the target compiler ${CMAKE_C_COMPILER} for host tools.")
  endif()
endif()

set(_janet_native_prefix "${CMAKE_BINARY_DIR}/janet-native")
set(_janet_native_build "${_janet_native_prefix}/build")
set(_janet_native_boot "${_janet_native_build}/janet-boot${JANET_HOST_EXECUTABLE_SUFFIX}")
set(_janet_native_client "${_janet_native_build}/janet${JANET_HOST_EXECUTABLE_SUFFIX}")

ExternalProject_Add(janet_host_tools
  SOURCE_DIR "${CMAKE_SOURCE_DIR}"
  BINARY_DIR "${_janet_native_build}"
  DOWNLOAD_COMMAND ""
  UPDATE_COMMAND ""
  PATCH_COMMAND ""
  EXCLUDE_FROM_ALL TRUE
  BUILD_BYPRODUCTS "${_janet_native_boot}" "${_janet_native_client}"
  CMAKE_ARGS
    "-DCMAKE_C_COMPILER=${JANET_HOST_C_COMPILER}"
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_SYSTEM_NAME="
    "-DCMAKE_TOOLCHAIN_FILE="
    "-DJANET_CROSS_NATIVE_TOOLS=ON"
    "-DJANET_BUILD_SHARED=OFF"
    "-DJANET_BUILD_STATIC=OFF"
    "-DJANET_BUILD_CLI=ON"
    "-DJANET_BUILD_TESTS=OFF"
    "-DJANET_BUILD_DOCS=OFF"
    "-DJANET_ENABLE_ASAN=OFF"
)

set(JANET_BOOT_STAMP "${_janet_native_prefix}/janet-native.stamp")
add_custom_command(OUTPUT "${JANET_BOOT_STAMP}"
  COMMAND "${CMAKE_COMMAND}" -E touch "${JANET_BOOT_STAMP}"
  DEPENDS janet_host_tools
  COMMENT "Janet native bootstrap tools are ready"
  VERBATIM)

set(JANET_BOOT_EXECUTABLE "${_janet_native_boot}")
set(JANET_NATIVE_CLIENT "${_janet_native_client}")
set(JANET_BOOT_DEPENDS "${JANET_BOOT_STAMP}")

message(STATUS "Janet: native bootstrap compiler = ${JANET_HOST_C_COMPILER}")
