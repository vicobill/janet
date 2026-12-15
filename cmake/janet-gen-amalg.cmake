include_guard(GLOBAL)

set(JANET_JANETC "${CMAKE_CURRENT_BINARY_DIR}/janet.c")

add_custom_command(OUTPUT "${JANET_JANETC}"
  COMMAND "${CMAKE_COMMAND}"
    "-DBOOT_EXE=${JANET_BOOT_EXECUTABLE}"
    "-DSOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}"
    "-DJANET_PATH=${JANET_INSTALL_JANET_PATH}"
    "-DOUTPUT=${JANET_JANETC}"
    -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/run-boot.cmake"
  DEPENDS
    ${JANET_BOOT_DEPENDS}
    "${JANET_GENERATED_CONF_HEADER}"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/boot/boot.janet"
  COMMENT "Generating amalgamated janet.c with janet-boot"
  VERBATIM)

set_source_files_properties("${JANET_JANETC}" PROPERTIES GENERATED TRUE)
