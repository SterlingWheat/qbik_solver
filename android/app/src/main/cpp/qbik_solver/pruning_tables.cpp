/**
 * pruning_tables.cpp
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Builds the four pruning (lower-bound heuristic) tables via BFS.
 *
 * BFS ALGORITHM (applies to all four tables)
 * ───────────────────────────────────────────
 * We compute exact minimum distances from every (coord_a, coord_b) pair
 * to the goal (coord_a=0, coord_b=0) in the coordinate graph.
 *
 * This is equivalent to running BFS starting from the goal and expanding
 * outward, recording the distance of each node the first time it's reached.
 *
 * The coordinate graph has one node per (coord_a, coord_b) pair, with
 * edges given by the move tables:
 *   neighbor(c1, c2, move) = (moveTable1[c1][move], moveTable2[c2][move])
 *
 * CORRECTNESS
 * ───────────
 * BFS on an unweighted graph always finds shortest paths. Since every
 * move has cost 1 (HTM), BFS gives the exact min-moves lower bound.
 *
 * The resulting table satisfies the admissibility condition for IDA*:
 *   table[c] ≤ actual_min_moves(c → goal)  with equality when the
 *   two coordinates are the only ones considered.
 *
 * QUEUE IMPLEMENTATION
 * ────────────────────
 * We use a flat array as a BFS queue (frontier array pattern):
 *   - Avoids std::queue overhead (cache-unfriendly linked list)
 *   - Processes level by level: all depth-d nodes before depth-(d+1)
 *   - Memory: at most (N_COORD1 × N_COORD2) entries in the queue
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#include "pruning_tables.h"
#include <stdexcept>
#include <cstring>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// Constructor — allocate NibbleArrays
// ─────────────────────────────────────────────────────────────────────────────

PruningTables::PruningTables()
    : phase1TwistFlip(static_cast<size_t>(N_TWIST) * N_FLIP)
    , phase2CornerUD (static_cast<size_t>(N_CORNER_PERM) * N_UDSLICE_PERM)
    , phase2EdgeUD   (static_cast<size_t>(N_EDGE_PERM)   * N_UDSLICE_PERM)
{
    phase1UDSlice.fill(0xFF); // sentinel = unvisited
}

// ─────────────────────────────────────────────────────────────────────────────
// Singleton
// ─────────────────────────────────────────────────────────────────────────────

PruningTables& PruningTables::instance() {
    static PruningTables inst;
    return inst;
}

// ─────────────────────────────────────────────────────────────────────────────
// Generic BFS fill
// ─────────────────────────────────────────────────────────────────────────────

template<typename NextFn>
void PruningTables::bfsFill(NibbleArray& table,
                             size_t goalIndex,
                             int nCoord1, int nCoord2,
                             int moveCount,
                             NextFn nextFn)
{
    //
    // BFS from goalIndex outward.
    // table[goalIndex] = 0; all others = min distance from goal.
    //
    // Queue holds flat indices: index = coord1 * nCoord2 + coord2.
    //
    size_t total = static_cast<size_t>(nCoord1) * nCoord2;

    // Use a flat vector as a two-buffer queue (current and next level)
    std::vector<uint32_t> current, next;
    current.reserve(total / 4);
    next.reserve(total / 4);

    // Seed with goal
    table.set(goalIndex, 0);
    current.push_back(static_cast<uint32_t>(goalIndex));

    uint8_t depth = 0;

    while (!current.empty()) {
        ++depth;
        next.clear();

        for (uint32_t idx : current) {
            int c1 = static_cast<int>(idx) / nCoord2;
            int c2 = static_cast<int>(idx) % nCoord2;

            for (int m = 0; m < moveCount; ++m) {
                auto [nc1, nc2] = nextFn(c1, c2, m);
                size_t nidx = static_cast<size_t>(nc1) * nCoord2 + nc2;

                if (table.isUnset(nidx)) {
                    table.set(nidx, depth);
                    next.push_back(static_cast<uint32_t>(nidx));
                }
            }
        }

        std::swap(current, next);
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// PHASE 1 TABLE 1 — TwistFlip
// ─────────────────────────────────────────────────────────────────────────────

void PruningTables::buildPhase1TwistFlip() {
    //
    // table[(twist, flip)] = min moves to reach (twist=0, flip=0)
    //
    // Coordinate space: N_TWIST × N_FLIP = 2187 × 2048 = 4,480,256 states
    // Move set: all 18 HTM moves
    //
    // Transitions use twistMove and flipMove from MoveTables.
    //
    auto& MT = MoveTables::instance();

    bfsFill(phase1TwistFlip,
            /*goalIndex=*/ 0,         // twist=0, flip=0 → index = 0*2048+0 = 0
            N_TWIST, N_FLIP,
            NUM_MOVES,
            [&MT](int t, int f, int m) -> std::pair<int,int> {
                return { MT.twistMove[t][m], MT.flipMove[f][m] };
            });
}

