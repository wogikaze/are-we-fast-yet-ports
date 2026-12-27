# Are We Fast Yet in MoonBit

Port of 12 of the 14 benchmarks (upstream commit 18be356). DeltaBlue and Richards
are left out because their license is unclear.

`./build.sh` makes `./harness`; run it as `harness NAME ITERATIONS INNER`.

- Compiler: moon 0.1.20261218, moonc v1.0.0-rc3+59b6157b9, only moonbitlang/core.
- Flags: `moon build --target native --release`. moon then runs
  `/usr/bin/cc -O2 -fwrapv -fno-strict-aliasing -ffp-contract=off`.
- Clock: `@bench.monotonic_clock_start/end` from core. No C stub.
- `rap.mbt` is generated from `rap.json` by `build.sh`.
- Memory: MoonBit's own runtime, i.e. reference counting on mimalloc with a
  backup cycle collector. Nothing is freed or pooled by hand.

## Differences from upstream

- `null` is `Option`. `new Array(n)` is `FixedArray[T?]` filled with `None`.
- `verifyResult(benchmark())` is one trait method, `run_once`, because the result
  types differ. Harness calls go through the trait object `&Benchmark`.
- som: `Vector.sort` and `Vector.remove` are left out (only DeltaBlue uses them),
  and so is `Set.collect` (unused). `IdentityDictionary` is not a subclass of a
  `Dictionary`; there is one class, comparing keys by reference as both do upstream.
  `IdentitySet` is a separate type, not a subclass of `Set`.
- Json: `JsonValue` is an enum, not a class hierarchy, so the methods of JsonArray
  and JsonObject check the variant. The current character is a UTF-16 code unit
  (`UInt16?`), not a one-character string. Parse errors are a checked error.
- Storage: unset slots hold one shared empty array instead of null, because
  MoonBit boxes an `Option` of this recursive type.
- CD: node colors are an enum, not strings. The insert fixup keeps `x.parent` and
  `x.parent.parent` in locals; the rotations return nothing.
- Havlak: block types are an enum, not strings. Simple getters and setters are
  plain field accesses. `BasicBlockEdge`'s constructor is a function.
- Errors upstream throws and never catches print to stderr and exit 1.
