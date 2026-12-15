# Janet CMake 跨平台构建迁移计划

## 产品概述

为现有 Janet C 项目补齐完整 CMake 管理构建，在保留 `build_win.bat`、`meson.build`、`meson_options.txt` 的前提下，复刻 Meson 与 Windows 脚本的构建语义，并提供面向 Android、iOS、Web Emscripten 的跨平台配置入口。构建系统本身不产生界面效果，输出为静态库、共享库、命令行程序、头文件、测试与安装产物。

## 核心功能

- 将 `meson_options.txt` 的全部功能选项映射为 CMake 选项，保持默认值、取值范围和宏定义语义一致。
- 根据选项生成 `janetconf.h`，并通过原生 bootstrap 程序生成 `janet.c`。
- 构建 `janet` 静态库或共享库、命令行客户端、原生测试客户端、Windows 资源文件、文档与补丁头文件。
- 通过 CTest 注册 Janet 测试套件，提供安装、导出产物；pkg-config 文件仅在共享库构建时生成，与 Meson 一致。
- 支持桌面 Windows MSVC 或 clang-cl、macOS/Linux GCC 或 Clang。
- 提供 Android NDK、iOS 设备与模拟器、Emscripten 的 CMakePresets 配置，默认关闭不可运行的 CLI、测试和文档目标，并启用适合移动或 Web 平台的静态库构建。

## 技术栈选择

- 构建系统：CMake 3.31 及以上，沿用项目现有最低版本要求；`CMakePresets.json` 锁定 schema v4，避免高版本 schema 与 CMake 3.31 不兼容。
- 语言标准：C99，沿用 `meson.build` 与现有 `CMakeLists.txt`。
- 测试：CTest，使用与 `meson.build` `test_files` 完全一致的显式列表，不使用 glob，避免未来新增文件被静默纳入。
- 配置入口：`CMakePresets.json`，覆盖宿主、Android、iOS、Emscripten。
- 平台工具链：复用 CMake 内置 iOS 平台、Android NDK toolchain、Emscripten toolchain，不引入额外构建系统。
- 依赖：`m`、`dl`、`rt`、`android-spawn`、`ws2_32`、`psapi`、`wsock32` 均按平台可选查找；`Threads` 在 configure 阶段无条件查找（对齐 Meson），仅在非单线程构建中进入链接接口。

## 实施方案

采用“原生 bootstrap 加目标构建”的两阶段策略。Janet 的 `janet.c` 必须由可在宿主执行的 `janet-boot` 生成，因此本机构建直接在当前构建树中构建 `janet-boot`；交叉构建时优先使用预先构建的宿主工具，外部构建作为兜底。

关键决策：

- 不修改 Meson 与批处理文件，只修正并补齐 CMake 相关文件，降低回归风险。
- 功能选项默认严格对齐 Meson；Android、iOS、Emscripten 的裁剪通过预设传递，避免隐式改变桌面行为。
- 源码列表集中定义，修复当前 `CMakeLists.txt` 中清空 `JANET_CORE_SRCS`、`wrap.`、逗号混入头文件路径等错误。
- `janet.c` 只生成一个自定义命令产物，所有库和 CLI 复用该产物，避免重复运行 bootstrap。
- 库目标命名为 `janet_static`、`janet_shared`。Unix 下两者输出名统一为 `janet`；MSVC 下共享库的导入库保留 `janet.lib`，静态库单独设置 `ARCHIVE_OUTPUT_NAME janet_static`，避免同一目录内与导入库冲突。提供 `janet::janet`、`janet::janet_static`、`janet::janet_shared` 别名，其中 `janet::janet` 优先指向共享库，静态-only 时指向静态库。
- 共享库按 Meson 设置 `VERSION 1.43.1` 与 `SOVERSION 1.43`，并在支持时以 `-fvisibility=hidden` 编译；CLI 链接共享库时增加 `-DJANET_DLL_IMPORT`。静态 CLI 也保留 `-fvisibility=hidden`（对应 Meson `lib_cflags`），仅不增加 `-DJANET_DLL_IMPORT`。
- `default_library=both` 的映射：本项目固定该语义。CMake 中 `JANET_BUILD_STATIC` 默认 ON，`JANET_BUILD_SHARED` 默认 ON（对应 Meson `shared=true`）。两者同开时同时构建并安装静态库与共享库；`JANET_BUILD_SHARED=OFF` 时按 Meson `shared=false` 分支由 CLI 直接编译 `janet.c`，不生成 pkg-config 与共享依赖导出。若此时仍保留 `JANET_BUILD_STATIC=ON` 以构建静态库，属于 CMake 为嵌入场景提供的扩展，需在说明中标注与 Meson else 分支的差异。
- `-rdynamic` 按 Meson 的项目级条件处理：非 Windows 且 `default_library != static`。本项目固定 `default_library=both`，因此非 Windows 下始终启用，包括 `JANET_BUILD_SHARED=OFF` 的 CLI；不能只加在共享库上。集中计算 `JANET_RDYNNAMIC_LINK_OPTIONS` 后目标级附加到 `janet_shared`、CLI、`janet-native` 以及树内构建的 `janet-boot`，避免污染 ExternalProject 的宿主工具。
- `b_lundef=false` 复刻：不主动添加 `--no-undefined`；若工具链或平台预设注入该选项，则在共享库链接选项追加 `-Wl,--allow-shlib-undefined` 抵消。
- 对移动和 Web 平台默认构建静态库；CLI、CTest、文档默认关闭，但保留显式开启能力。

