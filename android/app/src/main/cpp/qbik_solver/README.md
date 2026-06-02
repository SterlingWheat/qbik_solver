# QBIK IA — Native Rubik's Cube Solver

Kociemba Two-Phase Algorithm implemented in C++17.
Designed for Android NDK integration with Flutter via Platform Channels.

## File Overview

### Production Sources (8 files)

| File | Responsibility |
|------|----------------|
| `cube_defs.h` | Enums, constants, cubie types, sticker layout tables |
| `cube_state.h/.cpp` | Cubie model, move application, coordinate extraction |
| `validator.h/.cpp` | Physical validity (orientation parity, permutation parity) |
| `move_tables.h/.cpp` | Precomputed coordinate transition tables (~1.7 MB RAM) |
| `pruning_tables.h/.cpp` | IDA* lower-bound heuristics via BFS (~3.1 MB RAM) |
| `kociemba_solver.h/.cpp` | Two-phase IDA* search engine |
| `solver_api.h/.cpp` | Public API + JNI bridge + JSON serialization |
| `CMakeLists.txt` | Android NDK + desktop build config |

### Public API

```cpp
#include "solver_api.h"

// Once at app startup (background thread):
qbik::initSolver();

// Per solve request:
auto result = qbik::solveCube("UUUUUUUUURRRR...BBB");
if (result.valid && !result.solved) {
    // result.moves = {"R", "U", "R'", "U'", ...}
}
```

### Input Format

54-character string, face order: U(0-8) R(9-17) F(18-26) D(27-35) L(36-44) B(45-53)

```
Solved: "UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB"
```

### Integration into Flutter (Android)

1. Place this directory at `android/app/src/main/cpp/qbik_solver/`
2. In `android/app/build.gradle`:
   ```groovy
   externalNativeBuild {
       cmake { path "src/main/cpp/qbik_solver/CMakeLists.txt" }
   }
   ```
3. Add `NativeSolver.kt` bridge class (template in `CMakeLists.txt`)
4. Call via Flutter Platform Channel (template in `CMakeLists.txt`)

### Desktop Build & Test

```bash
mkdir build && cd build
cmake .. -DCMAKE_BUILD_TYPE=Release
make -j$(nproc)
ctest --output-on-failure
```

### Performance (mid-range Android)

| Phase | Time |
|-------|------|
| `initSolver()` (once) | ~800–1200 ms |
| Typical solve | ~5–50 ms |
| Max solve (worst case) | <5000 ms (timeout) |

### Mathematical Basis

- **Phase 1**: IDA* reduces the cube to subgroup G1 = ⟨U,D,L²,R²,F²,B²⟩
  using coordinates: twist (3⁷=2187), flip (2¹¹=2048), udSlice (C(12,4)=495)
- **Phase 2**: IDA* solves within G1 using coordinates:
  cornerPerm (8!=40320), edgePerm8 (8!=40320), udSlicePerm (4!=24)
- **Pruning tables**: BFS-derived exact lower bounds, guarantee admissibility
- **Total RAM**: ~4.8 MB (move tables + pruning tables)

