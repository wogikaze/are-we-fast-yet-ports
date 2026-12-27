# Ports of Are We Fast Yet

[Are We Fast Yet](https://github.com/smarr/are-we-fast-yet) of Stefan Marr compares
compilers by programs that do the same work in the same way in each language. Here are
12 of its 14 benchmarks in four languages that the original does not have, translated by
Claude from the JavaScript of commit `18be356`. DeltaBlue and Richards are not here,
since no open license for them was found.

| Folder | Built with |
| --- | --- |
| [rust](rust/README.md) | rustc 1.90.0 |
| [go](go/README.md) | Go 1.27.5 |
| [zig](zig/README.md) | Zig 0.17.1 |
| [moonbit](moonbit/README.md) | moon 0.1.20261218 |

`sh FOLDER/build.sh` makes `FOLDER/harness`, which takes the same arguments as the
harnesses of the original and prints the same lines:

```sh
sh rust/build.sh
rust/harness Sieve 1 3000
```

The build also writes the compiler and its flags to `FOLDER/version`.

The harness checks each answer as the original does and ends with 1 at a wrong one. The
README of each folder lists the flags and where the port differs from the original.

The notices of the originals are in [LICENSE.txt](LICENSE.txt).