交叉构建的时序约定：

1. 优先路径：调用方先构建宿主 native tools，并传入 `-DJANET_BOOT_EXECUTABLE=<host-build>/janet-boot` 与可选的 `-DJANET_NATIVE_CLIENT=<host-build>/janet-native`。配置阶段即校验文件存在且可执行，禁止尝试执行目标架构二进制。
2. 兜底路径：当未传入上述路径时，`janet-bootstrap.cmake` 使用 `ExternalProject_Add` 在 `${CMAKE_BINARY_DIR}/janet-native` 中构建宿主工具，并生成 stamp 文件。宿主编译器解析规则：
   - 本机构建（`CMAKE_CROSSCOMPILING=FALSE`）：`JANET_HOST_C_COMPILER` 默认取 `${CMAKE_C_COMPILER}`。
   - 交叉构建且已提供 `JANET_BOOT_EXECUTABLE`：不再要求 `JANET_HOST_C_COMPILER`。
   - 交叉构建且未提供外部 boot：`JANET_HOST_C_COMPILER` 必须显式传入，或从环境变量 `CC` 推导；否则配置阶段 `FATAL_ERROR`。绝不回退到目标编译器 `${CMAKE_C_COMPILER}`。
3. `janet.c` 的 `add_custom_command` 通过 `DEPENDS` 显式依赖该 stamp 文件；相关目标再通过 `add_dependencies` 确保 native tool 先于生成步骤可用。这样避免自定义命令直接依赖 `ExternalProject` 目标导致的时序不确定性。

性能与可靠性：

- `janet.c` 生成成本与源码规模线性相关，但仅在 boot 可执行文件或 `boot.janet` 变化时重跑。
- `run-boot.cmake` 使用 `OUTPUT_FILE` 直接写文件，避免约 1.5MB 以上输出全量驻留 `OUTPUT_VARIABLE`；同时保留 `RESULT_VARIABLE`、`ERROR_VARIABLE` 与输出目录创建。
- 可选依赖使用 `find_library` 或 `find_package`，缺失时优雅降级到空依赖列表；`Threads::Threads` 仅在非单线程构建中进入链接接口。
- 链接选项尽量目标级设置，避免全局 `add_compile_options` 影响 native tools 或第三方集成方。

## 实现细节

