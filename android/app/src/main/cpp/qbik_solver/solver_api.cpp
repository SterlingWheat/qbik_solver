/**
 * solver_api.cpp
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Implementation of the public solver API and Android JNI bridge.
 *
 * This file is the boundary between the solver engine and the outside world.
 * It handles:
 *   1. Table initialization (call_once thread safety)
 *   2. Validation → parse → solve pipeline
 *   3. Error normalization into SolveResult
 *   4. JSON serialization for JNI/Flutter
 *   5. JNI entry points (Android only)
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#include "solver_api.h"
#include "validator.h"
#include "cube_state.h"
#include "kociemba_solver.h"

#include <mutex>
#include <stdexcept>
#include <sstream>
#include <chrono>

#ifdef __ANDROID__
#include <android/log.h>
#define QBIK_LOG_TAG "QBIK_IA"
#define QBIK_LOGI(...) __android_log_print(ANDROID_LOG_INFO,  QBIK_LOG_TAG, __VA_ARGS__)
#define QBIK_LOGE(...) __android_log_print(ANDROID_LOG_ERROR, QBIK_LOG_TAG, __VA_ARGS__)
#else
#include <cstdio>
#define QBIK_LOGI(...) do { std::printf("[QBIK INFO] "); std::printf(__VA_ARGS__); std::printf("\n"); } while(0)
#define QBIK_LOGE(...) do { std::fprintf(stderr,"[QBIK ERR] "); std::fprintf(stderr,__VA_ARGS__); std::fprintf(stderr,"\n"); } while(0)
#endif

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 1 — Table initialization (thread-safe, once)
// ─────────────────────────────────────────────────────────────────────────────

static std::once_flag  g_initFlag;
static bool            g_initSuccess = false;
static std::string     g_initError;

static void doInit() {
    try {
        auto t0 = std::chrono::steady_clock::now();

        QBIK_LOGI("Building MoveTables...");
        MoveTables::instance().build();

        auto t1 = std::chrono::steady_clock::now();
        double ms1 = std::chrono::duration<double,std::milli>(t1-t0).count();
        QBIK_LOGI("MoveTables built in %.1f ms", ms1);

        QBIK_LOGI("Building PruningTables...");
        PruningTables::instance().build();

        auto t2 = std::chrono::steady_clock::now();
        double ms2 = std::chrono::duration<double,std::milli>(t2-t1).count();
        double msTotal = std::chrono::duration<double,std::milli>(t2-t0).count();
        QBIK_LOGI("PruningTables built in %.1f ms", ms2);
        QBIK_LOGI("Total init time: %.1f ms", msTotal);

        g_initSuccess = true;

    } catch (const std::exception& e) {
        g_initError   = e.what();
        g_initSuccess = false;
        QBIK_LOGE("Init failed: %s", e.what());
    } catch (...) {
        g_initError   = "Unknown exception during solver initialization";
        g_initSuccess = false;
        QBIK_LOGE("Init failed: unknown exception");
    }
}

bool initSolver() {
    std::call_once(g_initFlag, doInit);
    return g_initSuccess;
}

bool isSolverReady() {
    return g_initSuccess &&
           MoveTables::instance().isBuilt() &&
           PruningTables::instance().isBuilt();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 2 — Input sanitization
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Sanitize the input string before validation.
 * Trims whitespace, converts lowercase to uppercase.
 * Returns the cleaned string or empty on fatal format issues.
 */
