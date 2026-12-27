package main

type Sieve struct{}

func (*Sieve) sieve(flags []bool, size int) int {
	primeCount := 0

	for i := 2; i <= size; i++ {
		if flags[i-1] {
			primeCount++
			k := i + i
			for k <= size {
				flags[k-1] = false
				k += i
			}
		}
	}
	return primeCount
}

func (s *Sieve) benchmark() any {
	flags := newFilled(5000, true)
	return s.sieve(flags, 5000)
}

func (*Sieve) verifyResult(result any) bool {
	return result.(int) == 669
}
