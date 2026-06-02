/**
 * cube_defs.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Base definitions for the Kociemba Two-Phase Algorithm implementation.
 *
 * Mathematical foundation:
 *   The Rubik's cube group G has order 43,252,003,274,489,856,000.
 *   Kociemba reduces solving to two phases:
 *     Phase 1: G → G1  where G1 = <U,D,L²,R²,F²,B²>
 *     Phase 2: G1 → {I} (identity / solved state)
 *
 * Sticker layout (54 stickers, 0-indexed):
 *
 *              ┌──────────┐
 *              │  0  1  2 │
 *              │  3  4  5 │  ← U face (top)
 *              │  6  7  8 │
 *   ┌──────────┼──────────┼──────────┬──────────┐
 *   │ 36 37 38 │ 18 19 20 │  9 10 11 │ 45 46 47 │
 *   │ 39 40 41 │ 21 22 23 │ 12 13 14 │ 48 49 50 │  ← L F R B (middle band)
 *   │ 42 43 44 │ 24 25 26 │ 15 16 17 │ 51 52 53 │
 *   └──────────┼──────────┼──────────┴──────────┘
 *              │ 27 28 29 │
 *              │ 30 31 32 │  ← D face (bottom)
 *              │ 33 34 35 │
 *              └──────────┘
 *
 * Face order in input string: U(0-8) R(9-17) F(18-26) D(27-35) L(36-44) B(45-53)
 *
 * Author: QBIK IA Engine
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include <cstdint>
#include <array>
#include <string>
#include <vector>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// FACE INDICES
// ─────────────────────────────────────────────────────────────────────────────

/**
 * The 6 faces of the cube.
 * Order matches the input string format: U R F D L B
 */
enum class Face : uint8_t {
    U = 0,  ///< Up
    R = 1,  ///< Right
    F = 2,  ///< Front
    D = 3,  ///< Down
    L = 4,  ///< Left
    B = 5   ///< Back
};

constexpr int NUM_FACES    = 6;
constexpr int STICKERS_PER_FACE = 9;
constexpr int TOTAL_STICKERS    = 54;

// ─────────────────────────────────────────────────────────────────────────────
// COLOR ENCODING
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Color encoding — maps to face index for validation.
 * In the input string, each character represents a color/face.
 * U=0, R=1, F=2, D=3, L=4, B=5 for internal processing.
 */
enum class Color : uint8_t {
    U = 0,
    R = 1,
    F = 2,
    D = 3,
    L = 4,
    B = 5,
    INVALID = 255
};

// ─────────────────────────────────────────────────────────────────────────────
// CUBIE INDICES
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Corner cubie identifiers.
 * Named by the two or three faces they touch.
 * Order follows Kociemba's standard orientation.
 *
 * Corners (8 total), ordered URF→ULB:
 *   URF=0, UFL=1, ULB=2, UBR=3
 *   DFR=4, DLF=5, DBL=6, DRB=7
 */
enum class Corner : uint8_t {
    URF = 0,
    UFL = 1,
    ULB = 2,
    UBR = 3,
    DFR = 4,
    DLF = 5,
    DBL = 6,
    DRB = 7
};
constexpr int NUM_CORNERS = 8;

/**
 * Edge cubie identifiers.
 * Edges (12 total), ordered UR→DB:
 *   UR=0, UF=1, UL=2, UB=3
 *   DR=4, DF=5, DL=6, DB=7
 *   FR=8, FL=9, BL=10, BR=11
 *
 * The 4 "UD-slice" edges (middle layer): FR=8, FL=9, BL=10, BR=11
 */
enum class Edge : uint8_t {
    UR = 0,
    UF = 1,
    UL = 2,
    UB = 3,
    DR = 4,
    DF = 5,
    DL = 6,
    DB = 7,
    FR = 8,
    FL = 9,
    BL = 10,
    BR = 11
};
constexpr int NUM_EDGES       = 12;
constexpr int NUM_UDSLICE_EDGES = 4;  ///< FR, FL, BL, BR

