use std::time::Instant;

use crate::benchmark::Benchmark;
use crate::bounce::Bounce;
use crate::cd::CD;
use crate::havlak::Havlak;
use crate::json::Json;
use crate::list::List;
use crate::mandelbrot::Mandelbrot;
use crate::nbody::NBody;
use crate::permute::Permute;
use crate::queens::Queens;
use crate::sieve::Sieve;
use crate::storage::Storage;
use crate::towers::Towers;

struct Run<'a> {
    name: &'a str,
    num_iterations: i32,
    inner_iterations: i32,
    total: u128,
}

pub fn run_by_name(name: &str, num_iterations: i32, inner_iterations: i32) -> Result<(), String> {
    let run = Run {
        name,
        num_iterations,
        inner_iterations,
        total: 0,
    };
    match name {
        "Bounce" => run.run_benchmark(Bounce),
        "CD" => run.run_benchmark(CD),
        "Havlak" => run.run_benchmark(Havlak),
        "Json" => run.run_benchmark(Json),
        "List" => run.run_benchmark(List::new()),
        "Mandelbrot" => run.run_benchmark(Mandelbrot),
        "NBody" => run.run_benchmark(NBody),
        "Permute" => run.run_benchmark(Permute::new()),
        "Queens" => run.run_benchmark(Queens::new()),
        "Sieve" => run.run_benchmark(Sieve),
        "Storage" => run.run_benchmark(Storage::new()),
        "Towers" => run.run_benchmark(Towers::new()),
        _ => Err(format!("Benchmark not recognized: {name}")),
    }
}

impl Run<'_> {
    fn run_benchmark<B: Benchmark>(mut self, mut bench: B) -> Result<(), String> {
        println!("Starting {} benchmark ...", self.name);
        for _ in 0..self.num_iterations {
            self.measure(&mut bench)?;
        }
        self.report_benchmark();
        println!();
        println!("Total Runtime: {}us", self.total);
        Ok(())
    }

    fn measure<B: Benchmark>(&mut self, bench: &mut B) -> Result<(), String> {
        let start_time = Instant::now();
        let correct = bench.inner_benchmark_loop(self.inner_iterations);
        let run_time = start_time.elapsed().as_micros();
        if !correct {
            return Err("Benchmark failed with incorrect result".to_string());
        }

        println!("{}: iterations=1 runtime: {}us", self.name, run_time);
        self.total += run_time;
        Ok(())
    }

    fn report_benchmark(&self) {
        let average = self.total / self.num_iterations.max(1) as u128;
        println!(
            "{}: iterations={} average: {}us total: {}us\n",
            self.name, self.num_iterations, average, self.total
        );
    }
}
