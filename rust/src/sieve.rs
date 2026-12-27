use crate::benchmark::Benchmark;

pub struct Sieve;

fn sieve(flags: &mut [bool], size: usize) -> i32 {
    let mut prime_count = 0;

    for i in 2..=size {
        if flags[i - 1] {
            prime_count += 1;
            let mut k = i + i;
            while k <= size {
                flags[k - 1] = false;
                k += i;
            }
        }
    }
    prime_count
}

impl Benchmark for Sieve {
    type Output = i32;

    fn benchmark(&mut self) -> i32 {
        let mut flags = [true; 5000];
        sieve(&mut flags, 5000)
    }

    fn verify_result(&self, result: i32) -> bool {
        669 == result
    }
}
