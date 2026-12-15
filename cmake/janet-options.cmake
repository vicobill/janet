include_guard(GLOBAL)

# Platform detection shared by options, platform setup and presets.
if(ANDROID OR CMAKE_SYSTEM_NAME STREQUAL "Android")
  set(JANET_PLATFORM_ANDROID TRUE)
elseif(CMAKE_SYSTEM_NAME STREQUAL "iOS")
  set(JANET_PLATFORM_IOS TRUE)
elseif(EMSCRIPTEN OR CMAKE_SYSTEM_NAME STREQUAL "Emscripten")
  set(JANET_PLATFORM_EMSCRIPTEN TRUE)
elseif(WIN32)
  set(JANET_PLATFORM_WINDOWS TRUE)
endif()

if(JANET_PLATFORM_ANDROID OR JANET_PLATFORM_IOS OR JANET_PLATFORM_EMSCRIPTEN)
  set(JANET_PLATFORM_MOBILE_OR_WEB TRUE)
else()
  set(JANET_PLATFORM_MOBILE_OR_WEB FALSE)
endif()

set(JANET_VERSION_STRING "1.43.1" CACHE STRING
  "Janet full version string (major.minor.patch[-extra])")

set(JANET_GIT_HASH "meson" CACHE STRING
  "Value baked into JANET_BUILD (Meson default is 'meson')")
set(JANET_OS_NAME "" CACHE STRING "Override JANET_OS_NAME (raw macro value)")
set(JANET_ARCH_NAME "" CACHE STRING "Override JANET_ARCH_NAME (raw macro value)")
set(JANET_THREAD_LOCAL_PREFIX "" CACHE STRING
  "Override JANET_THREAD_LOCAL (raw macro value)")

option(JANET_SINGLE_THREADED "Build Janet without thread support" OFF)
option(JANET_NANBOX "Use nanbox representation" ON)
option(JANET_DYNAMIC_MODULES "Enable dynamic module loading" ON)
option(JANET_DOCSTRINGS "Include docstrings" ON)
option(JANET_SOURCEMAPS "Include source maps" ON)
option(JANET_REDUCED_OS "Use reduced OS API surface" OFF)
option(JANET_ASSEMBLER "Include assembler" ON)
option(JANET_PEG "Include PEG" ON)
option(JANET_INT_TYPES "Include int types" ON)
option(JANET_PRF "Enable profiling" OFF)
option(JANET_NET "Include networking" ON)
option(JANET_IPV6 "Enable IPv6" ON)
option(JANET_EV "Include event loop" ON)
option(JANET_PROCESSES "Include process APIs" ON)
option(JANET_UMASK "Include umask" ON)
option(JANET_REALPATH "Include realpath" ON)
option(JANET_SIMPLE_GETLINE "Use simple line reader in main client" OFF)
option(JANET_EPOLL "Use epoll backend" ON)
option(JANET_KQUEUE "Use kqueue backend" ON)
option(JANET_INTERPRETER_INTERRUPT "Enable interpreter interrupts" ON)
option(JANET_FFI "Include FFI" ON)
option(JANET_FFI_JIT "Include FFI JIT" ON)
option(JANET_FILEWATCH "Include filewatch" ON)
option(JANET_CRYPTORAND "Include cryptographic random source" ON)

function(janet_assert_integer_range name min_value max_value)
  if(NOT ${name} MATCHES "^-?[0-9]+$")
    message(FATAL_ERROR "${name} must be an integer, got '${${name}}'")
  endif()
  if(${name} LESS min_value OR ${name} GREATER max_value)
    message(FATAL_ERROR "${name} must be in [${min_value}, ${max_value}], got '${${name}}'")
  endif()
endfunction()

set(JANET_NANBOX_POINTER_SHIFT "-1" CACHE STRING
  "Nanbox pointer shift (-1 disables the macro), range [-1, 4]")
janet_assert_integer_range(JANET_NANBOX_POINTER_SHIFT -1 4)

set(JANET_RECURSION_GUARD "1024" CACHE STRING "Recursion guard, range [10, 8000]")
janet_assert_integer_range(JANET_RECURSION_GUARD 10 8000)

set(JANET_MAX_PROTO_DEPTH "200" CACHE STRING "Maximum prototype depth, range [10, 8000]")
janet_assert_integer_range(JANET_MAX_PROTO_DEPTH 10 8000)

set(JANET_MAX_MACRO_EXPAND "200" CACHE STRING "Maximum macro expansion, range [1, 8000]")
janet_assert_integer_range(JANET_MAX_MACRO_EXPAND 1 8000)

set(JANET_STACK_MAX "2147483647" CACHE STRING "Maximum stack size, range [8096, 2147483647]")
janet_assert_integer_range(JANET_STACK_MAX 8096 2147483647)

if(JANET_PLATFORM_MOBILE_OR_WEB)
  set(_janet_shared_default OFF)
  set(_janet_cli_default OFF)
  set(_janet_tests_default OFF)
else()
  set(_janet_shared_default ON)
  set(_janet_cli_default ON)
  set(_janet_tests_default ON)
endif()

option(JANET_BUILD_STATIC "Build the static janet library" ON)
option(JANET_BUILD_SHARED "Build the shared janet library (Meson shared=true)" ${_janet_shared_default})
option(JANET_BUILD_CLI "Build the janet command line client" ${_janet_cli_default})
option(JANET_BUILD_TESTS "Register Janet test suites with CTest" ${_janet_tests_default})
option(JANET_BUILD_DOCS "Build doc.html from tools/gendoc.janet" OFF)
option(JANET_IOS_FRAMEWORK "Build janet as an iOS framework" OFF)
option(JANET_EMSCRIPTEN_SHELL "Build JS/WASM shell targets" OFF)
option(JANET_ENABLE_ASAN "Enable AddressSanitizer" OFF)
option(JANET_CROSS_NATIVE_TOOLS "Internal: configure native bootstrap tools" OFF)
mark_as_advanced(JANET_CROSS_NATIVE_TOOLS)

set(JANET_BOOT_EXECUTABLE "" CACHE FILEPATH
  "Prebuilt host janet-boot executable for cross compilation")
set(JANET_NATIVE_CLIENT "" CACHE FILEPATH
  "Prebuilt host janet executable for docs/tests during cross compilation")
set(JANET_HOST_C_COMPILER "" CACHE STRING
  "Host C compiler used to build native bootstrap tools during cross compilation")
