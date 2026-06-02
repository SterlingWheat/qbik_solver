/**
 * pruning_tables.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Pruning (lower-bound heuristic) tables for the Kociemba IDA* search.
 *
 * WHAT PRUNING TABLES DO
 * ──────────────────────
 * IDA* needs a lower-bound heuristic h(state) such that:
 *   h(state) ≤ actual minimum moves to reach goal
 *
 * If at search depth d we have already used `used` moves, and h(state) > d - used,
 * we can prune the entire subtree — it cannot possibly lead to a solution
 * within the current depth bound.
 *
 * The quality of the heuristic determines how many nodes IDA* explores.
 * A perfect heuristic prunes everything except the optimal path.
 * A poor heuristic (e.g. always returning 0) degenerates to brute-force.
 *
 * HOW WE BUILD THEM
 * ─────────────────
 * We compute the exact minimum number of moves from any coordinate pair
 * to the goal (coordinate = 0) using BFS from the goal state backwards.
 *
 * BFS is used (not DFS) because we need the true minimum distance, not
 * an approximation. BFS on a coordinate graph is efficient because the
 * graph has far fewer nodes than the full cube group.
 *
 * TABLES BUILT
 * ────────────
 * Phase 1 pruning (two independent tables, max used is the tighter bound):
 *
 *   phase1TwistFlip[twist * N_FLIP + flip]
 *     = min moves to make twist=0 AND flip=0 simultaneously
 *     = min moves to reach G1 from (twist, flip) pair
 *     Size: 2187 × 2048 = 4,480,256 entries
 *     Packed as 4-bit nibbles: 2,240,128 bytes ≈ 2.1 MB
 *     (values fit in [0,12])
 *
 *   phase1UDSlice[udSlice]
 *     = min moves to make udSlice=0
 *     Size: 495 entries — full byte (trivial size)
 *
 * Phase 2 pruning:
 *
 *   phase2CornerUD[cornerPerm * N_UDSLICE_PERM + udSlicePerm]
 *     = min Phase-2 moves to solve corner permutation AND slice permutation
 *     Size: 40320 × 24 = 967,680 entries
 *     Packed as 4-bit nibbles: 483,840 bytes ≈ 473 KB
 *     (values fit in [0,18])
 *
 *   phase2EdgeUD[edgePerm8 * N_UDSLICE_PERM + udSlicePerm]
 *     = min Phase-2 moves to solve UD-layer edge permutation AND slice perm
 *     Size: 40320 × 24 = 967,680 entries
 *     Packed as 4-bit nibbles: 483,840 bytes ≈ 473 KB
 *
 * MEMORY TOTAL
 * ────────────
 *   phase1TwistFlip:    ≈ 2.14 MB  (4-bit packed)
 *   phase1UDSlice:      ≈ 0.5 KB   (1-byte per entry)
 *   phase2CornerUD:     ≈ 473 KB   (4-bit packed)
 *   phase2EdgeUD:       ≈ 473 KB   (4-bit packed)
 *   ─────────────────────────────────
 *   Total:              ≈ 3.09 MB
 *
 * COMBINED WITH MOVE TABLES (~1.74 MB) = ~4.83 MB total RAM.
 * Acceptable for Android mid-range (typically 4–8 GB total).
 *
 * HOW THE SOLVER USES THEM
 * ────────────────────────
 * Phase 1 IDA* lower bound:
 *   h1(twist, flip, udSlice) =
 *     max(phase1TwistFlip[twist][flip],  phase1UDSlice[udSlice])
 *
 * Phase 2 IDA* lower bound:
 *   h2(cornerPerm, edgePerm8, udSlicePerm) =
 *     max(phase2CornerUD[cornerPerm][udSlicePerm],
 *         phase2EdgeUD  [edgePerm8 ][udSlicePerm])
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include "cube_defs.h"
#include "move_tables.h"
#include <vector>
#include <cstdint>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// 4-bit packed array utility
// ─────────────────────────────────────────────────────────────────────────────

/**
 * NibbleArray — stores values 0–15 in 4 bits each, halving memory usage.
 *
 * Used for pruning tables where values fit in [0,12] or [0,18].
 * Uninitialized sentinel = 0xF (15) — used during BFS to mark unvisited.
 */
class NibbleArray {
public:
    explicit NibbleArray(size_t n)
        : data_((n + 1) / 2, 0xFF),  // 0xFF = two unvisited sentinels
          size_(n)
    {}

    /** Get value at index i. Returns 0xF if unvisited. */
    uint8_t get(size_t i) const {
        uint8_t byte = data_[i >> 1];
        return (i & 1) ? (byte >> 4) : (byte & 0x0F);
    }

    /** Set value at index i. Value must be in [0, 14]. */
    void set(size_t i, uint8_t val) {
        uint8_t& byte = data_[i >> 1];
        if (i & 1) {
            byte = static_cast<uint8_t>((byte & 0x0F) | (val << 4));
        } else {
            byte = static_cast<uint8_t>((byte & 0xF0) | (val & 0x0F));
        }
    }

