# Are We Fast Yet in Zig

12 of the 14 benchmarks, translated from upstream's JavaScript (commit 18be356).
Two are left out because their license is unclear.

- Compiler: zig 0.17.1, `zig build-exe -O ReleaseFast -mcpu=baseline`, no libc.
- Floats are strict (Zig's default), without FMA.
- Build with `./build.sh`, run with `./harness NAME ITERATIONS INNER`.

ReleaseFast removes bounds checks, integer overflow checks and null checks.
The source has no tricks to avoid them: built with `-O ReleaseSafe` all 12
benchmarks verify too.

## Memory

Objects come from a `std.heap.ArenaAllocator` on top of `std.heap.smp_allocator`.
Resetting an arena keeps its memory for reuse. All of this is inside the timing.

- Json, List, Storage, Towers: one arena, reset before each inner iteration.
- CD: one arena for the aircraft and the position tree, one reset after each frame.
- Havlak: one arena for the graph and the main loop structure, one reset after
  each findLoops call.
- The other benchmarks do not allocate.

## Differences from upstream

- `forEach` with a closure is an iterator and a `while` loop. `hasSome` takes a
  function and a context value, both known at compile time.
- som has only what these 12 benchmarks use. `IdentitySet` and
  `IdentityDictionary` are aliases of `Set` and `Dictionary`, which already
  compare by identity. `Vector.at` returns null from `last_idx` on, as in C++.
- `Vector`, `Set` and `Dictionary` are mostly values inside their owner.
- CD: 2D and 3D vectors are values, as in C++. Aircraft, motions, collisions and
  tree nodes are heap objects.
- Bounce, NBody, Permute, Queens, Sieve, Towers: the small fixed arrays are on
  the stack or in the benchmark object. Balls and bodies are values in them.
- Json: a value is a tagged union of pointers. The current character is a byte.
  Captured strings are copied, as in Java and C++. Parse errors are Zig errors.
- Storage: an array element is a slice (16 bytes), an empty one stands for null.
- String constants (colors, block types) are enums, as in Java.