// ─────────────────────────────────────────────────────────────────────────────
// PHASE 1 TABLE 2 — UDSlice
// ─────────────────────────────────────────────────────────────────────────────

void PruningTables::buildPhase1UDSlice() {
    //
    // table[udSlice] = min moves to reach udSlice=0
    //
    // This is a 1D BFS over 495 states — fast and exact.
    //
    // We encode it as a plain uint8_t array (not NibbleArray)
    // because 495 bytes is negligible and avoids nibble overhead.
    //
    auto& MT = MoveTables::instance();

    // Queue
    std::vector<uint16_t> current, next;
    current.reserve(N_UDSLICE);
    next.reserve(N_UDSLICE);

    phase1UDSlice[0] = 0;
    current.push_back(0);

    uint8_t depth = 0;
    while (!current.empty()) {
        ++depth;
        next.clear();
        for (uint16_t s : current) {
            for (int m = 0; m < NUM_MOVES; ++m) {
                int ns = MT.udSliceMove[s][m];
                if (phase1UDSlice[ns] == 0xFF) {
                    phase1UDSlice[ns] = depth;
                    next.push_back(static_cast<uint16_t>(ns));
                }
            }
        }
        std::swap(current, next);
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// PHASE 2 TABLE 1 — CornerUD
// ─────────────────────────────────────────────────────────────────────────────

void PruningTables::buildPhase2CornerUD() {
    //
    // table[(cornerPerm, udSlicePerm)] = min Phase-2 moves to reach (0, 0)
    //
    // Coordinate space: N_CORNER_PERM × N_UDSLICE_PERM = 40320 × 24 = 967,680
    // Move set: 10 Phase 2 moves (indices into PHASE2_MOVES)
    //
    auto& MT = MoveTables::instance();

    bfsFill(phase2CornerUD,
            /*goalIndex=*/ 0,
            N_CORNER_PERM, N_UDSLICE_PERM,
            NUM_MOVES_PHASE2,
            [&MT](int cp, int sp, int i) -> std::pair<int,int> {
                return { MT.cornerPermMove[cp][i],
                         MT.udSlicePermMove[sp][i] };
            });
}

// ─────────────────────────────────────────────────────────────────────────────
// PHASE 2 TABLE 2 — EdgeUD
// ─────────────────────────────────────────────────────────────────────────────

void PruningTables::buildPhase2EdgeUD() {
    //
    // table[(edgePerm8, udSlicePerm)] = min Phase-2 moves to reach (0, 0)
    //
    // Same structure as CornerUD but using edgePermMove instead.
    //
    auto& MT = MoveTables::instance();

    bfsFill(phase2EdgeUD,
            /*goalIndex=*/ 0,
            N_EDGE_PERM, N_UDSLICE_PERM,
            NUM_MOVES_PHASE2,
            [&MT](int ep, int sp, int i) -> std::pair<int,int> {
                return { MT.edgePermMove[ep][i],
                         MT.udSlicePermMove[sp][i] };
            });
}

// ─────────────────────────────────────────────────────────────────────────────
// Main build entry point
// ─────────────────────────────────────────────────────────────────────────────

void PruningTables::build() {
    if (built_) return;

    if (!MoveTables::instance().isBuilt()) {
        throw std::runtime_error(
            "PruningTables::build() called before MoveTables::build()");
    }

    buildPhase1TwistFlip();
    buildPhase1UDSlice();
    buildPhase2CornerUD();
    buildPhase2EdgeUD();

    built_ = true;
}

} // namespace qbik
