/**
 * kociemba_solver.cpp
 * QBIK IA — Native Rubik's Cube Solver
 * ─────────────────────────────────────────────────────────────────────────────
 * Kociemba Two-Phase Algorithm — IDA* implementation.
 *
 * SEARCH LOOP STRUCTURE
 * ─────────────────────
 *
 *  for d1 = 0 .. MAX_PHASE1_DEPTH:
 *    IDA*(phase1, depth=d1):
 *      if node in G1:
 *        apply phase1 moves to CubeState → get phase2 starting node
 *        for d2 = 0 .. MAX_PHASE2_DEPTH:
 *          IDA*(phase2, depth=d2):
 *            if solved:
 *              record solution (phase1_moves + phase2_moves)
 *              if len <= maxSolutionLength: return immediately
 *      if h(node) > remaining_depth: prune
 *      for each move m:
 *        if not prunable(m, lastMove):
 *          apply m to coordinates (table lookup)
 *          recurse
 *
 * KEY PERFORMANCE PROPERTIES
 * ──────────────────────────
 * - No CubeState manipulation during search (pure coordinate arithmetic)
 * - Each node expansion = 1-3 table lookups + 1 comparison
 * - Move pruning reduces branching factor ~18 → ~13.3 (Phase 1)
 *                                    and ~10 → ~7.5 (Phase 2)
 * - Pruning tables eliminate entire subtrees before recursing
 *
 * ─────────────────────────────────────────────────────────────────────────────
 */

#include "kociemba_solver.h"
#include <stdexcept>
#include <iostream>
#include <algorithm>
#include <functional>