static std::string sanitizeInput(const std::string& raw) {
    std::string s;
    s.reserve(raw.size());
    for (char c : raw) {
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r') continue;
        // Convert lowercase face letters to uppercase
        if (c >= 'a' && c <= 'z') c = static_cast<char>(c - 32);
        s += c;
    }
    return s;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 3 — Main solveCube() pipeline
// ─────────────────────────────────────────────────────────────────────────────

SolveResult solveCube(const std::string& cubeState,
                       const SolverOptions& options)
{
    // ── 3.1 Guard: tables ready ───────────────────────────────────────────────
    if (!isSolverReady()) {
        // Attempt lazy init
        if (!initSolver()) {
            return SolveResult::failure(
                "Solver not initialized. initSolver() failed: " + g_initError);
        }
    }

    // ── 3.2 Sanitize input ────────────────────────────────────────────────────
    std::string cleaned = sanitizeInput(cubeState);

    if (options.debug) {
        QBIK_LOGI("solveCube: input='%s'", cleaned.c_str());
    }

    // ── 3.3 Validate ─────────────────────────────────────────────────────────
    ValidationResult vr = Validator::validate(cleaned);
    if (!vr.valid) {
        if (options.debug) {
            QBIK_LOGI("Validation failed: %s", vr.message.c_str());
        }
        return SolveResult::failure(vr.message);
    }

    // ── 3.4 Parse ─────────────────────────────────────────────────────────────
    bool parseOk = false;
    CubeState state = CubeState::fromString(cleaned, parseOk);
    if (!parseOk) {
        // Should not happen after validation passes — defensive guard
        return SolveResult::failure(
            "Internal parse error after validation (please report this bug).");
    }

    // ── 3.5 Already solved? ───────────────────────────────────────────────────
    if (state.isSolved()) {
        if (options.debug) { QBIK_LOGI("Cube is already solved."); }
        return SolveResult::alreadySolved();
    }

    // ── 3.6 Solve ─────────────────────────────────────────────────────────────
    SolverConfig cfg;
    cfg.maxSolutionLength = options.maxMoves;
    cfg.timeoutMs         = options.timeoutMs;
    cfg.logLevel          = options.debug ? LogLevel::INFO : LogLevel::NONE;

    try {
        auto t0 = std::chrono::steady_clock::now();

        KociembaSolver solver;
        std::vector<int> movesRaw = solver.solve(state, cfg);

        auto t1 = std::chrono::steady_clock::now();
        double ms = std::chrono::duration<double,std::milli>(t1-t0).count();

        std::vector<std::string> notation =
            KociembaSolver::movesToNotation(movesRaw);

        if (options.debug) {
            QBIK_LOGI("Solved in %d moves (%.1f ms)", (int)notation.size(), ms);
        }

        return SolveResult::solution(std::move(notation));

    } catch (const std::exception& e) {
        QBIK_LOGE("Solver error: %s", e.what());
        return SolveResult::failure(std::string("Solver error: ") + e.what());
    } catch (...) {
        QBIK_LOGE("Unknown solver error");
        return SolveResult::failure("Unknown internal solver error.");
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 4 — JSON serialization (for JNI bridge)
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Serialize a SolveResult to a compact JSON string.
 *
 * Format:
 *   {"valid":true,"solved":false,"moves":["R","U","R'"],"error":""}
 *   {"valid":true,"solved":true,"moves":[],"error":""}
 *   {"valid":false,"solved":false,"moves":[],"error":"<message>"}
 *
 * No external JSON library needed — the output is simple enough to
 * build manually. This keeps the library dependency-free.
 */
std::string serializeToJson(const SolveResult& r) {
    std::ostringstream oss;
    oss << "{";

    // valid
    oss << "\"valid\":" << (r.valid ? "true" : "false") << ",";

    // solved
    oss << "\"solved\":" << (r.solved ? "true" : "false") << ",";

    // moves array
    oss << "\"moves\":[";
    for (size_t i = 0; i < r.moves.size(); ++i) {
        if (i > 0) oss << ",";
        oss << "\"";
        // Escape any special chars in move notation (should be none, but safe)
        for (char c : r.moves[i]) {
            if (c == '"')  { oss << "\\\""; }
            else if (c == '\\') { oss << "\\\\"; }
            else           { oss << c; }
        }
        oss << "\"";
    }
    oss << "],";

    // error — escape for JSON
    oss << "\"error\":\"";
    for (char c : r.error) {
        if      (c == '"')  oss << "\\\"";
        else if (c == '\\') oss << "\\\\";
        else if (c == '\n') oss << "\\n";
        else if (c == '\r') oss << "\\r";
        else if (c == '\t') oss << "\\t";
        else                oss << c;
    }
    oss << "\"";

    oss << "}";
    return oss.str();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 5 — JNI bridge (Android NDK)
// ─────────────────────────────────────────────────────────────────────────────

#ifdef __ANDROID__

extern "C" {

JNIEXPORT jboolean JNICALL
Java_com_qbikia_solver_NativeSolver_nativeInitSolver(
    JNIEnv* /*env*/, jobject /*thiz*/)
{
    bool ok = initSolver();
    return ok ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jstring JNICALL
Java_com_qbikia_solver_NativeSolver_nativeSolveCube(
    JNIEnv* env, jobject /*thiz*/,
    jstring jCubeState, jint jMaxMoves, jint jTimeoutMs)
{
    // Convert JNI string to std::string
    const char* chars = env->GetStringUTFChars(jCubeState, nullptr);
    if (!chars) {
        std::string errJson = serializeToJson(
            SolveResult::failure("Failed to read cube state string from JNI."));
        return env->NewStringUTF(errJson.c_str());
    }
    std::string cubeState(chars);
    env->ReleaseStringUTFChars(jCubeState, chars);

    // Build options
    SolverOptions opts;
    opts.maxMoves  = static_cast<int>(jMaxMoves);
    opts.timeoutMs = static_cast<int>(jTimeoutMs);

    // Solve
    SolveResult result = solveCube(cubeState, opts);

    // Serialize and return
    std::string json = serializeToJson(result);
    return env->NewStringUTF(json.c_str());
}

} // extern "C"

#endif // __ANDROID__

} // namespace qbik
