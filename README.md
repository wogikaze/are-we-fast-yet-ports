# Ports of Are We Fast Yet

[Are We Fast Yet](https://github.com/smarr/are-we-fast-yet) of Stefan Marr compares
compilers by programs that do the same work in the same way in each language. Here are
ports to languages that the original does not have, translated by Claude from the
JavaScript of commit `18be356`.

- [moonbit](moonbit/README.md): 12 of the 14 benchmarks. DeltaBlue and Richards are not
  here, since no open license for them was found.

`sh moonbit/build.sh` makes `moonbit/harness`, which takes the same arguments as the
harnesses of the original and prints the same lines:

```sh
moonbit/harness Sieve 1 3000
```

It checks each answer as the original does and ends with 1 at a wrong one.

The notices of the originals are in [LICENSE.txt](LICENSE.txt).
