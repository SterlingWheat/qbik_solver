/**
 * cube_state.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Internal representation of the cube as two arrays of cubies:
 *   - corners[8]:  each slot holds (which_corner, orientation)
 *   - edges[12]:   each slot holds (which_edge,   orientation)
 *
 * This is the cubie-level model used throughout the solver.
 * It is NOT the 54-sticker string — that lives only at the boundary
 * (parsing in fromString / serialization in toString).
 *
 * Coordinate extraction:
 *   The six Kociemba coordinates are computed from this model:
 *     Phase 1:  twist, flip, udSlice
 *     Phase 2:  cornerPerm, edgePerm8, udSlicePerm
 *
 * Move application:
 *   Each of the 18 HTM moves is a known permutation+orientation-delta
 *   on corners and edges. Applied directly to the cubie arrays.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include "cube_defs.h"
#include <string>
#include <array>
#include <cstdint>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// CubeState
// ─────────────────────────────────────────────────────────────────────────────

class CubeState {
public:

    // ── Storage ──────────────────────────────────────────────────────────────

    /**
     * corners[i] = the cubie currently in corner slot i.
     *   .perm   = which corner (Corner enum, 0-7)
     *   .orient = twist of that corner (0, 1, 2)
     *             0 = U/D sticker faces U/D
     *             1 = rotated clockwise once
     *             2 = rotated clockwise twice (= counter-clockwise once)
     */
    std::array<CornerCubie, NUM_CORNERS> corners;

    /**
     * edges[i] = the cubie currently in edge slot i.
     *   .perm   = which edge (Edge enum, 0-11)
     *   .orient = flip of that edge (0 = correct, 1 = flipped)
     */
    std::array<EdgeCubie, NUM_EDGES> edges;

    // ── Construction ─────────────────────────────────────────────────────────

    /**
     * Default-constructs the solved state.
     * corners[i] = {i, 0}, edges[i] = {i, 0} for all i.
     */
    CubeState();

    /**
     * Copy constructor (compiler-generated is fine, explicit for clarity).
     */
    CubeState(const CubeState&) = default;
    CubeState& operator=(const CubeState&) = default;

    // ── Parsing ───────────────────────────────────────────────────────────────

    /**
     * Construct a CubeState from a 54-character sticker string.
     *
     * Format:  U(0-8) R(9-17) F(18-26) D(27-35) L(36-44) B(45-53)
     * Characters must be exactly: 'U','R','F','D','L','B'
     *
     * The function identifies each corner and edge cubie by matching
     * its three (or two) sticker colors to the known cubie color sets,
     * then computes orientation from the sticker positions.
     *
     * @param s  54-character input string
     * @param ok Set to false on any parse error, true on success
     * @return   Parsed CubeState (undefined if ok==false)
     */
    static CubeState fromString(const std::string& s, bool& ok);

    /**
     * Serialize back to a 54-character sticker string.
     * Useful for debugging and round-trip tests.
     */
    std::string toString() const;

    // ── Solved check ─────────────────────────────────────────────────────────

    /**
     * Returns true iff this state equals the solved cube.
     * Equivalent to (twist==0 && flip==0 && cornerPerm==0 && edgePerm8==0 ...)
     * but faster via direct array comparison.
     */
    bool isSolved() const;

    // ── Move application ─────────────────────────────────────────────────────

    /**
     * Apply a single HTM move in-place.
     * Move is encoded as int 0-17 (matches Move enum).
     * This is the hot path — must be as fast as possible.
     */
    void applyMove(int move);

    /**
     * Apply a sequence of moves.
     */
    void applyMoves(const std::vector<int>& moves);

    // ── Kociemba Phase 1 coordinates ─────────────────────────────────────────

    /**
     * Twist coordinate [0, 2186].
     *
     * Encodes the orientation of all 8 corners as a base-3 number.
     * twist = sum(corners[i].orient * 3^(6-i)) for i=0..6
     * (The 8th corner's orientation is determined by the constraint
     *  that the total twist sum must be 0 mod 3.)
     *
     * twist == 0  ⟺  all corners correctly oriented.
     */
    int getTwist() const;

    /**
     * Flip coordinate [0, 2047].
     *
     * Encodes the orientation of the first 11 edges as a base-2 number.
     * flip = sum(edges[i].orient * 2^(10-i)) for i=0..10
     *
     * flip == 0  ⟺  all edges correctly oriented.
     */
    int getFlip() const;

    /**
     * UDSlice coordinate [0, 494].
     *
     * Encodes WHICH 4 of the 12 edge slots currently hold the
     * UD-slice edges (FR=8, FL=9, BL=10, BR=11), without caring
     * about their order within those 4 slots.
     *
     * Uses the combinatorial number system:
     *   udSlice = C(p[3],4) + C(p[2],3) + C(p[1],2) + C(p[0],1)
     * where p[] are the positions (in ascending order) of slice edges.
     *
     * udSlice == 0  ⟺  all 4 slice edges are in slots 8,9,10,11
     *                  (not necessarily in order — order is Phase 2).
     */
    int getUDSlice() const;

    // ── Kociemba Phase 2 coordinates ─────────────────────────────────────────

    /**
     * Corner permutation coordinate [0, 40319].
     *
     * Encodes the ordering of all 8 corners using the Lehmer code
     * (factorial number system):
     *   cornerPerm = sum over i of (rank of corners[i].perm among
     *                remaining unpicked values) * (7-i)!
     *
     * cornerPerm == 0  ⟺  corners are in identity order (0,1,2,...,7).
     */
    int getCornerPerm() const;

    /**
     * Edge permutation coordinate (Phase 2) [0, 40319].
     *
     * Encodes the ordering of the 8 UD-layer edges (slots 0-7: UR..DB)
     * using the Lehmer code, same method as cornerPerm.
     *
     * Only valid when the cube is already in G1 (udSlice == 0).
     */
    int getEdgePerm8() const;

    /**
     * UDSlice permutation coordinate [0, 23].
     *
     * Encodes the ordering of the 4 UD-slice edges within their 4 slots
     * (slots 8-11: FR, FL, BL, BR) using the Lehmer code.
     *
     * Only valid when the cube is already in G1 (udSlice == 0).
     */
    int getUDSlicePerm() const;

    // ── Utility ───────────────────────────────────────────────────────────────

    /**
     * Equality comparison (for tests).
     */
    bool operator==(const CubeState& other) const;
    bool operator!=(const CubeState& other) const;

