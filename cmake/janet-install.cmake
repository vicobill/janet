include_guard(GLOBAL)
include(GNUInstallDirs)
include(CMakePackageConfigHelpers)

set(JANET_PATCHED_HEADER "${CMAKE_CURRENT_BINARY_DIR}/janet_${JANET_VERSION_STRING}.h")

if(JANET_NATIVE_CLIENT_COMMAND)
  set(_janet_patch_client "${JANET_NATIVE_CLIENT_COMMAND}")
  set(_janet_patch_deps
    "${CMAKE_CURRENT_SOURCE_DIR}/tools/patch-header.janet"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/include/janet.h"
    "${JANET_GENERATED_CONF_HEADER}")
  if(JANET_NATIVE_CLIENT_TARGET)
    set(_janet_patch_client "$<TARGET_FILE:${JANET_NATIVE_CLIENT_TARGET}>")
    list(APPEND _janet_patch_deps "${JANET_NATIVE_CLIENT_TARGET}")
  endif()

  add_custom_command(OUTPUT "${JANET_PATCHED_HEADER}"
    COMMAND "${_janet_patch_client}"
      "${CMAKE_CURRENT_SOURCE_DIR}/tools/patch-header.janet"
      "${CMAKE_CURRENT_SOURCE_DIR}/src/include/janet.h"
      "${JANET_GENERATED_CONF_HEADER}"
      "${JANET_PATCHED_HEADER}"
    DEPENDS ${_janet_patch_deps}
    COMMENT "Generating janet_${JANET_VERSION_STRING}.h"
    VERBATIM)
  add_custom_target(janet_patched_header ALL DEPENDS "${JANET_PATCHED_HEADER}")
endif()

set(_janet_install_targets "")
if(TARGET janet_static)
  list(APPEND _janet_install_targets janet_static)
endif()
if(TARGET janet_shared)
  list(APPEND _janet_install_targets janet_shared)
endif()
if(TARGET janet)
  list(APPEND _janet_install_targets janet)
endif()

if(_janet_install_targets)
  install(TARGETS ${_janet_install_targets}
    EXPORT janetTargets
    RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
    LIBRARY DESTINATION "${CMAKE_INSTALL_LIBDIR}"
    ARCHIVE DESTINATION "${CMAKE_INSTALL_LIBDIR}"
    FRAMEWORK DESTINATION "${CMAKE_INSTALL_LIBDIR}")
endif()

install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/janet.1"
  DESTINATION "${CMAKE_INSTALL_MANDIR}/man1")
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/tools/.keep"
  DESTINATION "${CMAKE_INSTALL_LIBDIR}/janet")

if(TARGET janet_patched_header)
  install(FILES "${JANET_PATCHED_HEADER}"
    DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}/janet")

  if(WIN32)
    install(FILES "${JANET_PATCHED_HEADER}"
      DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}"
      RENAME janet.h)
    install(FILES "${JANET_PATCHED_HEADER}"
      DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}/janet"
      RENAME janet.h)
  else()
    install(CODE "
      set(_janet_inc \"\$ENV{DESTDIR}\${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_INCLUDEDIR}\")
      file(MAKE_DIRECTORY \"\${_janet_inc}/janet\")
      file(REMOVE \"\${_janet_inc}/janet.h\")
      file(REMOVE \"\${_janet_inc}/janet/janet.h\")
      file(CREATE_LINK \"janet/janet_${JANET_VERSION_STRING}.h\" \"\${_janet_inc}/janet.h\" SYMBOLIC RESULT _janet_link_1)
      file(CREATE_LINK \"janet_${JANET_VERSION_STRING}.h\" \"\${_janet_inc}/janet/janet.h\" SYMBOLIC RESULT _janet_link_2)
      if(NOT _janet_link_1 EQUAL 0 OR NOT _janet_link_2 EQUAL 0)
        message(WARNING \"Could not create janet.h compatibility symlinks; install copies instead\")
        file(COPY \"${JANET_PATCHED_HEADER}\" DESTINATION \"\${_janet_inc}\")
        file(COPY \"${JANET_PATCHED_HEADER}\" DESTINATION \"\${_janet_inc}/janet\")
      endif()
    ")
  endif()
endif()

if(JANET_BUILD_SHARED AND TARGET janet_shared)
  configure_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/janet.pc.in"
    "${CMAKE_CURRENT_BINARY_DIR}/janet.pc"
    @ONLY)
  install(FILES "${CMAKE_CURRENT_BINARY_DIR}/janet.pc"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/pkgconfig")
endif()

if(_janet_install_targets)
  if(JANET_SINGLE_THREADED)
    set(JANET_CONFIG_FIND_THREADS "")
  else()
    set(JANET_CONFIG_FIND_THREADS "find_dependency(Threads)")
  endif()

  configure_package_config_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/janet-config.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/janetConfig.cmake"
    INSTALL_DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/janet")

  write_basic_package_version_file(
    "${CMAKE_CURRENT_BINARY_DIR}/janetConfigVersion.cmake"
    VERSION "${JANET_VERSION_NUMERIC}"
    COMPATIBILITY SameMajorVersion)

  install(FILES
    "${CMAKE_CURRENT_BINARY_DIR}/janetConfig.cmake"
    "${CMAKE_CURRENT_BINARY_DIR}/janetConfigVersion.cmake"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/janet")
  install(EXPORT janetTargets
    FILE janetTargets.cmake
    NAMESPACE janet::
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/janet")
endif()