- 保留现有 `cmake/jenet-gen-confh.cmake` 文件名以兼容当前模块路径，但内部实现完整生成逻辑，并在注释中说明历史拼写。
- `run-boot.cmake` 增加输出目录创建、参数校验和 stderr 透传，改用 `OUTPUT_FILE`，继续沿用 `BOOT_EXE SOURCE_DIR JANET_PATH OUTPUT` 约定。
- 宏映射以仓库内 `meson.build` 为唯一权威规范，使用下节“宏映射全表”作为 `jenet-gen-confh.cmake` 的唯一事实来源，不再使用“布尔真写 `#define`、布尔假写 `#undef`”这一错误概括。
- 字符串区分 quoted 与 raw：`JANET_BUILD`、`JANET_VERSION`、`JANET_VERSION_EXTRA` 生成带引号字符串；`JANET_OS_NAME`、`JANET_ARCH_NAME`、`JANET_THREAD_LOCAL` 生成不带引号的原始文本。
- 版本处理：新增 `JANET_VERSION_STRING` 缓存变量，默认 `1.43.1`，用于解析 `major.minor.patch[-extra]`；CMake `project(VERSION ...)` 仅使用数值部分，后缀写入 `JANET_VERSION_EXTRA`，从而覆盖 Meson 对 `1.43.1-dev` 的拆分行为。
- `janetconf.h` 遮蔽防护：生成文件固定落在 `${CMAKE_CURRENT_BINARY_DIR}/janetconf.h`；所有目标的 include 目录仅加入 `src/include` 与 `${CMAKE_CURRENT_BINARY_DIR}`，**不得**加入 `src/conf`。`build_win.bat` 使用 `src/conf` 是独立构建路径，CMake 不沿用该做法；补丁头文件命令也必须使用生成版 `janetconf.h`。
- Windows CLI 加入 `janet_win.rc`，MSVC 下补 `_CRT_SECURE_NO_WARNINGS`，并链接 `ws2_32`、`psapi`、`wsock32`。
- 非 Windows 按 Meson 项目级条件计算 `-rdynamic` 并目标级附加；可见性、DLL 导入宏与 SONAME 均按目标级属性设置。
- 安装目录使用 `GNUInstallDirs`，`JANET_PATH` 默认取 `<CMAKE_INSTALL_PREFIX>/<CMAKE_INSTALL_LIBDIR>/janet`，并安装 `tools/.keep` 以确保模块目录存在。
- 补丁头文件输出名显式为 `janet_<JANET_VERSION_STRING>.h`，安装到 `<includedir>/janet/`。符号链接创建两个，与 Meson 一致：`<includedir>/janet.h -> janet/janet_<ver>.h`，以及 `<includedir>/janet/janet.h -> janet_<ver>.h`。Windows 或符号链接不可用时降级为两个复制版兼容头文件。
- 保留 `repl` 自定义目标，对应 Meson 的 `run_target('repl')`。
- 不改动 `unity/` 与 Janet 运行时源码，除非生成头文件暴露出明确的编译缺口。

### 宏映射全表（唯一事实来源）