// ─────────────────────────────────────────────────────────────────────────────
// MOVE DEFINITIONS
// ─────────────────────────────────────────────────────────────────────────────

/**
 * The 18 basic HTM (Half-Turn Metric) moves.
 * These are the atomic moves used internally by the solver.
 *
 * Phase 1 uses all 18 moves.
 * Phase 2 restricts to: U, U2, U', D, D2, D', L2, R2, F2, B2 (10 moves)
 */
enum class Move : uint8_t {
    U1 = 0,  U2 = 1,  U3 = 2,   ///< U, U2, U'
    R1 = 3,  R2 = 4,  R3 = 5,   ///< R, R2, R'
    F1 = 6,  F2 = 7,  F3 = 8,   ///< F, F2, F'
    D1 = 9,  D2 = 10, D3 = 11,  ///< D, D2, D'
    L1 = 12, L2 = 13, L3 = 14,  ///< L, L2, L'
    B1 = 15, B2 = 16, B3 = 17,  ///< B, B2, B'
    NONE = 255
};
constexpr int NUM_MOVES        = 18;
constexpr int NUM_MOVES_PHASE2 = 10; ///< Moves allowed in Phase 2

/**
 * Human-readable move names (matches standard Rubik's notation).
 * Index corresponds to Move enum value.
 */
constexpr std::array<const char*, 18> MOVE_NAMES = {
    "U",  "U2", "U'",
    "R",  "R2", "R'",
    "F",  "F2", "F'",
    "D",  "D2", "D'",
    "L",  "L2", "L'",
    "B",  "B2", "B'"
};

/**
 * Phase 2 allowed move indices (into the Move enum).
 * G1 = <U,D,L²,R²,F²,B²> — only these preserve Phase 1 coordinates.
 */
constexpr std::array<int, 10> PHASE2_MOVES = {
    0,  1,  2,   ///< U, U2, U'
    4,           ///< R2
    7,           ///< F2
    9,  10, 11,  ///< D, D2, D'
    13,          ///< L2
    16           ///< B2
};

// ─────────────────────────────────────────────────────────────────────────────
// PHASE 1 COORDINATE BOUNDS
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Twist: orientation of the 8 corners.
 * Each corner has 3 possible orientations (0, 1, 2).
 * The 8th corner orientation is determined by the other 7 (sum ≡ 0 mod 3).
 * Total states: 3^7 = 2187
 */
constexpr int N_TWIST    = 2187;

/**
 * Flip: orientation of the 12 edges.
 * Each edge has 2 possible orientations (0, 1).
 * The 12th edge orientation is determined by the other 11 (sum ≡ 0 mod 2).
 * Total states: 2^11 = 2048
 */
constexpr int N_FLIP     = 2048;

/**
 * UDSlice: which 4 of the 12 edge positions contain the UD-slice edges.
 * Combination C(12,4) = 495 states.
 * Does NOT encode the permutation within those 4 positions.
 */
constexpr int N_UDSLICE  = 495;

// ─────────────────────────────────────────────────────────────────────────────
// PHASE 2 COORDINATE BOUNDS
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Corner permutation: ordering of the 8 corners.
 * Total states: 8! = 40320
 */
constexpr int N_CORNER_PERM = 40320;

/**
 * Edge permutation (Phase 2): ordering of the 8 U/D-layer edges.
 * These are edges: UR, UF, UL, UB, DR, DF, DL, DB (indices 0-7).
 * Total states: 8! = 40320
 */
constexpr int N_EDGE_PERM = 40320;

/**
 * UDSlice permutation (Phase 2): ordering of the 4 UD-slice edges.
 * Total states: 4! = 24
 */
constexpr int N_UDSLICE_PERM = 24;

// ─────────────────────────────────────────────────────────────────────────────
// SEARCH LIMITS
// ─────────────────────────────────────────────────────────────────────────────

