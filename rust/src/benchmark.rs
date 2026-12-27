pub trait Benchmark {
    type Output;

    fn benchmark(&mut self) -> Self::Output {
        unimplemented!("subclass responsibility")
    }

    fn verify_result(&self, _result: Self::Output) -> bool {
        unimplemented!("subclass responsibility")
    }

    fn inner_benchmark_loop(&mut self, inner_iterations: i32) -> bool {
        for _ in 0..inner_iterations {
            let result = self.benchmark();
            if !self.verify_result(result) {
                return false;
            }
        }
        true
    }
}
