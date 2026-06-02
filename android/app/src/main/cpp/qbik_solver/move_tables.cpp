/**
 * move_tables.cpp
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Builds the six precomputed coordinate transition tables.
 *
 * Build algorithm for every table:
 *
 *   for each coordinate value c in [0, N):
 *     state = reconstructStateFromCoordinate(c)
 *     for each move m in applicable moves:
 *       state2 = state; state2.applyMove(m)
 *       table[c][m] = extractCoordinate(state2)
 *
 * The reconstruction functions are the exact inverses of the coordinate
 * getters in CubeState. They set only the relevant cubies, leaving all
 * others in their identity position/orientation.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#include "move_tables.h"
#include "cube_state.h"
#include <stdexcept>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// Singleton
// ─────────────────────────────────────────────────────────────────────────────

MoveTables& MoveTables::instance() {
    static MoveTables inst;
    return inst;
}

// ─────────────────────────────────────────────────────────────────────────────
// Lehmer decode  (inverse of CubeState::lehmerRank)
// ─────────────────────────────────────────────────────────────────────────────

void MoveTables::lehmerDecode(int rank, int n, uint8_t* out) {
    //
    // Reconstruct the permutation whose Lehmer rank equals `rank`.
    //
    // Algorithm:
    //   For position i from 0 to n-1:
    //     digit[i] = rank / (n-1-i)!
    //     rank    %= (n-1-i)!
    //   digit[i] = "how many available values are smaller than out[i]"
    //
    //   Recover the actual values using a sorted list of remaining choices:
    //     available = {0, 1, 2, ..., n-1}
    //     out[i] = available[ digit[i] ]
    //     remove out[i] from available
    //
    uint8_t available[12];     // max n we use is 12
    for (int i = 0; i < n; ++i) available[i] = static_cast<uint8_t>(i);

    int remaining = n;
    for (int i = 0; i < n; ++i) {
        int fact = FACTORIAL[remaining - 1];
        int digit = rank / fact;
        rank      %= fact;
        --remaining;

        out[i] = available[digit];

        // Remove available[digit] by shifting left
        for (int j = digit; j < remaining; ++j) {
            available[j] = available[j + 1];
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 1 — State reconstruction helpers
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Build a CubeState whose getTwist() == twist.
 * All other fields: identity (corners in place, edges in place, all orient 0).
 * The 8th corner's orientation is derived from the constraint sum ≡ 0 mod 3.
 */
CubeState MoveTables::stateFromTwist(int twist) {
    CubeState s;  // identity

    // Decode base-3 digits of `twist` into corners[0..6].orient
    int t = twist;
    int parity = 0;
    for (int i = NUM_CORNERS - 2; i >= 0; --i) {
        s.corners[i].orient = static_cast<uint8_t>(t % 3);
        parity += s.corners[i].orient;
        t /= 3;
    }
    // Corner 7's orientation: make sum divisible by 3
    s.corners[NUM_CORNERS - 1].orient =
        static_cast<uint8_t>((3 - (parity % 3)) % 3);

    return s;
}

/**
 * Build a CubeState whose getFlip() == flip.
 * All other fields: identity.
 * The 12th edge's orientation is derived from sum ≡ 0 mod 2.
 */
CubeState MoveTables::stateFromFlip(int flip) {
    CubeState s;  // identity

    int f = flip;
    int parity = 0;
    for (int i = NUM_EDGES - 2; i >= 0; --i) {
        s.edges[i].orient = static_cast<uint8_t>(f & 1);
        parity += s.edges[i].orient;
        f >>= 1;
    }
    // Edge 11's orientation: make sum even
    s.edges[NUM_EDGES - 1].orient = static_cast<uint8_t>(parity & 1);

    return s;
}