constexpr int MAX_PHASE1_DEPTH  = 12; ///< Max IDA* depth for Phase 1
constexpr int MAX_PHASE2_DEPTH  = 18; ///< Max IDA* depth for Phase 2
constexpr int MAX_SOLUTION_LEN  = 25; ///< Reject solutions longer than this
constexpr int TIMEOUT_MS        = 5000; ///< Solver timeout in milliseconds

// ─────────────────────────────────────────────────────────────────────────────
// CORNER ORIENTATION REFERENCE
// ─────────────────────────────────────────────────────────────────────────────

/**
 * For each corner cubie, the 3 sticker positions in face-sticker space.
 * cornerFacelet[c][o] = sticker index when corner c has orientation 0,1,2.
 *
 * Orientation 0 = U or D sticker is on U or D face (canonical).
 * This table maps directly to the 54-sticker input string.
 *
 * Layout reference:
 *   Corner URF (0): stickers at U[8], R[0], F[2]
 *   Corner UFL (1): stickers at U[6], F[0], L[2]
 *   Corner ULB (2): stickers at U[0], L[0], B[2]
 *   Corner UBR (3): stickers at U[2], B[0], R[2]
 *   Corner DFR (4): stickers at D[2], F[8], R[6]
 *   Corner DLF (5): stickers at D[0], L[8], F[6]
 *   Corner DBL (6): stickers at D[6], B[8], L[6]
 *   Corner DRB (7): stickers at D[8], R[8], B[6]
 */
constexpr std::array<std::array<int, 3>, 8> CORNER_FACELET = {{
    {8,  9,  20}, // URF: U8,  R0,  F2
    {6,  18, 38}, // UFL: U6,  F0,  L2
    {0,  36, 47}, // ULB: U0,  L0,  B2
    {2,  45, 11}, // UBR: U2,  B0,  R2
    {29, 26, 15}, // DFR: D2,  F8,  R6
    {27, 44, 24}, // DLF: D0,  L8,  F6
    {33, 53, 42}, // DBL: D6,  B8,  L6
    {35, 17, 51}  // DRB: D8,  R8,  B6
}};

/**
 * Face color at each corner facelet position for orientation 0.
 * cornerColor[c][o] = expected Color when corner c has orientation 0.
 */
constexpr std::array<std::array<Color, 3>, 8> CORNER_COLOR = {{
    {Color::U, Color::R, Color::F}, // URF
    {Color::U, Color::F, Color::L}, // UFL
    {Color::U, Color::L, Color::B}, // ULB
    {Color::U, Color::B, Color::R}, // UBR
    {Color::D, Color::F, Color::R}, // DFR
    {Color::D, Color::L, Color::F}, // DLF
    {Color::D, Color::B, Color::L}, // DBL
    {Color::D, Color::R, Color::B}  // DRB
}};

// ─────────────────────────────────────────────────────────────────────────────
// EDGE ORIENTATION REFERENCE
// ─────────────────────────────────────────────────────────────────────────────

/**
 * For each edge cubie, the 2 sticker positions in face-sticker space.
 * edgeFacelet[e][o] = sticker index for edge e, orientation 0 or 1.
 *
 * Orientation 0 = canonical (U/D or F/B sticker on U/D or F/B face).
 *
 *   UR  (0):  U[5], R[1]
 *   UF  (1):  U[7], F[1]
 *   UL  (2):  U[3], L[1]
 *   UB  (3):  U[1], B[1]
 *   DR  (4):  D[5], R[7]
 *   DF  (5):  D[1], F[7]
 *   DL  (6):  D[3], L[7]
 *   DB  (7):  D[7], B[7]
 *   FR  (8):  F[5], R[3]
 *   FL  (9):  F[3], L[5]
 *   BL  (10): B[5], L[3]
 *   BR  (11): B[3], R[5]
 */
