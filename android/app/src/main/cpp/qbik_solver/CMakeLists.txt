# CMakeLists.txt
# QBIK IA — Native Rubik's Cube Solver
# ─────────────────────────────────────────────────────────────────────────────
#
# Android NDK build configuration.
#
# INTEGRATION INTO YOUR FLUTTER PROJECT
# ──────────────────────────────────────
# 1. Copy the entire qbik_solver/ directory into your Flutter project:
#      android/app/src/main/cpp/qbik_solver/
#
# 2. In your android/app/build.gradle (module level), inside android {}:
#
#      externalNativeBuild {
#          cmake {
#              path "src/main/cpp/qbik_solver/CMakeLists.txt"
#              version "3.22.1"
#          }
#      }
#
#      defaultConfig {
#          ...
#          externalNativeBuild {
#              cmake {
#                  cppFlags "-std=c++17"
#                  abiFilters "arm64-v8a", "armeabi-v7a", "x86_64"
#              }
#          }
#      }
#
# 3. Add the Kotlin/Java bridge class at:
#      android/app/src/main/kotlin/com/qbikia/solver/NativeSolver.kt
#    (see KOTLIN BRIDGE template at the bottom of this file)
#
# 4. In your Flutter Platform Channel (Dart side):
#      const channel = MethodChannel('com.qbikia.solver/native');
#      final result = await channel.invokeMethod('solveCube', cubeString);
#
# ─────────────────────────────────────────────────────────────────────────────
#
# LIBRARY OUTPUT
# ──────────────
# Produces: libqbik_solver.so
# Loaded at runtime via:  System.loadLibrary("qbik_solver")
#
# SUPPORTED ABIs
# ──────────────
# arm64-v8a   — modern 64-bit Android (primary target)
# armeabi-v7a — older 32-bit Android (budget devices)
# x86_64      — Android emulator / Chrome OS
#
# ─────────────────────────────────────────────────────────────────────────────

cmake_minimum_required(VERSION 3.22.1)

project(
    qbik_solver
    VERSION 1.0.0
    LANGUAGES CXX
)

# ─────────────────────────────────────────────────────────────────────────────
# C++ standard — required: C++17 (structured bindings, std::optional, etc.)
# ─────────────────────────────────────────────────────────────────────────────

set(CMAKE_CXX_STANDARD          17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS        OFF)   # no GNU extensions — clean LLVM/Clang

# ─────────────────────────────────────────────────────────────────────────────
# Source files
# ─────────────────────────────────────────────────────────────────────────────

set(QBIK_SOURCES
    cube_state.cpp       # Cubie model, move application, coordinate extraction
    validator.cpp        # Physical validity checks (parity, orientation, etc.)
    move_tables.cpp      # Precomputed coordinate transition tables
    pruning_tables.cpp   # IDA* lower-bound heuristic tables (BFS-built)
    kociemba_solver.cpp  # Two-phase IDA* search engine
    solver_api.cpp       # Public API + JNI bridge
)

set(QBIK_HEADERS
    cube_defs.h
    cube_state.h
    validator.h
    move_tables.h
    pruning_tables.h
    kociemba_solver.h
    solver_api.h
)

# ─────────────────────────────────────────────────────────────────────────────
# Shared library target
# ─────────────────────────────────────────────────────────────────────────────

add_library(
    qbik_solver
    SHARED
    ${QBIK_SOURCES}
    ${QBIK_HEADERS}
)

# Make headers available to consumers of this library
target_include_directories(
    qbik_solver
    PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
)

# ─────────────────────────────────────────────────────────────────────────────
# Compiler flags
# ─────────────────────────────────────────────────────────────────────────────

# Base flags for all builds
target_compile_options(qbik_solver PRIVATE
    -Wall
    -Wextra
    -Wno-unused-parameter   # common in JNI stubs
    -fexceptions             # keep exceptions — needed for std::runtime_error
    -fPIC                   # required for shared library
)

