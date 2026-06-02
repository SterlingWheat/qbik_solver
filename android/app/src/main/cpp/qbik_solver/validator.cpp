/**
 * validator.cpp
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Implementation of Validator.
 *
 * Pipeline (in order, fail-fast):
 *   1. checkStringFormat      — length, charset, color counts, centers
 *   2. CubeState::fromString  — parse into cubie model
 *   3. checkCubieExistence    — all 8+12 cubies present exactly once
 *   4. checkCornerOrientation — sum of twists ≡ 0 mod 3
 *   5. checkEdgeOrientation   — sum of flips  ≡ 0 mod 2
 *   6. checkPermutationParity — sign(corners) == sign(edges)
 * ─────────────────────────────────────────────────────────────────────────────
 */

#include "validator.h"
#include <sstream>
#include <cstring>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// Error messages
// ─────────────────────────────────────────────────────────────────────────────

const char* validationErrorMessage(ValidationError err) {
    switch (err) {
        case ValidationError::NONE:
            return "No error";
        case ValidationError::WRONG_LENGTH:
            return "Input must be exactly 54 characters (9 per face, order U R F D L B)";
        case ValidationError::INVALID_CHARACTER:
            return "Invalid character: only 'U', 'R', 'F', 'D', 'L', 'B' are allowed";
        case ValidationError::WRONG_COLOR_COUNT:
            return "Each color must appear exactly 9 times";
        case ValidationError::INVALID_CENTER:
            return "Center sticker has wrong color for its face position";
        case ValidationError::INVALID_CORNER_COLORS:
            return "A corner position has an impossible color combination";
        case ValidationError::INVALID_EDGE_COLORS:
            return "An edge position has an impossible color combination";
        case ValidationError::DUPLICATE_CORNER:
            return "The same corner cubie appears in two positions";
        case ValidationError::DUPLICATE_EDGE:
            return "The same edge cubie appears in two positions";
        case ValidationError::CORNER_ORIENTATION:
            return "Corner orientation parity violated: a corner is twisted in-place "
                   "(sum of orientations ≢ 0 mod 3)";
        case ValidationError::EDGE_ORIENTATION:
            return "Edge orientation parity violated: an edge is flipped in-place "
                   "(sum of orientations ≢ 0 mod 2)";
        case ValidationError::PERMUTATION_PARITY:
            return "Permutation parity violated: an odd number of piece swaps detected "
                   "(corner and edge permutations have different signs)";
        default:
            return "Unknown validation error";
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 1 — String format check
// ─────────────────────────────────────────────────────────────────────────────

ValidationResult Validator::checkStringFormat(const std::string& s) {

    // ── 1a: Length ────────────────────────────────────────────────────────────
    if (s.size() != 54) {
        std::ostringstream msg;
        msg << "Got " << s.size() << " characters, expected 54";
        return ValidationResult::fail(ValidationError::WRONG_LENGTH, msg.str());
    }

    // ── 1b: Character set + count ─────────────────────────────────────────────
    //
    // Count occurrences of each valid color in one pass.
    // Map: U→0, R→1, F→2, D→3, L→4, B→5
    //
    int colorCount[6] = {0, 0, 0, 0, 0, 0};

    for (int i = 0; i < 54; ++i) {
        char c = s[i];
        int  idx = -1;
        switch (c) {
            case 'U': idx = 0; break;
            case 'R': idx = 1; break;
            case 'F': idx = 2; break;
            case 'D': idx = 3; break;
            case 'L': idx = 4; break;
            case 'B': idx = 5; break;
            default:
                std::ostringstream msg;
                msg << "Invalid character '" << c << "' at position " << i;
                return ValidationResult::fail(
                    ValidationError::INVALID_CHARACTER, msg.str());
        }
        colorCount[idx]++;
    }

    // ── 1c: Exactly 9 of each color ───────────────────────────────────────────
    {
        static const char* colorNames[] = {"U","R","F","D","L","B"};
        for (int i = 0; i < 6; ++i) {
            if (colorCount[i] != 9) {
                std::ostringstream msg;
                msg << "Color '" << colorNames[i] << "' appears "
                    << colorCount[i] << " times (expected 9)";
                return ValidationResult::fail(
                    ValidationError::WRONG_COLOR_COUNT, msg.str());
            }
        }
    }

    // ── 1d: Center stickers ───────────────────────────────────────────────────
    //
    // Center positions (0-indexed): U=4, R=13, F=22, D=31, L=40, B=49.
    // Each center must be the face's own color.
    // This also anchors the orientation convention: the solver does NOT
    // assume a fixed orientation of the whole cube, but the color assigned
    // to each face is determined by its center sticker.
    //
    static const int  centerPositions[6] = { 4, 13, 22, 31, 40, 49 };
    static const char centerExpected[6]  = {'U','R','F','D','L','B'};

    for (int face = 0; face < 6; ++face) {
        char got = s[centerPositions[face]];
        if (got != centerExpected[face]) {
            std::ostringstream msg;
            msg << "Center of face " << centerExpected[face]
                << " (position " << centerPositions[face] << ") has color '"
                << got << "' — centers are fixed and must match their face";
            return ValidationResult::fail(
                ValidationError::INVALID_CENTER, msg.str());
        }
    }

    return ValidationResult::ok();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 2 — Cubie existence check
// ─────────────────────────────────────────────────────────────────────────────

ValidationResult Validator::checkCubieExistence(const CubeState& state) {

    // ── 2a: Corners ───────────────────────────────────────────────────────────
    //
    // Verify each corner slot holds a valid cubie (0-7)
    // and that no cubie appears twice.
    //
    bool cornerSeen[NUM_CORNERS] = {};

    for (int slot = 0; slot < NUM_CORNERS; ++slot) {
        uint8_t cubie = state.corners[slot].perm;

        if (cubie >= NUM_CORNERS) {
            // fromString sets perm from the match loop — this shouldn't fire
            // if fromString succeeded, but is a safety net if state is
            // constructed manually.
            std::ostringstream msg;
            msg << "Corner slot " << slot << " has invalid cubie index " << (int)cubie;
            return ValidationResult::fail(
                ValidationError::INVALID_CORNER_COLORS, msg.str());
        }

        if (cornerSeen[cubie]) {
            std::ostringstream msg;
            msg << "Corner cubie " << (int)cubie << " appears in both slot "
                << slot << " and an earlier slot";
            return ValidationResult::fail(
                ValidationError::DUPLICATE_CORNER, msg.str());
        }
        cornerSeen[cubie] = true;
    }

    // All 8 must be seen exactly once — if no duplicates and all in [0,7], done.

    // ── 2b: Edges ─────────────────────────────────────────────────────────────
    bool edgeSeen[NUM_EDGES] = {};

    for (int slot = 0; slot < NUM_EDGES; ++slot) {
        uint8_t cubie = state.edges[slot].perm;

        if (cubie >= NUM_EDGES) {
            std::ostringstream msg;
            msg << "Edge slot " << slot << " has invalid cubie index " << (int)cubie;
            return ValidationResult::fail(
                ValidationError::INVALID_EDGE_COLORS, msg.str());
        }

        if (edgeSeen[cubie]) {
            std::ostringstream msg;
            msg << "Edge cubie " << (int)cubie << " appears in both slot "
                << slot << " and an earlier slot";
            return ValidationResult::fail(
                ValidationError::DUPLICATE_EDGE, msg.str());
        }
        edgeSeen[cubie] = true;
    }

    return ValidationResult::ok();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 3 — Corner orientation parity
// ─────────────────────────────────────────────────────────────────────────────

ValidationResult Validator::checkCornerOrientation(const CubeState& state) {
    //
    // Invariant: for any reachable cube state,
    //   sum(corners[i].orient for i in 0..7) ≡ 0 (mod 3)
    //
    // Proof sketch:
    //   In the solved state, the sum is 0.
    //   Each of the 18 moves changes the sum by 0 mod 3:
    //     U, D moves:     all corner orientation deltas are 0 → sum unchanged
    //     R, L, F, B:     delta pattern {2,1,2,1} or {1,2,1,2}
    //                     sum of any 4-element delta = 2+1+2+1 = 6 ≡ 0 (mod 3)
    //   Therefore the sum is invariant.
    //
    int twistSum = 0;
    for (int i = 0; i < NUM_CORNERS; ++i) {
        twistSum += state.corners[i].orient;
    }

    if (twistSum % 3 != 0) {
        std::ostringstream msg;
        msg << "Corner orientation sum = " << twistSum
            << " (must be divisible by 3). "
            << "This means a corner has been physically twisted in-place, "
            << "which is not reachable by legal moves.";
        return ValidationResult::fail(
            ValidationError::CORNER_ORIENTATION, msg.str());
    }

    return ValidationResult::ok();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 4 — Edge orientation parity
// ─────────────────────────────────────────────────────────────────────────────

ValidationResult Validator::checkEdgeOrientation(const CubeState& state) {
    //
    // Invariant: for any reachable cube state,
    //   sum(edges[i].orient for i in 0..11) ≡ 0 (mod 2)
    //
    // Proof sketch:
    //   In the solved state, the sum is 0.
    //   Moves that flip edges: F, F', B, B' — each flips exactly 4 edges.
    //   4 ≡ 0 (mod 2), so the parity is unchanged.
    //   All other moves (U, D, R, L and all X2) flip 0 edges.
    //   Therefore the sum is invariant mod 2.
    //
    int flipSum = 0;
    for (int i = 0; i < NUM_EDGES; ++i) {
        flipSum += state.edges[i].orient;
    }

    if (flipSum % 2 != 0) {
        std::ostringstream msg;
        msg << "Edge orientation sum = " << flipSum
            << " (must be even). "
            << "This means an edge has been physically flipped in-place, "
            << "which is not reachable by legal moves.";
        return ValidationResult::fail(
            ValidationError::EDGE_ORIENTATION, msg.str());
    }

    return ValidationResult::ok();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 5 — Permutation parity
// ─────────────────────────────────────────────────────────────────────────────

int Validator::permutationParity(const uint8_t* perm, int n) {
    //
    // Count inversions: pairs (i,j) where i < j but perm[i] > perm[j].
    // Parity = inversions % 2.
    //
    // O(n²) — fine for n=8 or n=12.
    //
    int inversions = 0;
    for (int i = 0; i < n - 1; ++i) {
        for (int j = i + 1; j < n; ++j) {
            if (perm[i] > perm[j]) {
                ++inversions;
            }
        }
    }
    return inversions % 2;
}

ValidationResult Validator::checkPermutationParity(const CubeState& state) {
    //
    // Invariant: for any reachable cube state,
    //   sign(σ_corners) × sign(σ_edges) = +1
    //   i.e. both permutations have the same parity.
    //
    // Proof sketch:
    //   Every HTM move is a 4-cycle on corners × 4-cycle on edges.
    //   A 4-cycle is an odd permutation (sign = -1).
    //   So each move flips BOTH parities simultaneously.
    //   The solved state has both parities even (identity permutation).
    //   After any move: both parities flip together → always equal.
    //
    // Example of violation: two edges swapped without anything else.
    //   edge parity = odd, corner parity = even → violation.
    //   This would require physically removing two edge pieces and
    //   reinserting them swapped.
    //

    // Extract corner permutation
    uint8_t cornerPerm[NUM_CORNERS];
    for (int i = 0; i < NUM_CORNERS; ++i) {
        cornerPerm[i] = state.corners[i].perm;
    }

    // Extract edge permutation
    uint8_t edgePerm[NUM_EDGES];
    for (int i = 0; i < NUM_EDGES; ++i) {
        edgePerm[i] = state.edges[i].perm;
    }

    int cornerParity = permutationParity(cornerPerm, NUM_CORNERS);
    int edgeParity   = permutationParity(edgePerm,   NUM_EDGES);

    if (cornerParity != edgeParity) {
        std::ostringstream msg;
        msg << "Permutation parity mismatch: "
            << "corner parity = " << (cornerParity == 0 ? "even" : "odd")
            << ", edge parity = " << (edgeParity   == 0 ? "even" : "odd")
            << ". This means an odd number of piece swaps occurred, "
            << "which requires physically disassembling the cube.";
        return ValidationResult::fail(
            ValidationError::PERMUTATION_PARITY, msg.str());
    }

    return ValidationResult::ok();
}

// ─────────────────────────────────────────────────────────────────────────────
// PUBLIC API
// ─────────────────────────────────────────────────────────────────────────────

ValidationResult Validator::validateState(const CubeState& state) {
    ValidationResult r;

    r = checkCubieExistence(state);    if (!r.valid) return r;
    r = checkCornerOrientation(state); if (!r.valid) return r;
    r = checkEdgeOrientation(state);   if (!r.valid) return r;
    r = checkPermutationParity(state); if (!r.valid) return r;

    return ValidationResult::ok();
}

ValidationResult Validator::validate(const std::string& s) {

    // ── Stage 1: string-level checks (no cubie model needed) ──────────────────
    ValidationResult r = checkStringFormat(s);
    if (!r.valid) return r;

    // ── Stage 2: parse into cubie model ───────────────────────────────────────
    bool parseOk = false;
    CubeState state = CubeState::fromString(s, parseOk);

    if (!parseOk) {
        // fromString failed despite passing string-level checks.
        // This means an invalid color combination on a corner or edge.
        // Determine which one by probing corner vs edge stickers.
        //
        // We can distinguish which type failed by re-examining the string:
        // Try identifying which slot failed.
        //
        // The simplest approach: report a generic cubie color error.
        // (A more detailed approach would re-run the detection loop,
        //  but that duplicates cube_state.cpp logic. Keep it simple here.)
        return ValidationResult::fail(
            ValidationError::INVALID_CORNER_COLORS,
            "Could not identify all cubie pieces from the sticker colors. "
            "Check for impossible color combinations on corners or edges.");
    }

    // ── Stage 3: physical validity checks on cubie model ─────────────────────
    return validateState(state);
}

} // namespace qbik