constexpr std::array<std::array<int, 2>, 12> EDGE_FACELET = {{
    {5,  10}, // UR:  U5, R1
    {7,  19}, // UF:  U7, F1
    {3,  37}, // UL:  U3, L1
    {1,  46}, // UB:  U1, B1
    {32, 16}, // DR:  D5, R7
    {28, 25}, // DF:  D1, F7
    {30, 43}, // DL:  D3, L7
    {34, 52}, // DB:  D7, B7
    {23, 12}, // FR:  F5, R3
    {21, 41}, // FL:  F3, L5
    {50, 39}, // BL:  B5, L3
    {48, 14}  // BR:  B3, R5
}};

/**
 * Face color at each edge facelet for orientation 0.
 */
constexpr std::array<std::array<Color, 2>, 12> EDGE_COLOR = {{
    {Color::U, Color::R}, // UR
    {Color::U, Color::F}, // UF
    {Color::U, Color::L}, // UL
    {Color::U, Color::B}, // UB
    {Color::D, Color::R}, // DR
    {Color::D, Color::F}, // DF
    {Color::D, Color::L}, // DL
    {Color::D, Color::B}, // DB
    {Color::F, Color::R}, // FR
    {Color::F, Color::L}, // FL
    {Color::B, Color::L}, // BL
    {Color::B, Color::R}  // BR
}};

// ─────────────────────────────────────────────────────────────────────────────
// UTILITY TYPES
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Compact representation of a cubie permutation + orientation.
 * Used in CubeState for corners and edges.
 */
struct CornerCubie {
    uint8_t perm;   ///< Which corner is here (0-7, Corner enum)
    uint8_t orient; ///< Orientation of this corner (0, 1, or 2)

    bool operator==(const CornerCubie& o) const {
        return perm == o.perm && orient == o.orient;
    }
    bool operator!=(const CornerCubie& o) const { return !(*this == o); }
};

struct EdgeCubie {
    uint8_t perm;   ///< Which edge is here (0-11, Edge enum)
    uint8_t orient; ///< Orientation of this edge (0 or 1)

    bool operator==(const EdgeCubie& o) const {
        return perm == o.perm && orient == o.orient;
    }
    bool operator!=(const EdgeCubie& o) const { return !(*this == o); }
};

// ─────────────────────────────────────────────────────────────────────────────
// LOGGING
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Optional debug logging levels.
 * Set QBIK_LOG_LEVEL at compile time or at runtime via SolverConfig.
 */
enum class LogLevel : uint8_t {
    NONE    = 0,  ///< No output
    ERROR   = 1,  ///< Errors only
    INFO    = 2,  ///< Phase transitions, final result
    DEBUG   = 3,  ///< Step-by-step search trace
    VERBOSE = 4   ///< Full table lookups (very slow)
};

// ─────────────────────────────────────────────────────────────────────────────
// PRECOMPUTED TABLE SIZES (for memory budgeting on mobile)
// ─────────────────────────────────────────────────────────────────────────────
//
// Move tables (Phase 1):
//   twist_move[N_TWIST][18]      = 2187 × 18 × 2 bytes ≈  78 KB
//   flip_move[N_FLIP][18]        = 2048 × 18 × 2 bytes ≈  73 KB
//   udslice_move[N_UDSLICE][18]  =  495 × 18 × 2 bytes ≈  17 KB
//
// Move tables (Phase 2):
//   corner_perm_move[40320][10]  = 40320 × 10 × 2 bytes ≈ 806 KB
//   edge_perm_move[40320][10]    = 40320 × 10 × 2 bytes ≈ 806 KB
//   udslice_perm_move[24][10]    =    24 × 10 × 2 bytes ≈   1 KB
//
// Pruning tables (4-bit packed):
//   phase1_prune[N_TWIST × N_UDSLICE]  ≈ 541 KB (packed)
//   phase2_prune[N_CORNER_PERM × N_UDSLICE_PERM] ≈ 241 KB (packed)
//
// Total estimated RAM: ~2 MB — acceptable for Android NDK.
//
// ─────────────────────────────────────────────────────────────────────────────

} // namespace qbik
