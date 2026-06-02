/**
 * move_tables.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Precomputed coordinate transition tables for the Kociemba two-phase solver.
 *
 * WHY THESE TABLES EXIST
 * ──────────────────────
 * The IDA* search operates over abstract coordinates, not cubie arrays.
 * Instead of applying a move to a full CubeState (and then recomputing
 * the coordinate from scratch), we precompute:
 *
 *   newCoord = table[oldCoord][move]
 *
 * This reduces each "apply move + extract coordinate" from O(8) or O(12)
 * operations to a single array lookup — critical for the millions of nodes
 * evaluated per solve on mobile hardware.
 *
 * TABLES BUILT
 * ────────────
 * Phase 1 (all 18 moves):
 *   twistMove    [N_TWIST   = 2187][18]   ← new twist   after move
 *   flipMove     [N_FLIP    = 2048][18]   ← new flip    after move
 *   udSliceMove  [N_UDSLICE =  495][18]   ← new udSlice after move
 *
 * Phase 2 (10 moves only: U U2 U' D D2 D' R2 F2 L2 B2):
 *   cornerPermMove  [N_CORNER_PERM = 40320][10]  ← new cornerPerm
 *   edgePermMove    [N_EDGE_PERM   = 40320][10]  ← new edgePerm8
 *   udSlicePermMove [N_UDSLICE_PERM =   24][10]  ← new udSlicePerm
 *
 * GENERATION STRATEGY
 * ───────────────────
 * For each table and each coordinate value c:
 *   1. Reconstruct a canonical CubeState that has coordinate c
 *      (and all other coordinates = 0 / identity).
 *   2. Apply the move to that CubeState.
 *   3. Read back the coordinate from the resulting state.
 *   4. Store the result.
 *
 * This is done once at startup (~50–150 ms on mobile). The tables are
 * then kept in RAM for the lifetime of the solver session.
 *
 * MEMORY LAYOUT
 * ─────────────
 * All tables use int16_t (2 bytes per entry) — all values fit in int16_t.
 *
 *   twistMove:        2187 × 18 × 2 =  78,732 bytes  ≈  77 KB
 *   flipMove:         2048 × 18 × 2 =  73,728 bytes  ≈  72 KB
 *   udSliceMove:       495 × 18 × 2 =  17,820 bytes  ≈  17 KB
 *   cornerPermMove:  40320 × 10 × 4 = 1,612,800 bytes ≈ 1.5 MB
 *   edgePermMove:    40320 × 10 × 4 = 1,612,800 bytes ≈ 1.5 MB
 *   udSlicePermMove:    24 × 10 × 2 =     480 bytes  ≈   1 KB
 *   ────────────────────────────────────────────────────────
 *   Total:                                            ≈ 1.74 MB
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include "cube_defs.h"
#include "cube_state.h"
#include <array>
#include <cstdint>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// MoveTables  (singleton — built once, used everywhere)
// ─────────────────────────────────────────────────────────────────────────────

class MoveTables {
public:

    // ── Phase 1 tables ────────────────────────────────────────────────────────

    /**
     * twistMove[t][m] = twist coordinate after applying move m to a state
     * with twist = t (all other coords at identity).
     *
     * t ∈ [0, 2186],  m ∈ [0, 17]
     */
    std::array<std::array<int16_t, NUM_MOVES>, N_TWIST> twistMove;

    /**
     * flipMove[f][m] = flip coordinate after applying move m.
     *
     * f ∈ [0, 2047],  m ∈ [0, 17]
     */
    std::array<std::array<int16_t, NUM_MOVES>, N_FLIP> flipMove;

    /**
     * udSliceMove[s][m] = udSlice coordinate after applying move m.
     *
     * s ∈ [0, 494],  m ∈ [0, 17]
     */
    std::array<std::array<int16_t, NUM_MOVES>, N_UDSLICE> udSliceMove;

    // ── Phase 2 tables ────────────────────────────────────────────────────────

    /**
     * cornerPermMove[cp][i] = cornerPerm after applying PHASE2_MOVES[i].
     *
     * cp ∈ [0, 40319],  i ∈ [0, 9]  (indexes into PHASE2_MOVES array)
     */
    std::array<std::array<int32_t, NUM_MOVES_PHASE2>, N_CORNER_PERM> cornerPermMove;

    /**
     * edgePermMove[ep][i] = edgePerm8 after applying PHASE2_MOVES[i].
     *
     * ep ∈ [0, 40319],  i ∈ [0, 9]
     */
    std::array<std::array<int32_t, NUM_MOVES_PHASE2>, N_EDGE_PERM> edgePermMove;

    /**
     * udSlicePermMove[sp][i] = udSlicePerm after applying PHASE2_MOVES[i].
     *
     * sp ∈ [0, 23],  i ∈ [0, 9]
     */
    std::array<std::array<int16_t, NUM_MOVES_PHASE2>, N_UDSLICE_PERM> udSlicePermMove;

    // ── Lifecycle ─────────────────────────────────────────────────────────────

    /**
     * Populate all six tables.
     * Must be called once before any solve attempt.
     * Safe to call multiple times (idempotent after first call).
     *
     * Approximate build time on mid-range Android:
     *   Phase 1 tables: ~5–15 ms
     *   Phase 2 tables: ~80–150 ms
     *   Total:          ~90–165 ms
     */
    void build();

    /**
     * Returns true if build() has been called successfully.
     */
    bool isBuilt() const { return built_; }

    /**
     * Singleton access.
     * The solver holds one global instance. Not thread-safe for build(),
     * but read-safe once built (tables are immutable after build()).
     */
    static MoveTables& instance();

private:
    bool built_ = false;

    void buildTwistMove();
    void buildFlipMove();
    void buildUDSliceMove();
    void buildCornerPermMove();
    void buildEdgePermMove();
    void buildUDSlicePermMove();

public:
    // ── Coordinate reconstruction helpers (also used by pruning_tables) ──────
    //
    // To build table[c][m], we need a CubeState whose coordinate equals c
    // while all other coordinates are at their identity value (0).
    //
    // Each reconstruction function inverts the coordinate encoding:
    //   twist c    → set corners[i].orient from the base-3 digits of c
    //   flip  f    → set edges[i].orient   from the base-2 digits of f
    //   udSlice s  → place slice edges at the 4 positions encoded by s
    //   cornerPerm → decode Lehmer rank c into a corner permutation
    //   edgePerm8  → decode Lehmer rank e into an edge permutation (slots 0-7)
    //   udSlicePerm→ decode Lehmer rank p into edge permutation (slots 8-11)
    //
    // These are the inverses of the getter functions in CubeState.

    static CubeState stateFromTwist(int twist);
    static CubeState stateFromFlip(int flip);
    static CubeState stateFromUDSlice(int udSlice);
    static CubeState stateFromCornerPerm(int cp);
    static CubeState stateFromEdgePerm8(int ep);
    static CubeState stateFromUDSlicePerm(int sp);

    /**
     * Decode a Lehmer-rank integer into a permutation array.
     * Inverse of CubeState::lehmerRank().
     *
     * @param rank   value in [0, n!)
     * @param n      length of the permutation
     * @param out    output array of size n, filled with a permutation of [0,n)
     */
    static void lehmerDecode(int rank, int n, uint8_t* out);
};

} // namespace qbik
