/**
 * kociemba_solver.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Kociemba Two-Phase Algorithm implemented as an IDA* search.
 *
 * ALGORITHM OVERVIEW
 * ──────────────────
 *
 * The full cube group G has 43 quadrillion states. Kociemba splits the
 * solve into two phases by introducing an intermediate subgroup:
 *
 *   G1 = <U, D, L², R², F², B²>
 *
 * States in G1 have:  twist=0, flip=0, udSlice=0
 * (all corners correctly oriented, all edges correctly oriented,
 *  all UD-slice edges inside the UD-slice layer)
 *
 *   Phase 1:  any state  →  G1          (using all 18 HTM moves)
 *   Phase 2:  G1 state   →  solved      (using only 10 Phase-2 moves)
 *
 * Each phase uses IDA* (iterative deepening A*) with:
 *   - A coordinate representation (integer tuples)
 *   - Precomputed move tables for O(1) transitions
 *   - Pruning tables as admissible lower-bound heuristics
 *
 * SEARCH STRATEGY
 * ───────────────
 * We iterate over Phase 1 depth d1 from 0 upward.
 * For each Phase 1 solution found, we run Phase 2 IDA* on the resulting
 * G1 state. We track the best total solution found so far and stop when:
 *   - A solution of total length ≤ MAX_SOLUTION_LEN is found, OR
 *   - Timeout is reached, OR
 *   - All Phase 1 depths exhausted
 *
 * COORDINATE REPRESENTATION
 * ─────────────────────────
 * The solver never touches CubeState during the search — it works
 * entirely in coordinate space:
 *
 *   Phase 1 node: (twist, flip, udSlice)
 *   Phase 2 node: (cornerPerm, edgePerm8, udSlicePerm)
 *
 * Transitions: O(1) table lookups
 * Heuristic:   O(1) table lookups  (max of two pruning values)
 *
 * MOVE SEQUENCE RECONSTRUCTION
 * ────────────────────────────
 * The IDA* search records the path (sequence of move indices) as it goes.
 * At the end, Phase 1 + Phase 2 move sequences are concatenated and
 * converted to human-readable notation via MOVE_NAMES[].
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include "cube_defs.h"
#include "cube_state.h"
#include "move_tables.h"
#include "pruning_tables.h"
#include <vector>
#include <string>
#include <cstdint>
#include <chrono>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// SolverConfig — tuning parameters
// ─────────────────────────────────────────────────────────────────────────────

struct SolverConfig {
    /**
     * Maximum total solution length accepted (moves).
     * Solver stops as soon as it finds a solution ≤ this length.
     * Lower = faster but may miss the optimal solution.
     * Default: 25 (nearly all random cubes solve in ≤ 25 moves HTM).
     */
    int maxSolutionLength = 25;

    /**
     * Timeout in milliseconds.
     * Solver returns best solution found so far when this expires.
     * Default: 5000 ms (5 seconds — very conservative for mobile).
     */
    int timeoutMs = 5000;

    /**
     * Log level for debug output.
     * NONE = silent (production), INFO = phase boundaries, DEBUG = full trace.
     */
    LogLevel logLevel = LogLevel::NONE;
};

// ─────────────────────────────────────────────────────────────────────────────
// Phase1Node — coordinate triple for Phase 1 IDA*
// ─────────────────────────────────────────────────────────────────────────────

struct Phase1Node {
    int twist;    ///< [0, 2186]
    int flip;     ///< [0, 2047]
    int udSlice;  ///< [0, 494]

    bool isGoal() const {
        return twist == 0 && flip == 0 && udSlice == 0;
    }
};

// ─────────────────────────────────────────────────────────────────────────────
// Phase2Node — coordinate triple for Phase 2 IDA*
// ─────────────────────────────────────────────────────────────────────────────

struct Phase2Node {
    int cornerPerm;   ///< [0, 40319]
    int edgePerm8;    ///< [0, 40319]
    int udSlicePerm;  ///< [0, 23]

    bool isGoal() const {
        return cornerPerm == 0 && edgePerm8 == 0 && udSlicePerm == 0;
    }
};

