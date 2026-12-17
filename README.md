# libmysql external build

This formula builds the MySQL C client from MySQL Community Server 8.4.11 from the [official source archive](https://cdn.mysql.com/Downloads/MySQL-8.4/mysql-8.4.11.tar.gz). It verifies the SHA-256 recorded in `CMakeLists.txt`.

From an MSVC developer command prompt with CMake 3.24 or later and Ninja on PATH:

```powershell
cmake --preset windows-release
cmake --build --preset windows-release
```

Use `windows-debug` for a Debug SDK. Provision the matching ca2 OpenSSL SDK first and put the OpenSSL command-line tool on PATH. The build uses its headers and import libraries, plus the compression sources bundled in the official MySQL release.

The formula stages `libmysql.dll`, `libmysql.lib`, the Debug PDB, and headers under `include/mysql` in the selected Windows storage profile. The imported CMake target is `MySQL::Client`.

These presets target modern Windows and MSVC.