| CMake 选项 | 生成宏 | 逻辑 | 形式 | 备注 |
| --- | --- | --- | --- | --- |
| `JANET_GIT_HASH` | `JANET_BUILD` | 直接 | quoted | 默认 `meson`，与 Meson 一致；可覆盖 |
| — | `JANET_VERSION` | 直接 | quoted | 取自 `JANET_VERSION_STRING` |
| — | `JANET_VERSION_MAJOR/MINOR/PATCH` | 解析 | raw numeric | 数值部分 |
| — | `JANET_VERSION_EXTRA` | 解析 | quoted | `-dev` 等后缀，无后缀为空 |
| `JANET_NANBOX` | `JANET_NO_NANBOX` | 取反 | define/undef | 选项真则不写 `NO` 宏 |
| `JANET_NANBOX_POINTER_SHIFT` | `JANET_NANBOX_64_POINTER_SHIFT` | 直接 | raw numeric | `-1` 时不写宏 |
| `JANET_SINGLE_THREADED` | `JANET_SINGLE_THREADED` | 直接 | define/undef | — |
| `JANET_DYNAMIC_MODULES` | `JANET_NO_DYNAMIC_MODULES` | 取反 | define/undef | — |
| `JANET_DOCSTRINGS` | `JANET_NO_DOCSTRINGS` | 取反 | define/undef | — |
| `JANET_SOURCEMAPS` | `JANET_NO_SOURCEMAPS` | 取反 | define/undef | — |
| `JANET_REDUCED_OS` | `JANET_REDUCED_OS` | 直接 | define/undef | — |
| `JANET_ASSEMBLER` | `JANET_NO_ASSEMBLER` | 取反 | define/undef | — |
| `JANET_PEG` | `JANET_NO_PEG` | 取反 | define/undef | — |
| `JANET_NET` | `JANET_NO_NET` | 取反 | define/undef | — |
| `JANET_IPV6` | `JANET_NO_IPV6` | 取反 | define/undef | — |
| `JANET_EV` + `JANET_SINGLE_THREADED` | `JANET_NO_EV` | 取反或 | define/undef | `NOT ev OR single_threaded` |
| `JANET_PROCESSES` | `JANET_NO_PROCESSES` | 取反 | define/undef | — |
| `JANET_UMASK` | `JANET_NO_UMASK` | 取反 | define/undef | — |
| `JANET_REALPATH` | `JANET_NO_REALPATH` | 取反 | define/undef | — |
| `JANET_SIMPLE_GETLINE` | `JANET_SIMPLE_GETLINE` | 直接 | define/undef | — |
| `JANET_EPOLL` | `JANET_EV_NO_EPOLL` | 取反 | define/undef | — |
| `JANET_KQUEUE` | `JANET_EV_NO_KQUEUE` | 取反 | define/undef | — |
| `JANET_INTERPRETER_INTERRUPT` | `JANET_NO_INTERPRETER_INTERRUPT` | 取反 | define/undef | — |
| `JANET_FFI` | `JANET_NO_FFI` | 取反 | define/undef | — |
| `JANET_FFI_JIT` | `JANET_NO_FFI_JIT` | 取反 | define/undef | — |
| `JANET_FILEWATCH` | `JANET_NO_FILEWATCH` | 取反 | define/undef | — |
| `JANET_CRYPTORAND` | `JANET_NO_CRYPTORAND` | 取反 | define/undef | — |
| `JANET_INT_TYPES` | `JANET_NO_INT_TYPES` | 取反 | define/undef | — |
| `JANET_PRF` | `JANET_PRF` | 直接 | define/undef | — |
| `JANET_RECURSION_GUARD` | `JANET_RECURSION_GUARD` | 直接 | raw numeric | 10..8000 |
| `JANET_MAX_PROTO_DEPTH` | `JANET_MAX_PROTO_DEPTH` | 直接 | raw numeric | 10..8000 |
| `JANET_MAX_MACRO_EXPAND` | `JANET_MAX_MACRO_EXPAND` | 直接 | raw numeric | 1..8000 |
| `JANET_STACK_MAX` | `JANET_STACK_MAX` | 直接 | raw numeric | 8096..0x7fffffff |
| `JANET_OS_NAME` | `JANET_OS_NAME` | 直接 | raw | 为空时不写宏 |
| `JANET_ARCH_NAME` | `JANET_ARCH_NAME` | 直接 | raw | 为空时不写宏 |
| `JANET_THREAD_LOCAL_PREFIX` | `JANET_THREAD_LOCAL` | 直接 | raw | 为空时不写宏；注意选项名与宏名不同 |

## 架构设计

```mermaid
flowchart LR
P[CMakePresets] --> O[选项与平台默认]
O --> B[原生 bootstrap]
B --> G[生成 janetconf.h 与 janet.c]
G --> S[静态库和共享库]
G --> C[CLI 与 native client]
S --> T[CTest 文档 安装 导出]
C --> T
```

### 模块职责

- `CMakeLists.txt`：项目入口、源码列表、目标定义、目标关系与顶层流程。
- `janet-options.cmake`：全部 CMake 选项、范围校验、Meson 到 CMake 的默认值映射，并声明 `JANET_BUILD_STATIC`/`JANET_BUILD_SHARED` 默认值及与 Meson `shared`/`default_library` 的对应关系。
- `janet-platform.cmake`：平台识别、依赖查找、目标级编译和链接选项、平台默认构建行为；显式处理可见性、MSVC 输出名冲突、`-rdynamic` 作用域与 `b_lundef=false`。
- `janet-bootstrap.cmake`：宿主 native tools 构建或外部可执行文件路径校验，明确 `JANET_HOST_C_COMPILER` 解析规则并定义 stamp 依赖顺序。
- `jenet-gen-confh.cmake`：按“宏映射全表”生成构建目录中的 `janetconf.h`，并保证不引入 `src/conf` 遮蔽。
- `janet-gen-amalg.cmake`：调用 `run-boot.cmake` 生成 `janet.c`，并把生成的 `janet.c` 暴露给库和 CLI 目标复用。
- `janet-install.cmake`：安装规则、导出集、配置包、条件化 pkg-config、版本化补丁头文件、两个符号链接及降级方案。

