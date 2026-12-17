cmake_minimum_required(VERSION 3.24)
project(libmysql_external LANGUAGES C CXX)
include(ExternalProject)

if(NOT WIN32 OR NOT MSVC OR CMAKE_CONFIGURATION_TYPES OR __REACTOS__)
    message(FATAL_ERROR "Use a native Windows MSVC environment with single-config Ninja")
endif()
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build configuration" FORCE)
endif()
if(NOT CMAKE_BUILD_TYPE MATCHES "^(Debug|Release)$")
    message(FATAL_ERROR "Select Debug or Release")
endif()

set(version 8.4.11)
set(hash_8.4.11 eb3051164d625dd346a8203f76e0d5d5d9aec51dbe9d51788e39ec6b3f1394c2)
set(LIBMYSQL_ARCHIVE "https://cdn.mysql.com/Downloads/MySQL-8.4/mysql-8.4.11.tar.gz"
    CACHE STRING "Official release archive URL or local copy")
set(LIBMYSQL_INSTALL_DIR "${CMAKE_CURRENT_BINARY_DIR}/install" CACHE PATH "Private SDK")
set(sdk "${LIBMYSQL_INSTALL_DIR}")
get_filename_component(workspace_os "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system" ABSOLUTE)
set(EXTERNAL_BUILD_ROOT "${workspace_os}/external_build" CACHE PATH "Shared download directory")
set(EXTERNAL_BUILD_HEADER_STORAGE_ROOT "${workspace_os}/storage-windows" CACHE PATH "Storage root")

if(CMAKE_C_COMPILER_ARCHITECTURE_ID STREQUAL "ARM64")
    set(arch arm64)
elseif(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(arch x64)
else()
    set(arch Win32)
endif()
set(storage "${EXTERNAL_BUILD_HEADER_STORAGE_ROOT}/${arch}/${CMAKE_BUILD_TYPE}")
set(LIBMYSQL_OPENSSL_ROOT "${storage}" CACHE PATH "Profile-matched OpenSSL SDK")
find_file(openssl_dll NAMES libssl-3-${arch}.dll libssl-3.dll
    PATHS "${LIBMYSQL_OPENSSL_ROOT}/binary" NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_file(crypto_dll NAMES libcrypto-3-${arch}.dll libcrypto-3.dll
    PATHS "${LIBMYSQL_OPENSSL_ROOT}/binary" NO_DEFAULT_PATH NO_CACHE REQUIRED)
find_program(openssl_executable NAMES openssl HINTS "${LIBMYSQL_OPENSSL_ROOT}/binary" REQUIRED)
set(upstream_options
    "-DHAVE_CRYPTO_DLL=${crypto_dll}" "-DHAVE_OPENSSL_DLL=${openssl_dll}"
    "-DOPENSSL_EXECUTABLE=${openssl_executable}"
    -DWITHOUT_SERVER=ON -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF
    -DWITH_AUTHENTICATION_LDAP=OFF -DWITH_AUTHENTICATION_KERBEROS=OFF
    -DWITH_AUTHENTICATION_FIDO=OFF -DWITH_SYSTEM_LIBS=OFF
    -DWITH_ZLIB=bundled -DWITH_ZSTD=bundled
    "-DWITH_SSL=${LIBMYSQL_OPENSSL_ROOT}" "-DOPENSSL_ROOT_DIR=${LIBMYSQL_OPENSSL_ROOT}"
    "-DOPENSSL_INCLUDE_DIR=${LIBMYSQL_OPENSSL_ROOT}/include"
    "-DOPENSSL_SSL_LIBRARY=${LIBMYSQL_OPENSSL_ROOT}/library/libssl.lib"
    "-DOPENSSL_CRYPTO_LIBRARY=${LIBMYSQL_OPENSSL_ROOT}/library/libcrypto.lib")

set(dll "${sdk}/bin/libmysql.dll")
set(implib "${sdk}/lib/libmysql.lib")
file(MAKE_DIRECTORY "${sdk}/include/mysql")
add_library(libmysql SHARED IMPORTED GLOBAL)
set_target_properties(libmysql PROPERTIES IMPORTED_LOCATION "${dll}"
    IMPORTED_IMPLIB "${implib}" INTERFACE_INCLUDE_DIRECTORIES "${sdk}/include;${sdk}/include/mysql")
add_library(MySQL::Client ALIAS libmysql)

set(archive "${LIBMYSQL_ARCHIVE}")
if(NOT archive MATCHES "^[a-zA-Z]+://")
    cmake_path(CONVERT "${archive}" TO_CMAKE_PATH_LIST archive NORMALIZE)
endif()

# Some Windows CMake distributions have no default PEM trust store.
if(NOT DEFINED CMAKE_TLS_CAINFO)
    if(DEFINED ENV{CMAKE_TLS_CAINFO})
        set(CMAKE_TLS_CAINFO "$ENV{CMAKE_TLS_CAINFO}")
    else()
        find_package(Git QUIET)
        if(Git_FOUND)
            get_filename_component(git_program_dir "${GIT_EXECUTABLE}" DIRECTORY)
            find_file(git_ca_bundle NAMES ca-bundle.crt
                HINTS "${git_program_dir}/../usr/ssl/certs"
                      "${git_program_dir}/../etc/ssl/certs"
                NO_DEFAULT_PATH NO_CACHE)
            if(git_ca_bundle)
                set(CMAKE_TLS_CAINFO "${git_ca_bundle}")
            endif()
        endif()
    endif()
endif()

ExternalProject_Add(libmysql_build
    URL "${archive}" TLS_VERIFY TRUE URL_HASH "SHA256=${hash_${version}}"
    DOWNLOAD_DIR "${EXTERNAL_BUILD_ROOT}/.downloads/libmysql"
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
    PREFIX "${CMAKE_CURRENT_BINARY_DIR}/upstream"
    CMAKE_ARGS
        "-DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}"
        "-DCMAKE_C_COMPILER=${CMAKE_C_COMPILER}"
        "-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}"
        "-DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}"
        "-DCMAKE_PROJECT_INCLUDE=${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
        "-DPORT_SDK_DIR=${sdk}"
        ${upstream_options}
    BUILD_COMMAND "${CMAKE_COMMAND}" --build <BINARY_DIR> --target libmysql
    INSTALL_COMMAND "${CMAKE_COMMAND}" --build <BINARY_DIR> --target port_install
    INSTALL_BYPRODUCTS "${dll}" "${implib}"
    LOG_DOWNLOAD ON LOG_CONFIGURE ON LOG_BUILD ON LOG_INSTALL ON LOG_OUTPUT_ON_FAILURE ON)
ExternalProject_Add_StepDependencies(libmysql_build configure
    "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake")
ExternalProject_Add_Step(libmysql_build stage_outputs
    COMMAND "${CMAKE_COMMAND}" "-DSDK_DIR=${sdk}" "-DSTORAGE_PROFILE_DIR=${storage}"
        "-DPORT_CONFIGURATION=${CMAKE_BUILD_TYPE}" -P "${CMAKE_CURRENT_SOURCE_DIR}/stage-outputs.cmake"
    DEPENDEES install ALWAYS TRUE)
add_dependencies(libmysql libmysql_build)