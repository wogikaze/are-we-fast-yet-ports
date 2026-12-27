# Are We Fast Yet in Go

A port of 12 benchmarks of https://github.com/smarr/are-we-fast-yet (commit 18be356),
translated from the JavaScript version, with types as in the Java version: Bounce, CD,
Havlak, Json, List, Mandelbrot, NBody, Permute, Queens, Sieve, Storage, Towers.

- Compiler: go1.27.5 linux/amd64
- Build: `GOTOOLCHAIN=local GOPROXY=off go build -trimpath -o harness .` (`./build.sh`),
  default flags otherwise. No FMA is emitted for amd64 at the default GOAMD64=v1.
- Memory: objects are pointers and the garbage collector frees them, with default GOGC and
  GOMAXPROCS. The collector is concurrent, so it can use other cores during a run.
  Escape analysis may place some objects on the stack.

## Differences from upstream

- `new Array(n)` is `make([]T, n)`, never appended to. Integers are `int` (64 bit).
- A failure is a panic. `main` reports it on stderr and exits with status 1.
- The default inner loop is a wrapper around a benchmark instead of a base class.
- The som collections are generic. Where upstream returns null they return the zero value.
  `IdentitySet` and `IdentityDictionary` embed `Set` and `Dictionary` without overriding
  the comparison, because Go's `==` on pointers is already identity.
- `Vector.sort` is left out. None of these benchmarks calls it.
- CD: colors are an enum. `math.Sin` and `math.Cos` are Go's own, so the last bit may
  differ from JavaScript.
- Havlak: node types are an enum. Trivial getters and setters are plain field accesses.
- Json: the text is embedded from `rap.json`. The current character is a one-character
  string as upstream, but the end of the text is `""` instead of null. Substrings share
  the input's memory.
- NBody: `pi` and `solarMass` are variables, because Go evaluates constants exactly and
  upstream rounds each product to a double.
- Storage: a tree is `type Tree []Tree`. An entry is a 24-byte slice header, where Java
  has a reference.
- The text printed for an unknown inner iteration count has no colon.
