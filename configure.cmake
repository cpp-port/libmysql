if(NOT CMAKE_CURRENT_SOURCE_DIR STREQUAL CMAKE_SOURCE_DIR)
    return()
endif()

function(add_port_install)
    set_target_properties(libmysql PROPERTIES PREFIX "" OUTPUT_NAME libmysql DEBUG_POSTFIX "")
    set(headers
        errmsg.h my_command.h my_compress.h my_list.h mysql.h mysql_com.h mysql_time.h field_types.h)
    list(TRANSFORM headers PREPEND "${CMAKE_SOURCE_DIR}/include/")
    set(header_dir "${PORT_SDK_DIR}/include/mysql")
    set(pdb_commands)
    if(CMAKE_BUILD_TYPE STREQUAL "Debug")
        target_link_options(libmysql PRIVATE /DEBUG)
        list(APPEND pdb_commands COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_PDB_FILE:libmysql>" "${PORT_SDK_DIR}/bin/")
    endif()
    add_custom_target(port_install
        COMMAND "${CMAKE_COMMAND}" -E make_directory
            "${header_dir}/mysql" "${PORT_SDK_DIR}/bin" "${PORT_SDK_DIR}/lib"
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:libmysql>" "${PORT_SDK_DIR}/bin/libmysql.dll"
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_LINKER_FILE:libmysql>" "${PORT_SDK_DIR}/lib/libmysql.lib"
        ${pdb_commands}
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different ${headers}
            "${CMAKE_BINARY_DIR}/include/mysql_version.h" "${CMAKE_BINARY_DIR}/include/mysqld_error.h"
            "${header_dir}/"
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "${CMAKE_SOURCE_DIR}/include/mysql/client_plugin.h"
            "${CMAKE_SOURCE_DIR}/include/mysql/plugin_auth_common.h"
            "${CMAKE_SOURCE_DIR}/include/mysql/udf_registration_types.h"
            "${header_dir}/mysql/"
        DEPENDS libmysql VERBATIM)
endfunction()
cmake_language(DEFER CALL add_port_install)