// ─────────────────────────────────────────────────────────────────────────────
// KociembaSolver
// ─────────────────────────────────────────────────────────────────────────────

class KociembaSolver {
public:

    /**
     * Solve a cube state.
     *
     * The CubeState must already be validated (use Validator::validate first).
     * Tables must be built (MoveTables + PruningTables).
     *
     * @param state   Parsed, validated cube state
     * @param config  Solver tuning parameters
     * @return        Move sequence as vector of Move enum values (ints 0-17)
     *                Empty vector if already solved.
     *                Throws std::runtime_error on timeout with no solution found.
     */
    std::vector<int> solve(const CubeState& state,
                           const SolverConfig& config = SolverConfig{});

    /**
     * Convert a move index sequence to human-readable notation.
     * e.g. {0, 3, 5} → {"U", "R", "R'"}
     */
    static std::vector<std::string> movesToNotation(
        const std::vector<int>& moves);

    /**
     * Initialize tables (MoveTables + PruningTables).
     * Idempotent — safe to call multiple times.
     * Should be called once at app startup.
     */
    static void initTables();

    /**
     * Returns true if tables are ready for solving.
     */
    static bool tablesReady();

private:

    // ── Phase 1 IDA* ─────────────────────────────────────────────────────────

    /**
     * IDA* search for Phase 1.
     * Finds a move sequence that brings the state into G1.
     *
     * @param node      Current coordinate state
     * @param depth     Remaining depth budget
     * @param maxDepth  Total depth limit for this iteration
     * @param lastMove  Last move applied (-1 at root) — for pruning redundant moves
     * @param path      Move path accumulated so far (appended to on success)
     * @return          true if solution found within depth
     */
    bool searchPhase1(const Phase1Node& node,
                      int depth,
                      int maxDepth,
                      int lastMove,
                      std::vector<int>& path);

    /**
     * IDA* search for Phase 2.
     * Finds a move sequence (using only Phase-2 moves) that solves the cube.
     *
     * @param node      Current coordinate state (must be in G1)
     * @param depth     Remaining depth budget
     * @param maxDepth  Total depth limit for this iteration
     * @param lastMove  Last move applied (-1 at root)
     * @param path      Move path accumulated so far
     * @return          true if solution found within depth
     */
    bool searchPhase2(const Phase2Node& node,
                      int depth,
                      int maxDepth,
                      int lastMove,
                      std::vector<int>& path);

    // ── Phase 2 node construction from CubeState after Phase 1 ───────────────

    /**
     * Extract Phase2Node coordinates from a CubeState.
     * The CubeState must be in G1 (twist=0, flip=0, udSlice=0).
     */
    static Phase2Node phase2NodeFromState(const CubeState& state);

    // ── Move pruning helpers ──────────────────────────────────────────────────

    /**
     * Returns true if move m should be skipped given the last move applied.
     *
     * Prunes:
     *   1. Same-face redundancy: X followed by X, X2, X' is at best X2 or X'
     *      but never optimal — we can always reorder.
     *   2. Opposite-face commuting: U/D, R/L, F/B commute, so we fix an order.
     *
     * This is the standard Kociemba move-sequence canonicalization that
     * reduces the branching factor from 18 to ~13.3 on average.
     *
     * @param move     Candidate move to apply next (0-17)
     * @param lastMove Previously applied move (-1 if none)
     * @return         true = skip this move (redundant or non-canonical)
     */
    static bool shouldPruneMove(int move, int lastMove);

    /**
     * Phase-2 version: same logic but only for Phase-2 moves.
     *
     * @param p2MoveIdx  Index into PHASE2_MOVES[] (0-9)
     * @param lastP2Idx  Last Phase-2 move index applied (-1 if none)
     * @return           true = skip
     */
    static bool shouldPruneP2Move(int p2MoveIdx, int lastP2Idx);

    // ── Cached references (set at start of solve()) ───────────────────────────
    const MoveTables*    MT_  = nullptr;
    const PruningTables* PT_  = nullptr;

    // ── Search state ──────────────────────────────────────────────────────────
    std::chrono::steady_clock::time_point deadline_;
    bool timedOut_ = false;
    SolverConfig cfg_;
};

} // namespace qbik