### 选项映射

- 整数选项：`JANET_NANBOX_POINTER_SHIFT` 范围为 -1 到 4；`JANET_RECURSION_GUARD` 和 `JANET_MAX_PROTO_DEPTH` 为 10 到 8000；`JANET_MAX_MACRO_EXPAND` 为 1 到 8000；`JANET_STACK_MAX` 为 8096 到 `0x7fffffff`。
- 字符串选项：`JANET_GIT_HASH` 默认 `meson`，`JANET_OS_NAME`、`JANET_ARCH_NAME`、`JANET_THREAD_LOCAL_PREFIX` 默认空；另有 `JANET_VERSION_STRING` 默认 `1.43.1`。
- 布尔功能选项：`JANET_SINGLE_THREADED`、`JANET_NANBOX`、`JANET_DYNAMIC_MODULES`、`JANET_DOCSTRINGS`、`JANET_SOURCEMAPS`、`JANET_REDUCED_OS`、`JANET_ASSEMBLER`、`JANET_PEG`、`JANET_INT_TYPES`、`JANET_PRF`、`JANET_NET`、`JANET_IPV6`、`JANET_EV`、`JANET_PROCESSES`、`JANET_UMASK`、`JANET_REALPATH`、`JANET_SIMPLE_GETLINE`、`JANET_EPOLL`、`JANET_KQUEUE`、`JANET_INTERPRETER_INTERRUPT`、`JANET_FFI`、`JANET_FFI_JIT`、`JANET_FILEWATCH`、`JANET_CRYPTORAND` 默认值与 Meson 一致。
- 构建控制选项及默认值：`JANET_BUILD_STATIC=ON`（对应 Meson `default_library=both` 的静态部分）、`JANET_BUILD_SHARED=ON`（对应 Meson `shared=true`）、`JANET_BUILD_CLI=ON`、`JANET_BUILD_TESTS=ON`、`JANET_BUILD_DOCS=OFF`、`JANET_IOS_FRAMEWORK=OFF`、`JANET_EMSCRIPTEN_SHELL=OFF`、`JANET_ENABLE_ASAN=OFF`。移动/Web 预设会覆盖这些默认值。
- 交叉构建输入：`JANET_BOOT_EXECUTABLE`、`JANET_NATIVE_CLIENT`、`JANET_HOST_C_COMPILER`。

### 平台预设

- `host-default`：桌面默认，Meson 等价行为，构建 CLI、静态库、共享库和测试。
- `host-asan`：在宿主启用 AddressSanitizer，对应 `build_win.bat` 的 `SANITIZE` 思路。
- `android-arm64` 与 `android-armv7`：使用 `ANDROID_NDK_ROOT` 下的 CMake toolchain，启用 `ANDROID_ABI`，默认静态库，关闭 CLI、测试、文档。
- `ios-device` 与 `ios-simulator`：使用 `CMAKE_SYSTEM_NAME=iOS`，区分 `iphoneos` 与 `iphonesimulator`，默认静态库和可选 framework。
- `emscripten`：使用 `EMSDK` 下的 Emscripten toolchain，默认静态库，可选生成 JS 与 WASM shell，并关闭动态模块、进程、网络、事件循环、文件监听和 FFI JIT。
- 所有预设使用 `CMakePresets.json` schema v3。

## 目录结构

本次改动集中在 CMake 构建系统文件，原有 Meson、批处理、运行时源码和 Unity 桥接源码保持不变。

