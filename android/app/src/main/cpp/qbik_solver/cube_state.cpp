/**
 * cube_state.cpp
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Implementation of CubeState.
 *
 * Key sections:
 *   1. Move data tables  — the 18 HTM moves as cubie cycles
 *   2. fromString        — parse 54-char string → cubie model
 *   3. toString          — cubie model → 54-char string
 *   4. applyMove         — hot-path move application
 *   5. Coordinate getters — twist, flip, udSlice, cornerPerm, etc.
 * ─────────────────────────────────────────────────────────────────────────────
 */

#include "cube_state.h"
#include <algorithm>
#include <stdexcept>
#include <cstring>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 1 — MOVE DATA TABLES
//
// Each move is expressed as two 4-cycles:
//   one for the 4 affected corner slots
//   one for the 4 affected edge slots
//
// Cycle semantics: {a, b, c, d} means  a←d, b←a, c←b, d←c
// (the cubie that was in slot d moves to slot a, etc.)
//
// Corner orientation deltas:
//   When a corner moves INTO a slot, its orientation changes by delta[new_slot].
//   Convention follows Kociemba: U/D moves never change orientation (all 0).
//   F/B moves use delta pattern {2,1,2,1}; R/L use {1,2,1,2}.
//   For double moves (e.g. U2): apply U twice → deltas cancel out → all 0.
//   For inverse moves (e.g. U'): same cycle reversed, deltas same magnitude.
//
// Edge flip:
//   Only F, F', B, B' flip edge orientations.
//   All other moves (U,D,R,L and their variants) leave edge orientation intact.
// ─────────────────────────────────────────────────────────────────────────────

// Corner slot indices (= Corner enum values)
//  URF=0, UFL=1, ULB=2, UBR=3, DFR=4, DLF=5, DBL=6, DRB=7

// Edge slot indices (= Edge enum values)
//  UR=0, UF=1, UL=2, UB=3, DR=4, DF=5, DL=6, DB=7, FR=8, FL=9, BL=10, BR=11

const std::array<MoveCornerData, NUM_MOVES> MOVE_CORNER_DATA = {{
    // U1, U2, U3
    { {0,1,2,3}, {0,0,0,0} },
    { {0,1,2,3}, {0,0,0,0} },
    { {0,3,2,1}, {0,0,0,0} },

    // R1, R2, R3 (Corregido: Ciclo y paridad {1,2,1,2} exactos)
    { {0,3,7,4}, {1,2,1,2} },
    { {0,3,7,4}, {0,0,0,0} },
    { {0,4,7,3}, {1,2,1,2} },

    // F1, F2, F3 (Corregido: Ciclo y paridad {2,1,2,1} exactos)
    { {0,4,5,1}, {2,1,2,1} },
    { {0,4,5,1}, {0,0,0,0} },
    { {0,1,5,4}, {2,1,2,1} },

    // D1, D2, D3 (Corregido: Ciclo CW real)
    { {4,7,6,5}, {0,0,0,0} },
    { {4,7,6,5}, {0,0,0,0} },
    { {4,5,6,7}, {0,0,0,0} },

    // L1, L2, L3 (Corregido: Ciclo y paridad {2,1,2,1} exactos)
    { {1,5,6,2}, {2,1,2,1} },
    { {1,5,6,2}, {0,0,0,0} },
    { {1,2,6,5}, {2,1,2,1} },

    // B1, B2, B3 (Corregido: Ciclo y paridad {1,2,1,2} exactos)
    { {3,2,6,7}, {1,2,1,2} },
    { {3,2,6,7}, {0,0,0,0} },
    { {3,7,6,2}, {1,2,1,2} },
}};