private:

    // ── Internal move helpers ─────────────────────────────────────────────────

    /**
     * Apply a corner permutation cycle + orientation delta.
     * Used internally by applyMove.
     *
     * @param cycle   4 corner slot indices forming the cycle (a→b→c→d→a)
     * @param delta   orientation change per position {da, db, dc, dd}
     */
    void applyCornersMove(const std::array<int,4>& cycle,
                          const std::array<int,4>& delta);

    /**
     * Apply an edge permutation cycle + orientation delta.
     *
     * @param cycle  4 edge slot indices forming the cycle
     * @param flip   1 if all edges in this move flip orientation, 0 otherwise
     */
    void applyEdgesMove(const std::array<int,4>& cycle, int flip);

    // ── Lehmer code helper ────────────────────────────────────────────────────

    /**
     * Compute the Lehmer (factoriadic) rank of a permutation.
     * @param perm  array of n distinct values in [0, n)
     * @param n     length of the permutation
     * @return      rank in [0, n!)
     */
    static int lehmerRank(const uint8_t* perm, int n);
};

// ─────────────────────────────────────────────────────────────────────────────
// Move table data (defined in cube_state.cpp)
// ─────────────────────────────────────────────────────────────────────────────

/**
 * For each of the 18 moves, the corner cycle and orientation deltas.
 *
 * Layout: MOVE_CORNER_DATA[move] = { {c0,c1,c2,c3}, {d0,d1,d2,d3} }
 *   meaning: after the move, the cubie that was in slot c3 goes to c0,
 *            c0 → c1, c1 → c2, c2 → c3  (clockwise cycle).
 *   The orientation of the cubie moving INTO slot cN changes by dN mod 3.
 *
 * Corner orientation convention (Kociemba):
 *   0 = U/D sticker facing U/D
 *   1 = twisted clockwise
 *   2 = twisted counter-clockwise
 *   Deltas: U/D moves → {0,0,0,0}, F/B moves → {2,1,2,1} or similar,
 *           R/L moves → {1,2,1,2} or similar.
 */
struct MoveCornerData {
    std::array<int, 4> cycle;   ///< corner slot indices
    std::array<int, 4> delta;   ///< orientation change per position
};

/**
 * For each of the 18 moves, the edge cycle and flip flag.
 *
 * Layout: MOVE_EDGE_DATA[move] = { {e0,e1,e2,e3}, flip }
 * flip = 1 means all 4 edges in this cycle toggle orientation.
 * Only F, F', B, B' flip edges. All other moves preserve edge orientation.
 */
struct MoveEdgeData {
    std::array<int, 4> cycle;   ///< edge slot indices
    int flip;                   ///< 1 = edges flip, 0 = they don't
};

// Declared here, defined in cube_state.cpp
extern const std::array<MoveCornerData, NUM_MOVES> MOVE_CORNER_DATA;
extern const std::array<MoveEdgeData,   NUM_MOVES> MOVE_EDGE_DATA;

// ─────────────────────────────────────────────────────────────────────────────
// Factorial lookup (for Lehmer code — n! for n=0..8)
// ─────────────────────────────────────────────────────────────────────────────

constexpr std::array<int, 9> FACTORIAL = {
    1, 1, 2, 6, 24, 120, 720, 5040, 40320
};

// ─────────────────────────────────────────────────────────────────────────────
// Binomial coefficient lookup C(n, k) for udSlice coordinate
// n in [0,11], k in [0,4]
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Cnk[n][k] = C(n, k)  for n=0..11, k=0..4.
 * Precomputed to avoid runtime division in the hot coordinate path.
 */
constexpr std::array<std::array<int, 5>, 12> CNK = {{
    {1, 0,  0,  0,   0},  // n=0
    {1, 1,  0,  0,   0},  // n=1
    {1, 2,  1,  0,   0},  // n=2
    {1, 3,  3,  1,   0},  // n=3
    {1, 4,  6,  4,   1},  // n=4
    {1, 5, 10, 10,   5},  // n=5
    {1, 6, 15, 20,  15},  // n=6
    {1, 7, 21, 35,  35},  // n=7
    {1, 8, 28, 56,  70},  // n=8
    {1, 9, 36, 84, 126},  // n=9
    {1,10, 45,120, 210},  // n=10
    {1,11, 55,165, 330},  // n=11
}};

} // namespace qbik