namespace qbik {

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 1 — Table management
// ─────────────────────────────────────────────────────────────────────────────

void KociembaSolver::initTables() {
    MoveTables::instance().build();
    PruningTables::instance().build();
}

bool KociembaSolver::tablesReady() {
    return MoveTables::instance().isBuilt() &&
           PruningTables::instance().isBuilt();
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 2 — Move pruning
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Face group for each move: U=0, R=1, F=2, D=3, L=4, B=5
 * Used to detect same-face and opposite-face redundancy.
 */
static constexpr int MOVE_FACE[18] = {
    0,0,0,  // U, U2, U'
    1,1,1,  // R, R2, R'
    2,2,2,  // F, F2, F'
    3,3,3,  // D, D2, D'
    4,4,4,  // L, L2, L'
    5,5,5   // B, B2, B'
};

/**
 * Opposite face pairs: U↔D(0↔3), R↔L(1↔4), F↔B(2↔5)
 * For opposite faces, we impose an ordering to avoid duplicates:
 * only allow the higher-numbered face after the lower-numbered face.
 * e.g. U then D is allowed, D then U is redundant (same result, different order).
 */
static constexpr int OPPOSITE_FACE[6] = { 3, 4, 5, 0, 1, 2 };

bool KociembaSolver::shouldPruneMove(int move, int lastMove) {
    if (lastMove < 0) return false;

    int curFace  = MOVE_FACE[move];
    int lastFace = MOVE_FACE[lastMove];

    // Same face: X followed by any X-face move is always reducible
    // (XX=X2, XX'=I, XX2=X' — all shorter or equal to two moves).
    if (curFace == lastFace) return true;

    // Opposite face commuting: impose canonical order (lower face index first).
    // If lastMove was on face F and current is on opposite(F), only allow
    // current if curFace < lastFace. This eliminates half the (U,D) (R,L) (F,B)
    // commuting pairs without losing any solutions.
    if (OPPOSITE_FACE[curFace] == lastFace && curFace > lastFace) return true;

    return false;
}

/**
 * Phase-2 move indices (into PHASE2_MOVES[]):
 *   0=U, 1=U2, 2=U', 3=R2, 4=F2, 5=D, 6=D2, 7=D', 8=L2, 9=B2
 *
 * Face of each Phase-2 move (indexed by p2 index):
 */
static constexpr int P2_MOVE_FACE[10] = {
    0, 0, 0,  // U, U2, U'
    1,        // R2
    2,        // F2
    3, 3, 3,  // D, D2, D'
    4,        // L2
    5         // B2
};

bool KociembaSolver::shouldPruneP2Move(int p2MoveIdx, int lastP2Idx) {
    if (lastP2Idx < 0) return false;

    int curFace  = P2_MOVE_FACE[p2MoveIdx];
    int lastFace = P2_MOVE_FACE[lastP2Idx];

    if (curFace == lastFace) return true;

    // For half-turn-only faces (R2, F2, L2, B2 — faces 1,2,4,5),
    // there's only one move per face, so X2 X2 = I is already caught
    // by same-face pruning above.

    if (OPPOSITE_FACE[curFace] == lastFace && curFace > lastFace) return true;

    return false;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 3 — Phase 2 node construction
// ─────────────────────────────────────────────────────────────────────────────

Phase2Node KociembaSolver::phase2NodeFromState(const CubeState& state) {
    return {
        state.getCornerPerm(),
        state.getEdgePerm8(),
        state.getUDSlicePerm()
    };
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 4 — Phase 1 IDA*
// ─────────────────────────────────────────────────────────────────────────────

bool KociembaSolver::searchPhase1(const Phase1Node& node,
                                   int depth,
                                   int maxDepth,
                                   int lastMove,
                                   std::vector<int>& path)
{
    // ── Goal check ────────────────────────────────────────────────────────────
    if (node.isGoal()) {
        // Reached G1. Now run Phase 2 from the corresponding CubeState.
        // We need to reconstruct the actual CubeState from the path.
        return true;  // signal to caller to launch Phase 2
    }

    // ── Pruning ───────────────────────────────────────────────────────────────
    uint8_t h = PT_->phase1H(node.twist, node.flip, node.udSlice);
    if (h > static_cast<uint8_t>(depth)) return false;  // cannot reach G1

    if (depth == 0) return false;  // depth exhausted, not at goal

    // ── Timeout check (every 1024 nodes) ─────────────────────────────────────
    // Checking every node would be expensive. We amortize the check.
    static thread_local int checkCounter = 0;
    if ((++checkCounter & 0x3FF) == 0) {
        if (std::chrono::steady_clock::now() >= deadline_) {
            timedOut_ = true;
            return false;
        }
    }

    // ── Expand ───────────────────────────────────────────────────────────────
    for (int m = 0; m < NUM_MOVES; ++m) {
        if (shouldPruneMove(m, lastMove)) continue;
        if (timedOut_) return false;

        // Apply move via table lookups — O(1), no CubeState needed
        Phase1Node next{
            MT_->twistMove   [node.twist  ][m],
            MT_->flipMove    [node.flip   ][m],
            MT_->udSliceMove [node.udSlice][m]
        };

        path.push_back(m);

        if (searchPhase1(next, depth - 1, maxDepth, m, path)) {
            return true;
        }

        path.pop_back();
    }

    return false;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 5 — Phase 2 IDA*
// ─────────────────────────────────────────────────────────────────────────────

bool KociembaSolver::searchPhase2(const Phase2Node& node,
                                   int depth,
                                   int maxDepth,
                                   int lastMove,
                                   std::vector<int>& path)
{
    // ── Goal check ────────────────────────────────────────────────────────────
    if (node.isGoal()) return true;

    // ── Pruning ───────────────────────────────────────────────────────────────
    uint8_t h = PT_->phase2H(node.cornerPerm,
                              node.edgePerm8,
                              node.udSlicePerm);
    if (h > static_cast<uint8_t>(depth)) return false;

    if (depth == 0) return false;

    // ── Timeout check ─────────────────────────────────────────────────────────
    static thread_local int checkCounter2 = 0;
    if ((++checkCounter2 & 0x3FF) == 0) {
        if (std::chrono::steady_clock::now() >= deadline_) {
            timedOut_ = true;
            return false;
        }
    }

    // ── Expand ───────────────────────────────────────────────────────────────
    // Find lastMove's index in PHASE2_MOVES (or -1 if not a Phase-2 move)
    int lastP2Idx = -1;
    if (lastMove >= 0) {
        for (int i = 0; i < NUM_MOVES_PHASE2; ++i) {
            if (PHASE2_MOVES[i] == lastMove) { lastP2Idx = i; break; }
        }
    }

    for (int i = 0; i < NUM_MOVES_PHASE2; ++i) {
        if (shouldPruneP2Move(i, lastP2Idx)) continue;
        if (timedOut_) return false;

        int m = PHASE2_MOVES[i];

        Phase2Node next{
            static_cast<int>(MT_->cornerPermMove  [node.cornerPerm  ][i]),
            static_cast<int>(MT_->edgePermMove    [node.edgePerm8   ][i]),
            static_cast<int>(MT_->udSlicePermMove [node.udSlicePerm ][i])
        };

        path.push_back(m);

        if (searchPhase2(next, depth - 1, maxDepth, m, path)) {
            return true;
        }

        path.pop_back();
    }

    return false;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 6 — Main solve()
// ─────────────────────────────────────────────────────────────────────────────

std::vector<int> KociembaSolver::solve(const CubeState& state,
                                        const SolverConfig& config)
{
    if (!tablesReady()) {
        throw std::runtime_error("KociembaSolver: tables not built. "
                                 "Call KociembaSolver::initTables() first.");
    }

    // Cache table pointers for the duration of this solve
    MT_ = &MoveTables::instance();
    PT_ = &PruningTables::instance();
    cfg_ = config;

    // ── Already solved ────────────────────────────────────────────────────────
    if (state.isSolved()) {
        if (config.logLevel >= LogLevel::INFO) {
            std::cout << "[Kociemba] Cube is already solved.\n";
        }
        return {};
    }

    // ── Set deadline ─────────────────────────────────────────────────────────
    deadline_ = std::chrono::steady_clock::now()
              + std::chrono::milliseconds(config.timeoutMs);
    timedOut_ = false;

    // ── Extract initial Phase 1 coordinates ──────────────────────────────────
    Phase1Node p1Start{
        state.getTwist(),
        state.getFlip(),
        state.getUDSlice()
    };

    if (config.logLevel >= LogLevel::INFO) {
        std::cout << "[Kociemba] Start: twist=" << p1Start.twist
                  << " flip=" << p1Start.flip
                  << " udSlice=" << p1Start.udSlice << "\n";
    }

    // ── Best solution tracking ────────────────────────────────────────────────
    std::vector<int> bestSolution;
    int bestLen = config.maxSolutionLength + 1;

    // ── Outer loop: Phase 1 IDA* depths ──────────────────────────────────────
    for (int d1 = 0; d1 <= MAX_PHASE1_DEPTH; ++d1) {
        if (timedOut_) break;

        if (config.logLevel >= LogLevel::DEBUG) {
            std::cout << "[Kociemba] Phase 1 depth=" << d1 << "\n";
        }

        // IDA* for Phase 1 at depth d1.
        // We collect ALL Phase-1 solutions at this depth and try Phase-2 on each.
        // To do this efficiently, we use the standard IDA* with a callback
        // approach: when Phase 1 finds a goal, we immediately run Phase 2.

        // phase1Path accumulates the move sequence during search
        std::vector<int> phase1Path;
        phase1Path.reserve(d1);

        // We need a modified IDA* that:
        // 1. At each G1 node, runs Phase 2 and possibly records a solution
        // 2. Continues searching (doesn't return immediately) to find shorter solutions
        //
        // We implement this inline here using a recursive lambda with capture.

        std::function<void(const Phase1Node&, int, int, std::vector<int>&)>
        runPhase1 = [&](const Phase1Node& node,
                        int depth,
                        int lastMove,
                        std::vector<int>& p1path) -> void
        {
            if (timedOut_) return;

            // ── G1 reached: run Phase 2 ───────────────────────────────────────
            if (node.isGoal()) {
                int p1Len = static_cast<int>(p1path.size());
                int p2Budget = bestLen - 1 - p1Len; // budget for phase 2
                if (p2Budget < 0) return; // can't improve

                // Reconstruct CubeState after Phase 1 moves
                CubeState p2State = state;
                for (int m : p1path) p2State.applyMove(m);

                Phase2Node p2Start = phase2NodeFromState(p2State);

                if (config.logLevel >= LogLevel::DEBUG) {
                    std::cout << "[Kociemba] G1 reached in " << p1Len
                              << " moves. Phase2: cp=" << p2Start.cornerPerm
                              << " ep=" << p2Start.edgePerm8
                              << " sp=" << p2Start.udSlicePerm << "\n";
                }

                // Already solved after Phase 1?
                if (p2Start.isGoal()) {
                    bestSolution = p1path;
                    bestLen = p1Len;
                    if (config.logLevel >= LogLevel::INFO) {
                        std::cout << "[Kociemba] Solution (Phase1 only): "
                                  << bestLen << " moves\n";
                    }
                    return;
                }

                // Phase 2 IDA* over depths 1..p2Budget
                int p2H = PT_->phase2H(p2Start.cornerPerm,
                                        p2Start.edgePerm8,
                                        p2Start.udSlicePerm);

                for (int d2 = p2H; d2 <= p2Budget; ++d2) {
                    if (timedOut_) return;

                    if (config.logLevel >= LogLevel::DEBUG) {
                        std::cout << "[Kociemba]   Phase 2 depth=" << d2 << "\n";
                    }

                    std::vector<int> phase2Path;
                    phase2Path.reserve(d2);

                    if (searchPhase2(p2Start, d2, d2, -1, phase2Path)) {
                        // Found a solution
                        int totalLen = p1Len + static_cast<int>(phase2Path.size());
                        if (totalLen < bestLen) {
                            bestLen = totalLen;
                            bestSolution = p1path;
                            bestSolution.insert(bestSolution.end(),
                                                phase2Path.begin(),
                                                phase2Path.end());

                            if (config.logLevel >= LogLevel::INFO) {
                                std::cout << "[Kociemba] Solution: "
                                          << bestLen << " moves"
                                          << " (P1=" << p1Len
                                          << " P2=" << phase2Path.size() << ")\n";
                            }
                        }
                        break; // optimal Phase-2 for this Phase-1 path found
                    }
                }
                return;
            }

            // ── Pruning ───────────────────────────────────────────────────────
            uint8_t h = PT_->phase1H(node.twist, node.flip, node.udSlice);
            if (h > static_cast<uint8_t>(depth)) return;
            if (depth == 0) return;

            // ── Timeout ───────────────────────────────────────────────────────
            static thread_local int cc = 0;
            if ((++cc & 0x3FF) == 0) {
                if (std::chrono::steady_clock::now() >= deadline_) {
                    timedOut_ = true;
                    return;
                }
            }

            // ── Expand ────────────────────────────────────────────────────────
            for (int m = 0; m < NUM_MOVES; ++m) {
                if (shouldPruneMove(m, lastMove)) continue;
                if (timedOut_) return;
                // Prune: can't possibly beat bestSolution
                if (static_cast<int>(p1path.size()) + depth >= bestLen) return;

                Phase1Node next{
                    MT_->twistMove   [node.twist  ][m],
                    MT_->flipMove    [node.flip   ][m],
                    MT_->udSliceMove [node.udSlice][m]
                };

                p1path.push_back(m);
                runPhase1(next, depth - 1, m, p1path);
                p1path.pop_back();
            }
        };

        runPhase1(p1Start, d1, -1, phase1Path);

        // If we found a solution and it's good enough, stop
        if (!bestSolution.empty() && bestLen <= config.maxSolutionLength) {
            break;
        }

        // If timed out but have a solution, use it
        if (timedOut_ && !bestSolution.empty()) break;
    }

    // ── Result ────────────────────────────────────────────────────────────────
    if (bestSolution.empty()) {
        if (timedOut_) {
            throw std::runtime_error(
                "KociembaSolver: timeout reached with no solution found. "
                "Try increasing timeoutMs.");
        }
        throw std::runtime_error(
            "KociembaSolver: no solution found. "
            "This should not happen on a valid cube — check validation.");
    }

    if (config.logLevel >= LogLevel::INFO) {
        std::cout << "[Kociemba] Final solution: " << bestLen << " moves\n";
    }

    return bestSolution;
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION 7 — Notation conversion
// ─────────────────────────────────────────────────────────────────────────────

std::vector<std::string> KociembaSolver::movesToNotation(
    const std::vector<int>& moves)
{
    std::vector<std::string> result;
    result.reserve(moves.size());
    for (int m : moves) {
        result.emplace_back(MOVE_NAMES[m]);
    }
    return result;
}

} // namespace qbik