const std::array<MoveEdgeData, NUM_MOVES> MOVE_EDGE_DATA = {{
    // U1, U2, U3
    { {0,1,2,3}, 0 },
    { {0,1,2,3}, 0 },
    { {0,3,2,1}, 0 },

    // R1, R2, R3 (Corregido: Aristas girando CW como deben)
    { {0,11,4,8}, 0 },
    { {0,11,4,8}, 0 },
    { {0,8,4,11}, 0 },

    // F1, F2, F3
    { {1,8,5,9}, 1 },
    { {1,8,5,9}, 0 },
    { {1,9,5,8}, 1 },

    // D1, D2, D3 (Corregido: Aristas girando CW como deben)
    { {4,7,6,5}, 0 },
    { {4,7,6,5}, 0 },
    { {4,5,6,7}, 0 },

    // L1, L2, L3
    { {2,9,6,10}, 0 },
    { {2,9,6,10}, 0 },
    { {2,10,6,9}, 0 },

    // B1, B2, B3
    { {3,10,7,11}, 1 },
    { {3,10,7,11}, 0 },
    { {3,11,7,10}, 1 },
}};

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 2 — CONSTRUCTION
// ─────────────────────────────────────────────────────────────────────────────

CubeState::CubeState() {
    for (int i = 0; i < NUM_CORNERS; ++i) {
        corners[i] = { static_cast<uint8_t>(i), 0 };
    }
    for (int i = 0; i < NUM_EDGES; ++i) {
        edges[i] = { static_cast<uint8_t>(i), 0 };
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 3 — PARSING: fromString
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Helper: map a character in "URFDLB" to Color enum (0-5).
 * Returns Color::INVALID for unknown characters.
 */
static Color charToColor(char c) {
    switch (c) {
        case 'U': return Color::U;
        case 'R': return Color::R;
        case 'F': return Color::F;
        case 'D': return Color::D;
        case 'L': return Color::L;
        case 'B': return Color::B;
        default:  return Color::INVALID;
    }
}

CubeState CubeState::fromString(const std::string& s, bool& ok) {
    ok = false;
    CubeState state;

    if (s.size() != 54) {
        return state;
    }

    // ── Step 1: parse sticker string into Color array ─────────────────────────
    std::array<Color, 54> stickers;
    for (int i = 0; i < 54; ++i) {
        stickers[i] = charToColor(s[i]);
        if (stickers[i] == Color::INVALID) {
            return state;
        }
    }

    // ── Step 2: identify corners ──────────────────────────────────────────────
    //
    // For each corner slot c (0-7):
    //   Read the 3 sticker colors at CORNER_FACELET[c][0,1,2].
    //   Find which corner cubie has these 3 colors (in any rotation).
    //   The rotation of the match gives the orientation.
    //
    for (int slot = 0; slot < NUM_CORNERS; ++slot) {
        // The 3 colors at this corner slot's sticker positions
        Color col0 = stickers[CORNER_FACELET[slot][0]];
        Color col1 = stickers[CORNER_FACELET[slot][1]];
        Color col2 = stickers[CORNER_FACELET[slot][2]];

        bool found = false;
        for (int cubie = 0; cubie < NUM_CORNERS; ++cubie) {
            // Try all 3 orientations
            for (int ori = 0; ori < 3; ++ori) {
                // CORNER_COLOR[cubie][(ori+0)%3] is the color at CORNER_FACELET[slot][0]
                // when the cubie has this orientation
                Color c0 = CORNER_COLOR[cubie][ ori        % 3];
                Color c1 = CORNER_COLOR[cubie][(ori + 1) % 3];
                Color c2 = CORNER_COLOR[cubie][(ori + 2) % 3];

                if (col0 == c0 && col1 == c1 && col2 == c2) {
                    state.corners[slot] = {
                        static_cast<uint8_t>(cubie),
                        static_cast<uint8_t>(ori)
                    };
                    found = true;
                    break;
                }
            }
            if (found) break;
        }

        if (!found) {
            // Sticker combination doesn't match any valid corner
            return state;
        }
    }

    // ── Step 3: identify edges ─────────────────────────────────────────────────
    //
    // Same logic for edges but only 2 stickers and 2 orientations.
    //
    for (int slot = 0; slot < NUM_EDGES; ++slot) {
        Color col0 = stickers[EDGE_FACELET[slot][0]];
        Color col1 = stickers[EDGE_FACELET[slot][1]];

        bool found = false;
        for (int cubie = 0; cubie < NUM_EDGES; ++cubie) {
            // Orientation 0: col0 matches cubie's primary color
            if (col0 == EDGE_COLOR[cubie][0] && col1 == EDGE_COLOR[cubie][1]) {
                state.edges[slot] = {
                    static_cast<uint8_t>(cubie),
                    0  // orientation 0
                };
                found = true;
                break;
            }
            // Orientation 1: flipped
            if (col0 == EDGE_COLOR[cubie][1] && col1 == EDGE_COLOR[cubie][0]) {
                state.edges[slot] = {
                    static_cast<uint8_t>(cubie),
                    1  // orientation 1 (flipped)
                };
                found = true;
                break;
            }
        }

        if (!found) {
            return state;
        }
    }

    ok = true;
    return state;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 4 — SERIALIZATION: toString
// ─────────────────────────────────────────────────────────────────────────────

static char colorToChar(Color c) {
    switch (c) {
        case Color::U: return 'U';
        case Color::R: return 'R';
        case Color::F: return 'F';
        case Color::D: return 'D';
        case Color::L: return 'L';
        case Color::B: return 'B';
        default:       return '?';
    }
}

std::string CubeState::toString() const {
    std::array<char, 54> result;
    result.fill('?');

    // Place center stickers (fixed by convention)
    result[ 4] = 'U';
    result[13] = 'R';
    result[22] = 'F';
    result[31] = 'D';
    result[40] = 'L';
    result[49] = 'B';

    // Place corner stickers
    // Formula: color at facelet s = CORNER_COLOR[cubie][(s + ori) % 3]
    // Derivation: fromString matches color at s against CORNER_COLOR[c][(s+ori)%3],
    // so toString must place exactly that color at position s.
    for (int slot = 0; slot < NUM_CORNERS; ++slot) {
        int cubie = corners[slot].perm;
        int ori   = corners[slot].orient;
        for (int s = 0; s < 3; ++s) {
            int faceletPos = CORNER_FACELET[slot][s];
            Color color    = CORNER_COLOR[cubie][(s + ori) % 3];
            result[faceletPos] = colorToChar(color);
        }
    }

    // Place edge stickers
    // Formula: color at facelet s = EDGE_COLOR[cubie][(s + ori) % 2]
    for (int slot = 0; slot < NUM_EDGES; ++slot) {
        int cubie = edges[slot].perm;
        int ori   = edges[slot].orient;
        for (int s = 0; s < 2; ++s) {
            int faceletPos = EDGE_FACELET[slot][s];
            Color color    = EDGE_COLOR[cubie][(s + ori) % 2];
            result[faceletPos] = colorToChar(color);
        }
    }

    return std::string(result.begin(), result.end());
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 5 — SOLVED CHECK
// ─────────────────────────────────────────────────────────────────────────────

bool CubeState::isSolved() const {
    for (int i = 0; i < NUM_CORNERS; ++i) {
        if (corners[i].perm != i || corners[i].orient != 0) return false;
    }
    for (int i = 0; i < NUM_EDGES; ++i) {
        if (edges[i].perm != i || edges[i].orient != 0) return false;
    }
    return true;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 6 — MOVE APPLICATION
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Apply the 4-corner cycle for a move.
 *
 * Cycle: {a, b, c, d} with a←d, b←a, c←b, d←c
 * (the cubie in slot d moves to slot a, keeping cubie identity but
 *  changing orientation by delta[a]. Then a→b, etc.)
 */
void CubeState::applyCornersMove(const std::array<int,4>& cycle,
                                  const std::array<int,4>& delta)
{
    // Save the cubie that will be overwritten first
    CornerCubie tmp = corners[cycle[3]];

    // Shift: d←c, c←b, b←a
    corners[cycle[3]].perm   = corners[cycle[2]].perm;
    corners[cycle[3]].orient = (corners[cycle[2]].orient + delta[3]) % 3;

    corners[cycle[2]].perm   = corners[cycle[1]].perm;
    corners[cycle[2]].orient = (corners[cycle[1]].orient + delta[2]) % 3;

    corners[cycle[1]].perm   = corners[cycle[0]].perm;
    corners[cycle[1]].orient = (corners[cycle[0]].orient + delta[1]) % 3;

    // a ← (saved d)
    corners[cycle[0]].perm   = tmp.perm;
    corners[cycle[0]].orient = (tmp.orient + delta[0]) % 3;
}

/**
 * Apply the 4-edge cycle for a move.
 * Same cycle semantics: a←d, b←a, c←b, d←c.
 * If flip==1, each edge's orientation is toggled.
 */
void CubeState::applyEdgesMove(const std::array<int,4>& cycle, int flip) {
    EdgeCubie tmp = edges[cycle[3]];

    edges[cycle[3]].perm   = edges[cycle[2]].perm;
    edges[cycle[3]].orient = (edges[cycle[2]].orient + flip) & 1;

    edges[cycle[2]].perm   = edges[cycle[1]].perm;
    edges[cycle[2]].orient = (edges[cycle[1]].orient + flip) & 1;

    edges[cycle[1]].perm   = edges[cycle[0]].perm;
    edges[cycle[1]].orient = (edges[cycle[0]].orient + flip) & 1;

    edges[cycle[0]].perm   = tmp.perm;
    edges[cycle[0]].orient = (tmp.orient + flip) & 1;
}

void CubeState::applyMove(int move) {
    // move is in [0, 17].
    //
    // X2 moves (indices 1, 4, 7, 10, 13, 16) are implemented by applying
    // the base quarter-turn (index-1) twice. This is mathematically exact:
    //   X2 = X ∘ X  (two applications of the same 4-cycle = two 2-swaps)
    //
    // This avoids encoding X2 cycles separately (which would require a
    // different cycle structure — two independent 2-swaps — that doesn't
    // fit a single 4-cycle function).
    //
    // For X1 and X' moves, apply the table directly.
    //
    static constexpr bool IS_DOUBLE[18] = {
        false, true,  false,  // U, U2, U'
        false, true,  false,  // R, R2, R'
        false, true,  false,  // F, F2, F'
        false, true,  false,  // D, D2, D'
        false, true,  false,  // L, L2, L'
        false, true,  false,  // B, B2, B'
    };

    if (IS_DOUBLE[move]) {
        // Apply the quarter-turn (move-1) twice
        int base = move - 1;
        const MoveCornerData& cd = MOVE_CORNER_DATA[base];
        const MoveEdgeData&   ed = MOVE_EDGE_DATA[base];
        applyCornersMove(cd.cycle, cd.delta);
        applyEdgesMove(ed.cycle, ed.flip);
        applyCornersMove(cd.cycle, cd.delta);
        applyEdgesMove(ed.cycle, ed.flip);
    } else {
        const MoveCornerData& cd = MOVE_CORNER_DATA[move];
        const MoveEdgeData&   ed = MOVE_EDGE_DATA[move];
        applyCornersMove(cd.cycle, cd.delta);
        applyEdgesMove(ed.cycle, ed.flip);
    }
}

void CubeState::applyMoves(const std::vector<int>& moves) {
    for (int m : moves) applyMove(m);
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 7 — PHASE 1 COORDINATES
// ─────────────────────────────────────────────────────────────────────────────

int CubeState::getTwist() const {
    // Encode orientations of corners 0-6 in base 3.
    // Corner 7's orientation is implicit (sum mod 3 == 0).
    int twist = 0;
    for (int i = 0; i < NUM_CORNERS - 1; ++i) {
        twist = twist * 3 + corners[i].orient;
    }
    return twist;
}

int CubeState::getFlip() const {
    // Encode orientations of edges 0-10 in base 2.
    // Edge 11's orientation is implicit (sum mod 2 == 0).
    int flip = 0;
    for (int i = 0; i < NUM_EDGES - 1; ++i) {
        flip = flip * 2 + edges[i].orient;
    }
    return flip;
}

int CubeState::getUDSlice() const {
    //
    // The UDSlice coordinate encodes WHICH 4 of the 12 edge slots
    // hold the UD-slice edges (FR=8, FL=9, BL=10, BR=11).
    //
    // Bijection: [0, 494]  where 0 = solved (slice edges at slots 8,9,10,11).
    //
    // Method — combinatorial number system (reverse rank):
    //   Find the 4 positions p0 < p1 < p2 < p3 holding slice edges.
    //   coord = 494 - C(p3,4) - C(p2,3) - C(p1,2) - C(p0,1)
    //
    // The "494 - rank" reversal ensures the target state {8,9,10,11} = 0.
    // Proof: rank({8,9,10,11}) = C(11,4)+C(10,3)+C(9,2)+C(8,1) = 494.
    //   coord = 494 - 494 = 0  ✓
    //
    int pos[4];
    int cnt = 0;
    for (int i = 0; i < NUM_EDGES; ++i) {
        if (edges[i].perm >= 8) {
            pos[cnt++] = i;
        }
    }

    return 494
        - CNK[pos[3]][4]
        - CNK[pos[2]][3]
        - CNK[pos[1]][2]
        - CNK[pos[0]][1];
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 8 — PHASE 2 COORDINATES
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Lehmer code (factoriadic rank) of a permutation.
 *
 * For a permutation perm[0..n-1] of values in [0,n):
 *   rank = sum over i of (number of perm[j] < perm[i] for j > i) * (n-1-i)!
 *
 * This is the standard "position in sorted order" encoding.
 * Result is in [0, n!).
 */
int CubeState::lehmerRank(const uint8_t* perm, int n) {
    int rank = 0;
    // For each position i, count how many values to its right are smaller.
    for (int i = 0; i < n - 1; ++i) {
        int count = 0;
        for (int j = i + 1; j < n; ++j) {
            if (perm[j] < perm[i]) ++count;
        }
        rank += count * FACTORIAL[n - 1 - i];
    }
    return rank;
}

int CubeState::getCornerPerm() const {
    uint8_t perm[NUM_CORNERS];
    for (int i = 0; i < NUM_CORNERS; ++i) {
        perm[i] = corners[i].perm;
    }
    return lehmerRank(perm, NUM_CORNERS);
}

int CubeState::getEdgePerm8() const {
    // Only considers the 8 UD-layer edges (slots 0-7).
    // Only valid when in G1 (all 4 slice edges are in slots 8-11).
    uint8_t perm[8];
    for (int i = 0; i < 8; ++i) {
        perm[i] = edges[i].perm;
    }
    return lehmerRank(perm, 8);
}

int CubeState::getUDSlicePerm() const {
    //
    // Encode the ordering of the 4 UD-slice edges within slots 8-11.
    // The values in those slots are perm values 8,9,10,11.
    // Normalize to 0-3 by subtracting 8, then Lehmer-rank them.
    //
    // Only valid when in G1 (udSlice == 0, meaning slice edges
    // are already in slots 8-11).
    //
    uint8_t perm[4];
    for (int i = 0; i < 4; ++i) {
        perm[i] = edges[8 + i].perm - 8;  // normalize to [0,3]
    }
    return lehmerRank(perm, 4);
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 9 — EQUALITY
// ─────────────────────────────────────────────────────────────────────────────

bool CubeState::operator==(const CubeState& other) const {
    return corners == other.corners && edges == other.edges;
}

bool CubeState::operator!=(const CubeState& other) const {
    return !(*this == other);
}

} // namespace qbik