/**
 * Build a CubeState whose getUDSlice() == udSlice.
 * All other fields: identity.
 *
 * Inverse of the combinatorial number system encoding:
 *   coord = 494 - C(p3,4) - C(p2,3) - C(p1,2) - C(p0,1)
 *
 * We need to find p0 < p1 < p2 < p3 such that the formula gives udSlice.
 * Equivalently, find the 4 positions whose combination rank equals (494 - udSlice).
 *
 * Standard combinatorial number system decoding:
 *   rank = 494 - udSlice
 *   Find largest p3 s.t. C(p3,4) ≤ rank; subtract; repeat for p2,p1,p0.
 *
 * Then place slice cubies (perm 8,9,10,11) at those 4 positions,
 * and non-slice cubies (perm 0..7) at the remaining 8 positions in order.
 */
CubeState MoveTables::stateFromUDSlice(int udSlice) {
    CubeState s;

    // We need positions p0<p1<p2<p3 such that
    //   494 - C(p3,4) - C(p2,3) - C(p1,2) - C(p0,1) == udSlice
    // i.e. C(p3,4)+C(p2,3)+C(p1,2)+C(p0,1) == 494 - udSlice

    int target = 494 - udSlice;

    // Decode combinatorial number system to get p3,p2,p1,p0
    int pos[4];
    int rem = target;

    // p3: largest value such that C(p3,4) <= rem
    pos[3] = 0;
    for (int v = 11; v >= 3; --v) {
        if (CNK[v][4] <= rem) { pos[3] = v; break; }
    }
    rem -= CNK[pos[3]][4];

    // p2: largest value < p3 such that C(p2,3) <= rem
    pos[2] = 0;
    for (int v = pos[3]-1; v >= 2; --v) {
        if (CNK[v][3] <= rem) { pos[2] = v; break; }
    }
    rem -= CNK[pos[2]][3];

    // p1: largest value < p2 such that C(p1,2) <= rem
    pos[1] = 0;
    for (int v = pos[2]-1; v >= 1; --v) {
        if (CNK[v][2] <= rem) { pos[1] = v; break; }
    }
    rem -= CNK[pos[1]][2];

    // p0: largest value < p1 such that C(p0,1) <= rem
    pos[0] = 0;
    for (int v = pos[1]-1; v >= 0; --v) {
        if (CNK[v][1] <= rem) { pos[0] = v; break; }
    }

    // Build a boolean mask of which slots hold slice edges
    bool isSlice[12] = {};
    for (int k = 0; k < 4; ++k) isSlice[pos[k]] = true;

    // Fill the edge array:
    //   slice positions get cubies 8,9,10,11 (in order of position)
    //   non-slice positions get cubies 0,1,2,...,7 (in order)
    int sliceCubie    = 8;
    int nonSliceCubie = 0;
    for (int i = 0; i < NUM_EDGES; ++i) {
        if (isSlice[i]) {
            s.edges[i].perm   = static_cast<uint8_t>(sliceCubie++);
            s.edges[i].orient = 0;
        } else {
            s.edges[i].perm   = static_cast<uint8_t>(nonSliceCubie++);
            s.edges[i].orient = 0;
        }
    }

    return s;
}

/**
 * Build a CubeState whose getCornerPerm() == cp.
 * Decodes Lehmer rank cp into the corner permutation.
 * Edge array stays at identity. All orientations = 0.
 */
CubeState MoveTables::stateFromCornerPerm(int cp) {
    CubeState s;

    uint8_t perm[NUM_CORNERS];
    lehmerDecode(cp, NUM_CORNERS, perm);

    for (int i = 0; i < NUM_CORNERS; ++i) {
        s.corners[i].perm   = perm[i];
        s.corners[i].orient = 0;
    }
    return s;
}

/**
 * Build a CubeState whose getEdgePerm8() == ep.
 * Decodes Lehmer rank ep into the permutation of edge slots 0-7.
 * Slots 8-11 hold slice cubies 8-11 in order (identity slice perm).
 * All orientations = 0.
 */
CubeState MoveTables::stateFromEdgePerm8(int ep) {
    CubeState s;

    uint8_t perm[8];
    lehmerDecode(ep, 8, perm);

    for (int i = 0; i < 8; ++i) {
        s.edges[i].perm   = perm[i];
        s.edges[i].orient = 0;
    }
    // Slots 8-11: identity slice permutation
    for (int i = 8; i < 12; ++i) {
        s.edges[i].perm   = static_cast<uint8_t>(i);
        s.edges[i].orient = 0;
    }
    return s;
}

