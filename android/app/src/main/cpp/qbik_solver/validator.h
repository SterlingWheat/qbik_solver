/**
 * validator.h
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Physical validation of a Rubik's cube state.
 *
 * A cube state is VALID if and only if ALL of the following hold:
 *
 *   1. STRING FORMAT
 *      - Exactly 54 characters.
 *      - All characters in {'U','R','F','D','L','B'}.
 *      - Exactly 9 of each color.
 *      - One of each center sticker (positions 4,13,22,31,40,49).
 *
 *   2. CUBIE EXISTENCE
 *      - Every corner slot has a recognizable 3-color combination.
 *      - Every edge slot has a recognizable 2-color combination.
 *      - No cubie appears twice (no duplicates).
 *
 *   3. CORNER ORIENTATION PARITY
 *      - sum of all corner orientations ≡ 0 (mod 3).
 *      - This is a conserved quantity under all legal moves.
 *      - Violation = corner twisted in-place (physically impossible
 *        without disassembling the cube).
 *
 *   4. EDGE ORIENTATION PARITY
 *      - sum of all edge orientations ≡ 0 (mod 2).
 *      - Violation = edge flipped in-place (physically impossible).
 *
 *   5. PERMUTATION PARITY
 *      - parity(corner_permutation) == parity(edge_permutation).
 *      - Both must be even, or both must be odd.
 *      - Violation = single edge swap or single corner swap
 *        (achievable only by disassembling — not by legal moves).
 *
 * Mathematical basis:
 *   The group of all reachable cube states is a subgroup of
 *   S8 × Z3^8 × S12 × Z2^12 with the constraints:
 *     - Corner orientation sum ≡ 0 (mod 3)      [check 3]
 *     - Edge orientation sum ≡ 0 (mod 2)         [check 4]
 *     - sign(σ_c) × sign(σ_e) = +1               [check 5]
 *   where σ_c, σ_e are the corner and edge permutations.
 *
 *   These three constraints reduce the 519,024,039,293,878,272,000
 *   abstract positions to exactly 43,252,003,274,489,856,000 reachable ones.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#pragma once

#include "cube_defs.h"
#include "cube_state.h"
#include <string>
#include <vector>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// ValidationResult
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Categorized validation error codes.
 * Ordered from earliest-detected (cheapest) to latest (requires cubie model).
 */
enum class ValidationError : uint8_t {
    NONE = 0,

    // ── String-level errors ──────────────────────────────────────────────────
    WRONG_LENGTH,          ///< Input is not exactly 54 characters
    INVALID_CHARACTER,     ///< Character not in {'U','R','F','D','L','B'}
    WRONG_COLOR_COUNT,     ///< Not exactly 9 stickers of some color
    INVALID_CENTER,        ///< Center sticker has wrong color for its face

    // ── Cubie-level errors ───────────────────────────────────────────────────
    INVALID_CORNER_COLORS, ///< A corner slot has an impossible color combination
    INVALID_EDGE_COLORS,   ///< An edge slot has an impossible color combination
    DUPLICATE_CORNER,      ///< Same corner cubie appears in two slots
    DUPLICATE_EDGE,        ///< Same edge cubie appears in two slots

    // ── Physical parity errors ───────────────────────────────────────────────
    CORNER_ORIENTATION,    ///< Corner orientation sum ≢ 0 (mod 3) — twisted corner
    EDGE_ORIENTATION,      ///< Edge orientation sum ≢ 0 (mod 2)   — flipped edge
    PERMUTATION_PARITY,    ///< sign(corners) ≠ sign(edges)        — swapped piece
};

/**
 * Human-readable description of each error code.
 */
const char* validationErrorMessage(ValidationError err);

/**
 * Full result of a validation pass.
 */
struct ValidationResult {
    bool           valid;   ///< true iff all checks passed
    ValidationError error;  ///< error code (NONE if valid)
    std::string    message; ///< human-readable detail

    /**
     * Construct a passing result.
     */
    static ValidationResult ok() {
        return { true, ValidationError::NONE, "" };
    }

