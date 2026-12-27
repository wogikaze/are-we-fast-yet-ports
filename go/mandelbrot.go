package main

import "fmt"

type Mandelbrot struct{}

func (*Mandelbrot) verifyResult(result, innerIterations int) bool {
	switch innerIterations {
	case 1:
		return result == 128
	case 30:
		return result == 13243
	case 50:
		return result == 37233
	case 80:
		return result == 84972
	case 130:
		return result == 232154
	case 220:
		return result == 639352
	case 370:
		return result == 1785368
	case 500:
		return result == 3233055
	case 600:
		return result == 4605659
	case 750:
		return result == 7201862
	case 1000:
		return result == 12761391
	case 1700:
		return result == 36933170
	case 2800:
		return result == 99817673
	}

	fmt.Printf("No verification result for %d found\n", innerIterations)
	fmt.Printf("Result is %d\n", result)
	return false
}

func (*Mandelbrot) mandelbrot(size int) int {
	sum := 0
	byteAcc := 0
	bitNum := 0

	y := 0

	for y < size {
		ci := (2.0*float64(y))/float64(size) - 1.0
		x := 0

		for x < size {
			zrzr := 0.0
			zi := 0.0
			zizi := 0.0
			cr := (2.0*float64(x))/float64(size) - 1.5

			z := 0
			notDone := true
			escape := 0
			for notDone && z < 50 {
				zr := zrzr - zizi + cr
				zi = 2.0*zr*zi + ci

				// preserve recalculation
				zrzr = zr * zr
				zizi = zi * zi

				if zrzr+zizi > 4.0 {
					notDone = false
					escape = 1
				}
				z++
			}

			byteAcc = (byteAcc << 1) + escape
			bitNum++

			// Code is very similar for these cases, but using separate blocks
			// ensures we skip the shifting when it's unnecessary, which is most cases.
			if bitNum == 8 {
				sum += byteAcc
				byteAcc = 0
				bitNum = 0
			} else if x == size-1 {
				byteAcc <<= 8 - bitNum
				sum += byteAcc
				byteAcc = 0
				bitNum = 0
			}
			x++
		}
		y++
	}
	return sum
}

func (m *Mandelbrot) innerBenchmarkLoop(innerIterations int) bool {
	return m.verifyResult(m.mandelbrot(innerIterations), innerIterations)
}