    /** Returns true if index i has never been set (sentinel 0xF). */
    bool isUnset(size_t i) const { return get(i) == 0xF; }

    size_t size() const { return size_; }

private:
    std::vector<uint8_t> data_;
    size_t               size_;
};

// ─────────────────────────────────────────────────────────────────────────────
// PruningTables  (singleton — built once after MoveTables)
// ─────────────────────────────────────────────────────────────────────────────

class PruningTables {
public:

    // ── Phase 1 tables ────────────────────────────────────────────────────────

    /**
     * phase1TwistFlip[twist * N_FLIP + flip]
     * = min moves to reach (twist=0, flip=0) from this (twist, flip) pair.
     *
     * Size: N_TWIST × N_FLIP = 4,480,256 nibbles ≈ 2.14 MB packed.
     * Values in [0, 12].
     */
    NibbleArray phase1TwistFlip;

    /**
     * phase1UDSlice[udSlice]
     * = min moves to reach udSlice=0 from this udSlice value.
     *
     * Size: 495 bytes. Values in [0, 7].
     */
    std::array<uint8_t, N_UDSLICE> phase1UDSlice;

    // ── Phase 2 tables ────────────────────────────────────────────────────────

    /**
     * phase2CornerUD[cornerPerm * N_UDSLICE_PERM + udSlicePerm]
     * = min Phase-2 moves to reach (cornerPerm=0, udSlicePerm=0).
     *
     * Size: N_CORNER_PERM × N_UDSLICE_PERM = 967,680 nibbles ≈ 473 KB packed.
     * Values in [0, 14].
     */
    NibbleArray phase2CornerUD;

    /**
     * phase2EdgeUD[edgePerm8 * N_UDSLICE_PERM + udSlicePerm]
     * = min Phase-2 moves to reach (edgePerm8=0, udSlicePerm=0).
     *
     * Size: N_EDGE_PERM × N_UDSLICE_PERM = 967,680 nibbles ≈ 473 KB packed.
     * Values in [0, 14].
     */
    NibbleArray phase2EdgeUD;

    // ── Lifecycle ─────────────────────────────────────────────────────────────

    /**
     * Constructor — allocates NibbleArrays (no BFS yet).
     */
    PruningTables();

    /**
     * Build all four pruning tables via BFS.
     * Requires MoveTables::instance().isBuilt() == true.
     * Safe to call multiple times (idempotent after first call).
     *
     * Approximate build time on mid-range Android:
     *   phase1TwistFlip:  ~200–400 ms
     *   phase1UDSlice:    ~1 ms
     *   phase2CornerUD:   ~50–100 ms
     *   phase2EdgeUD:     ~50–100 ms
     *   Total:            ~300–600 ms
     */
    void build();

    bool isBuilt() const { return built_; }

    /** Singleton access. */
    static PruningTables& instance();

    // ── Heuristic queries ─────────────────────────────────────────────────────

    /**
     * Phase 1 lower bound.
     * Returns the maximum of the two Phase 1 pruning table values.
     * h=0 iff (twist==0 && flip==0 && udSlice==0) i.e. state is in G1.
     */
    inline uint8_t phase1H(int twist, int flip, int udSlice) const {
        uint8_t h1 = phase1TwistFlip.get(
            static_cast<size_t>(twist) * N_FLIP + flip);
        uint8_t h2 = phase1UDSlice[udSlice];
        return h1 > h2 ? h1 : h2;
    }

    /**
     * Phase 2 lower bound.
     * Returns the maximum of the two Phase 2 pruning table values.
     * h=0 iff (cornerPerm==0 && edgePerm8==0 && udSlicePerm==0).
     */
    inline uint8_t phase2H(int cornerPerm, int edgePerm8,
                            int udSlicePerm) const {
        uint8_t h1 = phase2CornerUD.get(
            static_cast<size_t>(cornerPerm) * N_UDSLICE_PERM + udSlicePerm);
        uint8_t h2 = phase2EdgeUD.get(
            static_cast<size_t>(edgePerm8) * N_UDSLICE_PERM + udSlicePerm);
        return h1 > h2 ? h1 : h2;
    }

private:
    bool built_ = false;

    /**
     * Generic BFS that fills a NibbleArray pruning table.
     *
     * The table encodes: table[coord_pair] = min moves to reach goal_coord.
     *
     * @param table      NibbleArray to fill (already allocated, all 0xF)
     * @param goalIndex  Index of the goal state (set to distance 0)
     * @param nCoord1    Size of first coordinate dimension
     * @param nCoord2    Size of second coordinate dimension
     * @param moveCount  Number of moves to consider
     * @param nextFn     Function: (coord1, coord2, moveIdx) → (newCoord1, newCoord2)
     *                   Uses the move tables to compute transitions.
     */
    template<typename NextFn>
    void bfsFill(NibbleArray& table,
                 size_t goalIndex,
                 int nCoord1, int nCoord2,
                 int moveCount,
                 NextFn nextFn);

    void buildPhase1TwistFlip();
    void buildPhase1UDSlice();
    void buildPhase2CornerUD();
    void buildPhase2EdgeUD();
};

} // namespace qbik
