/**
 * solver_api.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Public API surface — the only header Flutter/JNI consumers need.
 *
 * Usage (C++):
 *   #include "solver_api.h"
 *   qbik::initSolver();                            // once at app start
 *   auto r = qbik::solveCube("UUUUU...BBB");       // per solve request
 *   if (r.valid && !r.solved) use(r.moves);
 *
 * Usage (JNI bridge — see solver_api.cpp):
 *   The JNI entry points wrap these two functions directly.
 *   Flutter Platform Channels call the JNI bridge.
 *
 * Design principles:
 *   • Single entry point — one function does everything
 *   • Zero allocation on the hot path after init
 *   • All errors surface as SolveResult.error strings (never throws to caller)
 *   • Thread-safe reads after initSolver() completes
 *   • initSolver() is idempotent and safe to call from multiple threads
 *     (protected by a call_once guard internally)
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include <string>
#include <vector>
#include <cstdint>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// SolveResult
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Result of a solveCube() call.
 *
 * Interpretation matrix:
 *   valid=true,  solved=true,  moves.empty()  → cube was already solved
 *   valid=true,  solved=false, moves.size()>0 → solution found
 *   valid=false, error non-empty              → validation or solver error
 */
struct SolveResult {
    /** true iff the input was a valid, physically reachable cube state. */
    bool valid = false;

    /** true iff the cube was already in the solved state. */
    bool solved = false;

    /**
     * Solution move sequence in standard Rubik's notation.
     * e.g. {"R", "U", "R'", "U'"}
     * Empty when solved=true or valid=false.
     */
    std::vector<std::string> moves;

    /**
     * Human-readable error description.
     * Non-empty only when valid=false.
     * Suitable for display in Flutter UI.
     */
    std::string error;

    /**
     * Number of moves in the solution.
     * Convenience alias for moves.size().
     */
    int moveCount() const { return static_cast<int>(moves.size()); }

    // ── Factory helpers ───────────────────────────────────────────────────────

    static SolveResult alreadySolved() {
        SolveResult r;
        r.valid  = true;
        r.solved = true;
        return r;
    }

    static SolveResult solution(std::vector<std::string> m) {
        SolveResult r;
        r.valid  = true;
        r.solved = false;
        r.moves  = std::move(m);
        return r;
    }

    static SolveResult failure(std::string err) {
        SolveResult r;
        r.valid = false;
        r.error = std::move(err);
        return r;
    }
};

// ─────────────────────────────────────────────────────────────────────────────
// SolverOptions — optional tuning for solveCube()
// ─────────────────────────────────────────────────────────────────────────────

struct SolverOptions {
    /**
     * Maximum solution length in moves (HTM).
     * Lower = faster but may not find any solution if the optimal is longer.
     * Range: [1, 30]. Default: 25.
     */
    int maxMoves = 25;

    /**
     * Solver timeout in milliseconds.
     * If exceeded before a solution is found, returns an error.
     * Default: 5000 ms. Recommended minimum for mobile: 3000 ms.
     */
    int timeoutMs = 5000;

    /**
     * Enable debug logging to stdout.
     * false = silent (production). true = phase info + timing.
     */
    bool debug = false;
};

// ─────────────────────────────────────────────────────────────────────────────
// initSolver()
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Initialize the solver engine: build all move tables and pruning tables.
 *
 * MUST be called once before the first solveCube() call.
 * Safe to call multiple times (idempotent).
 * Safe to call from a background thread.
 * NOT safe to call concurrently from multiple threads simultaneously
 * — use a single init call at startup.
 *
 * Approximate wall-clock time:
 *   Desktop (x86):    ~600 ms
 *   Android mid-range: ~800–1200 ms
 *   Android low-end:   ~1500–2500 ms
 *
 * Recommended: call from app startup / splash screen with a loading indicator.
 *
 * @return true on success, false if initialization failed (check stderr).
 */
bool initSolver();

/**
 * Returns true iff initSolver() has been called successfully.
 * solveCube() will fail fast if this returns false.
 */
bool isSolverReady();

// ─────────────────────────────────────────────────────────────────────────────
// solveCube() — main entry point
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Solve a Rubik's cube from its sticker string representation.
 *
 * INPUT FORMAT
 * ────────────
 * A 54-character string, one character per sticker, in face order:
 *   U(0-8) R(9-17) F(18-26) D(27-35) L(36-44) B(45-53)
 *
 * Each character must be one of: 'U', 'R', 'F', 'D', 'L', 'B'
 * representing the color of the center sticker of that face.
 *
 * Example (solved cube):
 *   "UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB"
 *
 * FACE ORDER DIAGRAM
 *              U U U
 *              U U U
 *              U U U
 *   L L L   F F F   R R R   B B B
 *   L L L   F F F   R R R   B B B
 *   L L L   F F F   R R R   B B B
 *              D D D
 *              D D D
 *              D D D
 *
 * ORIENTATION CONVENTION
 * ──────────────────────
 * The solver does NOT assume white-on-top / green-in-front.
 * It solves for the orientation defined by the center stickers.
 * The solution moves assume the cube is held with:
 *   - U face on top
 *   - F face facing the solver
 *
 * THREAD SAFETY
 * ─────────────
 * solveCube() is stateless with respect to shared mutable data after
 * initSolver() completes. Multiple calls from different threads are safe.
 *
 * @param cubeState  54-character sticker string (see format above)
 * @param options    Optional solver tuning parameters
 * @return           SolveResult (never throws — all errors in .error field)
 */
SolveResult solveCube(const std::string& cubeState,
                       const SolverOptions& options = SolverOptions{});

/**
 * Serialize a SolveResult to a compact JSON string.
 * Useful for logging, debugging, and the JNI bridge.
 * Format: {"valid":bool,"solved":bool,"moves":[...],"error":"..."}
 */
std::string serializeToJson(const SolveResult& result);

// ─────────────────────────────────────────────────────────────────────────────
// JNI bridge declarations (Android NDK)
// ─────────────────────────────────────────────────────────────────────────────

#ifdef __ANDROID__
#include <jni.h>

extern "C" {

/**
 * JNI entry point: initialize solver tables.
 * Called from Dart via Platform Channel at app start.
 *
 * Java signature:
 *   native boolean nativeInitSolver();
 *
 * Returns JNI_TRUE on success, JNI_FALSE on failure.
 */
JNIEXPORT jboolean JNICALL
Java_com_qbikia_solver_NativeSolver_nativeInitSolver(
    JNIEnv* env, jobject thiz);

/**
 * JNI entry point: solve a cube.
 * Called from Dart via Platform Channel per solve request.
 *
 * Java signature:
 *   native String nativeSolveCube(String cubeState, int maxMoves, int timeoutMs);
 *
 * Returns a JSON string:
 *   success: {"valid":true,"solved":false,"moves":["R","U","R'"],"error":""}
 *   already solved: {"valid":true,"solved":true,"moves":[],"error":""}
 *   error:   {"valid":false,"solved":false,"moves":[],"error":"...message..."}
 *
 * JSON format chosen for easy Dart parsing via jsonDecode().
 */
JNIEXPORT jstring JNICALL
Java_com_qbikia_solver_NativeSolver_nativeSolveCube(
    JNIEnv* env, jobject thiz,
    jstring cubeState, jint maxMoves, jint timeoutMs);

} // extern "C"
#endif // __ANDROID__

} // namespace qbik
