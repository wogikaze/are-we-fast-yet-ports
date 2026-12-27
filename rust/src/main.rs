#![forbid(unsafe_code)]

mod arena;
mod benchmark;
mod bounce;
mod cd;
mod havlak;
mod json;
mod list;
mod mandelbrot;
mod nbody;
mod permute;
mod queens;
mod run;
mod sieve;
mod som;
mod storage;
mod towers;

use std::process::ExitCode;

fn print_usage() {
    println!("./harness benchmark [num-iterations [inner-iter]]");
    println!();
    println!("  benchmark      - benchmark class name");
    println!("  num-iterations - number of times to execute benchmark, default: 1");
    println!("  inner-iter     - number of times the benchmark is executed in an inner loop,");
    println!("                   which is measured in total, default: 1");
}

fn parse_count(arg: Option<&String>) -> Result<i32, String> {
    arg.map_or(Ok(1), |s| {
        s.parse().map_err(|e| format!("Invalid number '{s}': {e}"))
    })
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 2 {
        print_usage();
        return ExitCode::from(1);
    }

    // Upstream throws on failed checks inside the benchmarks. Here these are
    // panics, which report on stderr and are turned into exit code 1.
    let outcome = std::panic::catch_unwind(|| {
        let iterations = parse_count(args.get(2))?;
        let inner_iterations = parse_count(args.get(3))?;
        run::run_by_name(&args[1], iterations, inner_iterations)
    });

    match outcome {
        Ok(Ok(())) => ExitCode::SUCCESS,
        Ok(Err(message)) => {
            eprintln!("{message}");
            ExitCode::from(1)
        }
        Err(_) => ExitCode::from(1),
    }
}
