# Are We Fast Yet in Rust

12 of the 14 benchmarks, translated from upstream's JavaScript (commit 18be356).
Two are left out on purpose, so the harness does not know their names.

- Compiler: rustc 1.90.0, `rustc --edition=2021 -C opt-level=3`, no cargo, no crates.
- Build: `./build.sh`. Run: `./harness NAME ITERATIONS INNER`.
- No `unsafe` (`#![forbid(unsafe_code)]`). A failed check exits 1.

## Memory strategy

- Trees and lists own their children through `Box` or `Vector` (Json, List, Storage,
  Towers, dictionary chains) and are freed when the root is dropped.
- Havlak's graphs and CD's red/black tree keep their objects in an `Arena`, a `Vec`
  indexed by a typed 32-bit id. Dropping the arena frees them.
- Bounce, NBody and Sieve use fixed arrays on the stack. Permute and Queens allocate
  their arrays anew in each run, as upstream does.

## Differences from upstream in structure

- som: only the parts that these 12 benchmarks use. `Vector` is a `Vec` whose capacity
  is upstream's array length, so unused slots are not filled with null. It still starts
  at 10 and doubles by moving into a new array. `at_put` panics where upstream would
  leave a hole, which never happens here.
- som: `Set` and `IdentitySet` are one type, as `==` on ids and integers is identity.
  `Set::at` is new. Loops that change the owner of a collection use an index, not `for_each`.
- Havlak: edges, union/find nodes and loops are stored by value, not allocated one by one.
  `BasicBlockEdge`'s constructor is `ControlFlowGraph::create_edge`.
- CD: vectors, motions, call signs and aircraft are values. A new voxel's vector gets its
  first motion before it is put into the map, and the vectors for the result are moved
  out of the map. A removed tree node's slot is reused.
- Json: values are an enum stored in the parent's vector. Only objects are boxed.
  Literals are an enum without text. The parser reads bytes and returns `Result`.
- Json: the text is embedded from `src/rap.json` with `include_str!`.
- List, Towers: `null` is `Option`. Storage: a slot is a 16-byte boxed slice, not a pointer.
- Harness: benchmarks are selected by a `match` and called statically. Messages about
  wrong results go to stderr. Exceptions are panics or `Result`.
