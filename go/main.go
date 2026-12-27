// Command harness runs one benchmark of the Are We Fast Yet suite.
package main

import (
	"fmt"
	"os"
	"strconv"
	"time"
)

// Benchmark is what the harness times. It returns false on a wrong result.
type Benchmark interface {
	innerBenchmarkLoop(innerIterations int) bool
}

// simpleBenchmark is a benchmark that uses the default inner loop.
type simpleBenchmark interface {
	benchmark() any
	verifyResult(result any) bool
}

// defaultLoop gives a simpleBenchmark the inner loop of upstream's Benchmark class.
type defaultLoop struct {
	simpleBenchmark
}

func (b defaultLoop) innerBenchmarkLoop(innerIterations int) bool {
	for i := 0; i < innerIterations; i++ {
		if !b.verifyResult(b.benchmark()) {
			return false
		}
	}
	return true
}

func newBenchmark(name string) Benchmark {
	switch name {
	case "Bounce":
		return defaultLoop{&Bounce{}}
	case "CD":
		return &CD{}
	case "Havlak":
		return &Havlak{}
	case "Json":
		return defaultLoop{&Json{}}
	case "List":
		return defaultLoop{&List{}}
	case "Mandelbrot":
		return &Mandelbrot{}
	case "NBody":
		return &NBody{}
	case "Permute":
		return defaultLoop{&Permute{}}
	case "Queens":
		return defaultLoop{&Queens{}}
	case "Sieve":
		return defaultLoop{&Sieve{}}
	case "Storage":
		return defaultLoop{&Storage{}}
	case "Towers":
		return defaultLoop{&Towers{}}
	}
	panic("No benchmark found with the name: " + name)
}

// Run holds the settings and the running total of one harness call.
type Run struct {
	name            string
	benchmarkSuite  Benchmark
	numIterations   int
	innerIterations int
	total           int64
}

func (r *Run) measure() {
	startTime := time.Now()
	ok := r.benchmarkSuite.innerBenchmarkLoop(r.innerIterations)
	runTime := time.Since(startTime).Microseconds()
	if !ok {
		panic("Benchmark failed with incorrect result")
	}

	fmt.Printf("%s: iterations=1 runtime: %dus\n", r.name, runTime)
	r.total += runTime
}

func (r *Run) runBenchmark() {
	fmt.Printf("Starting %s benchmark ...\n", r.name)
	for i := 0; i < r.numIterations; i++ {
		r.measure()
	}
	fmt.Printf("%s: iterations=%d average: %dus total: %dus\n\n\n",
		r.name, r.numIterations, r.total/int64(r.numIterations), r.total)
}

func positiveArg(idx int) int {
	if len(os.Args) <= idx {
		return 1
	}
	n, err := strconv.Atoi(os.Args[idx])
	if err != nil || n < 1 {
		panic("not a positive integer: " + os.Args[idx])
	}
	return n
}

func main() {
	// Upstream throws on any failure. Here that is a panic, reported with exit status 1.
	defer func() {
		if err := recover(); err != nil {
			fmt.Fprintln(os.Stderr, "error:", err)
			os.Exit(1)
		}
	}()

	if len(os.Args) < 2 {
		panic("usage: harness benchmark [num-iterations [inner-iter]]")
	}
	run := &Run{
		name:            os.Args[1],
		benchmarkSuite:  newBenchmark(os.Args[1]),
		numIterations:   positiveArg(2),
		innerIterations: positiveArg(3),
	}
	run.runBenchmark()
	fmt.Printf("Total Runtime: %dus\n", run.total)
}