```text
janet/
├── CMakeLists.txt                      # [MODIFY] 重写项目入口：修复源文件列表和目标定义；生成 janetconf.h 与 janet.c；定义 janet_static、janet_shared、janet CLI、native client、文档、CTest、安装与导出目标；接入全部 cmake 辅助模块。
├── CMakePresets.json                   # [NEW] schema v3，提供 host-default、host-asan、android-arm64、android-armv7、ios-device、ios-simulator、emscripten 配置，预设生成器、工具链、平台 ABI 和构建控制选项。
├── cmake/
│   ├── janet-options.cmake             # [MODIFY] 定义全部 JANET_* 选项、默认值、整数范围校验、字符串选项和构建控制选项；声明与 Meson shared/default_library 的对应关系。
│   ├── janet-platform.cmake            # [NEW] 识别 Windows、Android、iOS、Emscripten 与桌面 Unix；按平台设置默认构建目标；查找可选系统库；设置目标级编译和链接选项，处理可见性、MSVC 输出名冲突、-rdynamic 与 b_lundef=false。
│   ├── janet-bootstrap.cmake           # [NEW] 处理 native bootstrap：本机构建 janet-boot；交叉构建时校验外部 JANET_BOOT_EXECUTABLE/JANET_NATIVE_CLIENT，解析 JANET_HOST_C_COMPILER，或用 ExternalProject 构建宿主工具并生成 stamp 依赖。
│   ├── jenet-gen-confh.cmake           # [MODIFY] 保留历史文件名；按“宏映射全表”在构建目录生成 janetconf.h，覆盖版本、功能开关、数值限制、quoted/raw 字符串和自定义宏名差异，避免 src/conf 遮蔽。
│   ├── janet-gen-amalg.cmake           # [MODIFY] 封装 janet.c 生成规则，调用 run-boot.cmake，并把生成的 janet.c 暴露给库和 CLI 目标复用。
│   ├── run-boot.cmake                  # [MODIFY] 增强现有脚本：校验必需参数、创建输出目录、改用 OUTPUT_FILE、透传错误输出，保持现有调用约定不变。
│   ├── janet-gen-docs.cmake            # [MODIFY] 使用 native client 执行 tools/gendoc.janet，生成 doc.html 自定义目标。
│   ├── janet-run-tests.cmake           # [MODIFY] 使用与 meson.build 一致的 33 项显式测试列表注册 CTest，不使用 glob。
│   ├── janet-install.cmake             # [NEW] 配置 GNUInstallDirs、安装库与 CLI、安装 janet_<version>.h、创建模块目录、生成条件化 janet.pc、安装 CMake 包配置文件，并创建两个符号链接或复制版降级头文件。
│   ├── janet-config.cmake.in           # [NEW] CMake 包配置模板，导出 janet::janet、janet::janet_static、janet::janet_shared 目标并提供 include 目录。
│   └── janet.pc.in                     # [NEW] pkg-config 模板，仅在共享库构建时生成，输出版本、includedir、libdir、Cflags 与 Libs。
```

## 验证计划

- 在 Windows 宿主执行 CMake 配置、构建和 CTest，验证 CLI、静态库、共享库和测试结果。
- 检查 MSVC 下 `janet_static.lib` 与 `janet.lib` 导入库不再冲突，并验证 `janet_shared` 的 `VERSION`/`SOVERSION` 属性。
- 检查共享库和 CLI 的编译参数中包含 `-fvisibility=hidden`，且 CLI 链接共享库时包含 `-DJANET_DLL_IMPORT`；静态 CLI 不含 `JANET_DLL_IMPORT` 但仍含 `-fvisibility=hidden`。
- 检查非 Windows 下 `-rdynamic` 已附加到 CLI 与共享库，且 `JANET_BUILD_SHARED=OFF` 时 CLI 仍带该选项；检查未出现 `--no-undefined` 或已被抵消。
- 检查 include 路径仅含 `src/include` 与构建目录，不含 `src/conf`；生成的 `janetconf.h` 未被静态头文件遮蔽。
- 检查安装目录中同时存在两个符号链接或对应降级文件，版本化头文件名与 `JANET_VERSION_STRING` 一致。
- 检查交叉构建未提供 `JANET_BOOT_EXECUTABLE` 且未提供 `JANET_HOST_C_COMPILER` 时配置阶段直接报错，不会使用目标编译器构建 boot。
- 用 CMakePresets 验证 Android、iOS、Emscripten 的配置阶段；若本机缺少 NDK、Xcode 或 EMSDK，则明确记录为跳过，不伪造通过结果。
- 检查生成的 `janetconf.h` 与“宏映射全表”一致，重点核对正反逻辑、quoted/raw、选项名与宏名差异、`JANET_NO_EV` 和数值边界。
- 检查生成的 `janet.c` 只生成一次，且测试、文档和安装目标都复用同一产物；检查单线程构建不链 `Threads::Threads`，但 configure 阶段仍执行 `find_package(Threads)`。