/**
 * Build a CubeState whose getUDSlicePerm() == sp.
 * Decodes Lehmer rank sp into the permutation of edge slots 8-11.
 * Slots 0-7 hold non-slice cubies 0-7 in order (identity).
 * All orientations = 0.
 */
CubeState MoveTables::stateFromUDSlicePerm(int sp) {
    CubeState s;

    // Slice cubies are 8,9,10,11. Decode sp as a perm of {0,1,2,3} then add 8.
    uint8_t perm[4];
    lehmerDecode(sp, 4, perm);

    for (int i = 0; i < 4; ++i) {
        s.edges[8 + i].perm   = static_cast<uint8_t>(8 + perm[i]);
        s.edges[8 + i].orient = 0;
    }
    // Slots 0-7: identity
    for (int i = 0; i < 8; ++i) {
        s.edges[i].perm   = static_cast<uint8_t>(i);
        s.edges[i].orient = 0;
    }
    return s;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 2 — Phase 1 table builders
// ─────────────────────────────────────────────────────────────────────────────

void MoveTables::buildTwistMove() {
    for (int t = 0; t < N_TWIST; ++t) {
        CubeState base = stateFromTwist(t);
        for (int m = 0; m < NUM_MOVES; ++m) {
            CubeState next = base;
            next.applyMove(m);
            twistMove[t][m] = static_cast<int16_t>(next.getTwist());
        }
    }
}

void MoveTables::buildFlipMove() {
    for (int f = 0; f < N_FLIP; ++f) {
        CubeState base = stateFromFlip(f);
        for (int m = 0; m < NUM_MOVES; ++m) {
            CubeState next = base;
            next.applyMove(m);
            flipMove[f][m] = static_cast<int16_t>(next.getFlip());
        }
    }
}

void MoveTables::buildUDSliceMove() {
    for (int s = 0; s < N_UDSLICE; ++s) {
        CubeState base = stateFromUDSlice(s);
        for (int m = 0; m < NUM_MOVES; ++m) {
            CubeState next = base;
            next.applyMove(m);
            udSliceMove[s][m] = static_cast<int16_t>(next.getUDSlice());
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 3 — Phase 2 table builders
// ─────────────────────────────────────────────────────────────────────────────

void MoveTables::buildCornerPermMove() {
    for (int cp = 0; cp < N_CORNER_PERM; ++cp) {
        CubeState base = stateFromCornerPerm(cp);
        for (int i = 0; i < NUM_MOVES_PHASE2; ++i) {
            int m = PHASE2_MOVES[i];
            CubeState next = base;
            next.applyMove(m);
            cornerPermMove[cp][i] = static_cast<int32_t>(next.getCornerPerm());
        }
    }
}

void MoveTables::buildEdgePermMove() {
    for (int ep = 0; ep < N_EDGE_PERM; ++ep) {
        CubeState base = stateFromEdgePerm8(ep);
        for (int i = 0; i < NUM_MOVES_PHASE2; ++i) {
            int m = PHASE2_MOVES[i];
            CubeState next = base;
            next.applyMove(m);
            edgePermMove[ep][i] = static_cast<int32_t>(next.getEdgePerm8());
        }
    }
}

void MoveTables::buildUDSlicePermMove() {
    for (int sp = 0; sp < N_UDSLICE_PERM; ++sp) {
        CubeState base = stateFromUDSlicePerm(sp);
        for (int i = 0; i < NUM_MOVES_PHASE2; ++i) {
            int m = PHASE2_MOVES[i];
            CubeState next = base;
            next.applyMove(m);
            udSlicePermMove[sp][i] = static_cast<int16_t>(next.getUDSlicePerm());
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 4 — Main build entry point
// ─────────────────────────────────────────────────────────────────────────────

void MoveTables::build() {
    if (built_) return;

    buildTwistMove();
    buildFlipMove();
    buildUDSliceMove();

    buildCornerPermMove();
    buildEdgePermMove();
    buildUDSlicePermMove();

    built_ = true;
}

} // namespace qbik
