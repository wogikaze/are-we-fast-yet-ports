//! The benchmark interface, upstream's abstract class Benchmark.
const Benchmark = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    /// Runs `benchmark` once and verifies its result.
    run_once: *const fn (*anyopaque) bool = undefined,
    inner_benchmark_loop: *const fn (Benchmark, i32) bool = defaultLoop,
};

pub fn innerBenchmarkLoop(self: Benchmark, inner_iterations: i32) bool {
    return self.vtable.inner_benchmark_loop(self, inner_iterations);
}

fn defaultLoop(self: Benchmark, inner_iterations: i32) bool {
    var i: i32 = 0;
    while (i < inner_iterations) : (i += 1) {
        if (!self.vtable.run_once(self.ptr)) return false;
    }
    return true;
}

/// Wraps a pointer to a type that has either its own `innerBenchmarkLoop`, or
/// `benchmark` and `verifyResult`.
pub fn from(instance: anytype) Benchmark {
    const T = @TypeOf(instance.*);
    const gen = struct {
        fn runOnce(ptr: *anyopaque) bool {
            const self: *T = @ptrCast(@alignCast(ptr));
            return self.verifyResult(self.benchmark());
        }
        fn loop(b: Benchmark, inner_iterations: i32) bool {
            const self: *T = @ptrCast(@alignCast(b.ptr));
            return self.innerBenchmarkLoop(inner_iterations);
        }
        const vtable: VTable = if (@hasDecl(T, "innerBenchmarkLoop"))
            .{ .inner_benchmark_loop = loop }
        else
            .{ .run_once = runOnce };
    };
    return .{ .ptr = instance, .vtable = &gen.vtable };
}
