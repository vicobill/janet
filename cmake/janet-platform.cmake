include_guard(GLOBAL)

include(CheckCCompilerFlag)
include(CheckLinkerFlag)

set(JANET_INCLUDE_DIRS
  "${CMAKE_CURRENT_SOURCE_DIR}/src/include"
  "${CMAKE_CURRENT_BINARY_DIR}")

# Meson calls dependency('threads') unconditionally at configure time.
find_package(Threads REQUIRED)
set(JANET_THREAD_LIBS "")
if(NOT JANET_SINGLE_THREADED)
  list(APPEND JANET_THREAD_LIBS Threads::Threads)
endif()

set(JANET_SYSTEM_LIBS "")
foreach(_janet_lib m dl rt android-spawn)
  string(TOUPPER "${_janet_lib}" _janet_lib_upper)
  string(REGEX REPLACE "-" "_" _janet_lib_var "${_janet_lib_upper}")
  find_library(JANET_${_janet_lib_var}_LIBRARY ${_janet_lib})
  if(JANET_${_janet_lib_var}_LIBRARY)
    list(APPEND JANET_SYSTEM_LIBS "${JANET_${_janet_lib_var}_LIBRARY}")
  endif()
endforeach()

if(JANET_PLATFORM_WINDOWS)
  list(APPEND JANET_SYSTEM_LIBS ws2_32 psapi wsock32)
endif()

set(JANET_BASE_COMPILE_OPTIONS "")
set(JANET_BASE_COMPILE_DEFINITIONS "")
set(JANET_TARGET_COMPILE_OPTIONS "")
set(JANET_TARGET_LINK_OPTIONS "")
set(JANET_RDYNNAMIC_LINK_OPTIONS "")
set(JANET_UNDEFINED_LINK_OPTIONS "")

if(MSVC)
  list(APPEND JANET_BASE_COMPILE_OPTIONS /W3)
  list(APPEND JANET_BASE_COMPILE_DEFINITIONS _CRT_SECURE_NO_WARNINGS)
else()
  list(APPEND JANET_BASE_COMPILE_OPTIONS -Wall -Wextra)
endif()

check_c_compiler_flag("-fvisibility=hidden" JANET_HAVE_VISIBILITY_HIDDEN)
if(JANET_HAVE_VISIBILITY_HIDDEN)
  list(APPEND JANET_TARGET_COMPILE_OPTIONS -fvisibility=hidden)
endif()

# Meson uses add_project_link_arguments('-rdynamic') for every target when
# default_library != static and the host is not Windows. This project always
# uses default_library=both, so non-Windows builds always receive it - including
# CLI-only builds with JANET_BUILD_SHARED=OFF.
if(NOT JANET_PLATFORM_WINDOWS)
  check_linker_flag(C "-rdynamic" JANET_HAVE_RDYNAMIC)
  if(JANET_HAVE_RDYNAMIC)
    set(JANET_RDYNNAMIC_LINK_OPTIONS -rdynamic)
  endif()
  check_linker_flag(C "-Wl,--allow-shlib-undefined" JANET_HAVE_ALLOW_SHLIB_UNDEFINED)
  if(JANET_HAVE_ALLOW_SHLIB_UNDEFINED)
    set(JANET_UNDEFINED_LINK_OPTIONS -Wl,--allow-shlib-undefined)
  endif()
endif()

if(JANET_ENABLE_ASAN)
  if(MSVC)
    list(APPEND JANET_TARGET_COMPILE_OPTIONS /fsanitize=address)
    list(APPEND JANET_TARGET_LINK_OPTIONS /fsanitize=address)
  else()
    list(APPEND JANET_TARGET_COMPILE_OPTIONS -fsanitize=address -fno-omit-frame-pointer)
    list(APPEND JANET_TARGET_LINK_OPTIONS -fsanitize=address)
  endif()
endif()

function(janet_configure_common_target target)
  target_include_directories(${target} PRIVATE ${JANET_INCLUDE_DIRS})
  target_compile_features(${target} PRIVATE c_std_99)
  target_compile_options(${target} PRIVATE
    ${JANET_BASE_COMPILE_OPTIONS}
    ${JANET_TARGET_COMPILE_OPTIONS})
  target_compile_definitions(${target} PRIVATE ${JANET_BASE_COMPILE_DEFINITIONS})
  target_link_options(${target} PRIVATE
    ${JANET_TARGET_LINK_OPTIONS}
    ${JANET_RDYNNAMIC_LINK_OPTIONS})
endfunction()

if(JANET_PLATFORM_MOBILE_OR_WEB AND JANET_BUILD_SHARED)
  message(STATUS "Janet: mobile/web preset detected; prefer JANET_BUILD_STATIC=ON")
endif()