# Release / RelWithDebInfo: maximum optimization
target_compile_options(qbik_solver PRIVATE
    $<$<CONFIG:Release>:
        -O3
        -DNDEBUG
        -fomit-frame-pointer
        -funroll-loops
        -ffast-math          # safe: no NaN in this codebase
    >
    $<$<CONFIG:RelWithDebInfo>:
        -O2
        -g
        -DNDEBUG
    >
)

# Debug: sanitizers for development
target_compile_options(qbik_solver PRIVATE
    $<$<CONFIG:Debug>:
        -O0
        -g3
        -DQBIK_DEBUG
    >
)

# ARM64-specific: enable NEON SIMD (used implicitly by the compiler for
# array operations in move/pruning table build loops)
if(ANDROID_ABI STREQUAL "arm64-v8a")
    target_compile_options(qbik_solver PRIVATE
        -march=armv8-a
        -mtune=cortex-a55     # common mid-range core; safe for all ARMv8
    )
endif()

# ARMv7: enable NEON explicitly
if(ANDROID_ABI STREQUAL "armeabi-v7a")
    target_compile_options(qbik_solver PRIVATE
        -march=armv7-a
        -mfpu=neon
        -mfloat-abi=softfp
    )
endif()

# ─────────────────────────────────────────────────────────────────────────────
# Linker flags
# ─────────────────────────────────────────────────────────────────────────────

# Strip debug symbols from release builds (reduce .so size)
target_link_options(qbik_solver PRIVATE
    $<$<CONFIG:Release>:-Wl,--strip-all>
)

# Android system libraries (Android only)
# android/log — for __android_log_print (used in solver_api.cpp)
if(ANDROID)
    find_library(ANDROID_LOG_LIB log)
    target_link_libraries(qbik_solver PRIVATE ${ANDROID_LOG_LIB})
endif()

# ─────────────────────────────────────────────────────────────────────────────
# LTO (Link-Time Optimization) — Release only
# Reduces binary size and enables cross-TU inlining of hot table lookups
# ─────────────────────────────────────────────────────────────────────────────

include(CheckIPOSupported)
check_ipo_supported(RESULT LTO_SUPPORTED OUTPUT LTO_ERROR)
if(LTO_SUPPORTED)
    set_property(TARGET qbik_solver PROPERTY
        INTERPROCEDURAL_OPTIMIZATION_RELEASE TRUE)
else()
    message(STATUS "LTO not supported: ${LTO_ERROR}")
endif()

# ─────────────────────────────────────────────────────────────────────────────
# Optional: desktop test build (non-Android)
# Activated when not cross-compiling (e.g. `cmake .. && make` on Linux/macOS).
# Builds a test runner that exercises the full pipeline.
# ─────────────────────────────────────────────────────────────────────────────