    /**
     * Construct a failing result.
     */
    static ValidationResult fail(ValidationError e, std::string msg) {
        return { false, e, std::move(msg) };
    }
};

// ─────────────────────────────────────────────────────────────────────────────
// Validator
// ─────────────────────────────────────────────────────────────────────────────

class Validator {
public:

    /**
     * Full validation pipeline.
     *
     * Runs all checks in order, returning the first failure encountered.
     * On success, the cube is guaranteed to be physically reachable from
     * the solved state (possibly with rotation).
     *
     * @param s  54-character sticker string (U R F D L B order)
     * @return   ValidationResult with valid=true or an error code + message
     */
    static ValidationResult validate(const std::string& s);

    /**
     * Validate from an already-parsed CubeState.
     * Skips string-level checks (1) — only runs checks 3, 4, 5.
     * Used internally after fromString() succeeds.
     *
     * @param state  Parsed cubie model
     * @return       ValidationResult
     */
    static ValidationResult validateState(const CubeState& state);

private:

    // ── Check 1: String format ────────────────────────────────────────────────

    /**
     * Verify length, character set, color counts, and center stickers.
     * O(54) time.
     */
    static ValidationResult checkStringFormat(const std::string& s);

    // ── Check 2: Cubie existence ──────────────────────────────────────────────

    /**
     * Verify all 8 corner cubies are present exactly once,
     * and all 12 edge cubies are present exactly once.
     * Also catches unrecognized color combinations.
     * O(8×3 + 12×2) time.
     */
    static ValidationResult checkCubieExistence(const CubeState& state);

    // ── Check 3: Corner orientation parity ───────────────────────────────────

    /**
     * Verify sum(corner[i].orient, i=0..7) ≡ 0 (mod 3).
     *
     * Mathematical basis:
     *   Every legal move changes the total corner twist by 0 mod 3.
     *   (Each move that twists corners does so in pairs summing to 0 mod 3.)
     *   The solved state has total twist 0.
     *   Therefore all reachable states have total twist 0.
     *
     * A non-zero sum means a corner was physically twisted in place,
     * which is impossible by legal moves.
     */
    static ValidationResult checkCornerOrientation(const CubeState& state);

    // ── Check 4: Edge orientation parity ─────────────────────────────────────

    /**
     * Verify sum(edge[i].orient, i=0..11) ≡ 0 (mod 2).
     *
     * Mathematical basis:
     *   F, F', B, B' flip exactly 4 edges each → total flip change is 0 mod 2.
     *   All other moves flip 0 edges.
     *   Therefore the edge flip parity is invariant under legal moves.
     *
     * A non-zero sum means an edge was physically flipped in place,
     * which is impossible by legal moves.
     */
    static ValidationResult checkEdgeOrientation(const CubeState& state);

    // ── Check 5: Permutation parity ───────────────────────────────────────────

    /**
     * Verify parity(corner_permutation) == parity(edge_permutation).
     *
     * Mathematical basis:
     *   Every legal move is a product of one 4-cycle on corners and one
     *   4-cycle on edges. A 4-cycle has odd permutation sign (it is a
     *   product of 3 transpositions). So every move changes BOTH the
     *   corner parity AND the edge parity simultaneously, preserving their
     *   equality. Since the solved state has both parities even, all
     *   reachable states have equal parities.
     *
     * Parity of a permutation σ:
     *   Count the number of inversions: pairs (i,j) with i<j but σ(i)>σ(j).
     *   Even number of inversions → even permutation (sign = +1).
     *   Odd  number of inversions → odd  permutation (sign = -1).
     *
     * A parity mismatch means exactly one piece was swapped
     * (e.g. two edges exchanged), achievable only by disassembly.
     */
    static ValidationResult checkPermutationParity(const CubeState& state);

    // ── Parity helpers ────────────────────────────────────────────────────────

    /**
     * Compute the parity of a permutation using inversion count.
     * @param perm  array of n values, each in [0, n)
     * @param n     length
     * @return      0 = even parity, 1 = odd parity
     */
    static int permutationParity(const uint8_t* perm, int n);
};

} // namespace qbik
