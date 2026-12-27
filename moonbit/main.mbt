// This code is derived from the SOM benchmarks, see AUTHORS.md file.
//
// Copyright (c) 2015-2022 Stefan Marr <git@stefan-marr.de>
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the 'Software'), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED 'AS IS', WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.

///|
/// `run_once` is upstream's `verifyResult(benchmark())`; the result types differ
/// between benchmarks, so the pair is one method.
trait Benchmark {
  fn inner_benchmark_loop(Self, Int32) -> Bool = _
  fn run_once(Self) -> Bool = _
}

///|
impl Benchmark with fn inner_benchmark_loop(self, inner_iterations) {
  for i = 0; i < inner_iterations; i = i + 1 {
    if !self.run_once() {
      return false
    }
  }
  true
}

///|
impl Benchmark with fn run_once(_self) {
  fail_with("subclass responsibility")
}

///|
/// Upstream's `throw new Error(..)`: nothing ever catches those.
fn[T] fail_with(message : String) -> T {
  eprintln(message)
  @env.exit(1)
}

///|
fn new_instance(name : String) -> &Benchmark {
  match name {
    "Bounce" => Bounce::Bounce() as &Benchmark
    "CD" => CD::CD() as &Benchmark
    "Havlak" => Havlak::Havlak() as &Benchmark
    "Json" => Json::Json() as &Benchmark
    "List" => List::List() as &Benchmark
    "Mandelbrot" => Mandelbrot::Mandelbrot() as &Benchmark
    "NBody" => NBody::NBody() as &Benchmark
    "Permute" => Permute::Permute() as &Benchmark
    "Queens" => Queens::Queens() as &Benchmark
    "Sieve" => Sieve::Sieve() as &Benchmark
    "Storage" => Storage::Storage() as &Benchmark
    "Towers" => Towers::Towers() as &Benchmark
    _ => fail_with("Unknown benchmark \{name}")
  }
}

///|
fn measure(
  name : String,
  bench : &Benchmark,
  inner_iterations : Int32,
) -> Int64 {
  let start = @bench.monotonic_clock_start()
  let ok = bench.inner_benchmark_loop(inner_iterations)
  let run_time = @bench.monotonic_clock_end(start).to_int64()
  if !ok {
    fail_with("Benchmark failed with incorrect result")
  }
  println("\{name}: iterations=1 runtime: \{run_time}us")
  run_time
}

///|
fn int_argument(args : Array[String], idx : Int32) -> Int32 {
  if idx >= args.length() {
    return 1
  }
  @string.parse_int(args[idx]) catch {
    _ => fail_with("Not a number \{args[idx]}")
  }
}

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    println("harness [benchmark] [num-iterations [inner-iter]]")
    @env.exit(1)
  }
  let name = args[1]
  let num_iterations = int_argument(args, 2)
  let inner_iterations = int_argument(args, 3)
  let bench = new_instance(name)
  println("Starting \{name} benchmark ...")
  let mut total = 0L
  for i = 0; i < num_iterations; i = i + 1 {
    total += measure(name, bench, inner_iterations)
  }
  let average = (total.to_double() / num_iterations.to_double())
    .round()
    .to_int64()
  println(
    "\{name}: iterations=\{num_iterations} average: \{average}us total: \{total}us\n",
  )
  println("")
  println("Total Runtime: \{total}us")
}