if(NOT ANDROID)
    message(STATUS "Non-Android build detected — adding test targets")

    # Static library for tests (avoids -fPIC requirement on some platforms)
    add_library(qbik_solver_static STATIC
        ${QBIK_SOURCES}
        ${QBIK_HEADERS}
    )
    target_include_directories(qbik_solver_static PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR})
    target_compile_options(qbik_solver_static PRIVATE
        -Wall -O2 -std=c++17)
    set_target_properties(qbik_solver_static PROPERTIES
        CXX_STANDARD 17
        CXX_STANDARD_REQUIRED ON)

    # Helper macro to add a test executable
    macro(add_qbik_test name source)
        add_executable(${name} ${source})
        target_link_libraries(${name} PRIVATE qbik_solver_static)
        target_include_directories(${name} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
        set_target_properties(${name} PROPERTIES
            CXX_STANDARD 17
            CXX_STANDARD_REQUIRED ON)
    endmacro()

    add_qbik_test(test_cube_state    test_cube_state.cpp)
    add_qbik_test(test_validator     test_validator.cpp)
    add_qbik_test(test_move_tables   test_move_tables.cpp)
    add_qbik_test(test_pruning_tables test_pruning_tables.cpp)
    add_qbik_test(test_kociemba_solver test_kociemba_solver.cpp)
    add_qbik_test(test_solver_api    test_solver_api.cpp)

    # CTest integration
    enable_testing()
    add_test(NAME cube_state      COMMAND test_cube_state)
    add_test(NAME validator       COMMAND test_validator)
    add_test(NAME move_tables     COMMAND test_move_tables)
    add_test(NAME pruning_tables  COMMAND test_pruning_tables)
    add_test(NAME kociemba_solver COMMAND test_kociemba_solver)
    add_test(NAME solver_api      COMMAND test_solver_api)
endif()

# ─────────────────────────────────────────────────────────────────────────────
# Build summary
# ─────────────────────────────────────────────────────────────────────────────

message(STATUS "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
message(STATUS "  QBIK IA Native Solver v${PROJECT_VERSION}")
message(STATUS "  Build type:  ${CMAKE_BUILD_TYPE}")
if(ANDROID)
message(STATUS "  Target ABI:  ${ANDROID_ABI}")
message(STATUS "  NDK version: ${ANDROID_NDK_REVISION}")
endif()
message(STATUS "  C++ standard: ${CMAKE_CXX_STANDARD}")
message(STATUS "  LTO:         ${LTO_SUPPORTED}")
message(STATUS "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")


# ═════════════════════════════════════════════════════════════════════════════
# KOTLIN BRIDGE TEMPLATE
# ═════════════════════════════════════════════════════════════════════════════
#
# File: android/app/src/main/kotlin/com/qbikia/solver/NativeSolver.kt
#
# package com.qbikia.solver
#
# import org.json.JSONObject
#
# object NativeSolver {
#
#     init { System.loadLibrary("qbik_solver") }
#
#     // Initialize tables — call once from a background coroutine at app start.
#     external fun nativeInitSolver(): Boolean
#
#     // Solve a cube — call from a background coroutine per user request.
#     external fun nativeSolveCube(
#         cubeState: String,
#         maxMoves:  Int = 25,
#         timeoutMs: Int = 5000
#     ): String   // returns JSON
#
#     // Convenience wrapper: parse JSON and return a Kotlin data class.
#     data class SolveResult(
#         val valid:   Boolean,
#         val solved:  Boolean,
#         val moves:   List<String>,
#         val error:   String
#     )
#
#     fun solve(cubeState: String, maxMoves: Int = 25, timeoutMs: Int = 5000): SolveResult {
#         val json   = JSONObject(nativeSolveCube(cubeState, maxMoves, timeoutMs))
#         val movesArr = json.getJSONArray("moves")
#         val movesList = (0 until movesArr.length()).map { movesArr.getString(it) }
#         return SolveResult(
#             valid   = json.getBoolean("valid"),
#             solved  = json.getBoolean("solved"),
#             moves   = movesList,
#             error   = json.getString("error")
#         )
#     }
# }
#
# ═════════════════════════════════════════════════════════════════════════════
# DART PLATFORM CHANNEL TEMPLATE
# ═════════════════════════════════════════════════════════════════════════════
#
# // lib/services/solver_service.dart
#
# import 'dart:convert';
# import 'package:flutter/services.dart';
#
# class SolveResult {
#   final bool valid;
#   final bool solved;
#   final List<String> moves;
#   final String error;
#   const SolveResult({required this.valid, required this.solved,
#                      required this.moves, required this.error});
# }
#
# class SolverService {
#   static const _channel = MethodChannel('com.qbikia.solver/native');
#
#   static Future<bool> initSolver() async {
#     return await _channel.invokeMethod<bool>('initSolver') ?? false;
#   }
#
#   static Future<SolveResult> solveCube(
#     String cubeState, {int maxMoves = 25, int timeoutMs = 5000}
#   ) async {
#     final jsonStr = await _channel.invokeMethod<String>('solveCube', {
#       'cubeState': cubeState,
#       'maxMoves':  maxMoves,
#       'timeoutMs': timeoutMs,
#     });
#     final m = jsonDecode(jsonStr!) as Map<String, dynamic>;
#     return SolveResult(
#       valid:  m['valid']  as bool,
#       solved: m['solved'] as bool,
#       moves:  List<String>.from(m['moves'] as List),
#       error:  m['error']  as String,
#     );
#   }
# }
#
# ═════════════════════════════════════════════════════════════════════════════
