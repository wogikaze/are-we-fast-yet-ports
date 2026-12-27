const std = @import("std");
const Io = std.Io;
const fatal = std.process.fatal;
const Benchmark = @import("benchmark.zig");

const benchmarks = .{
    .Bounce = @import("bounce.zig").Bounce,
    .CD = @import("cd.zig").CD,
    .Havlak = @import("havlak.zig").Havlak,
    .Json = @import("json.zig").Json,
    .List = @import("list.zig").List,
    .Mandelbrot = @import("mandelbrot.zig").Mandelbrot,
    .NBody = @import("nbody.zig").NBody,
    .Permute = @import("permute.zig").Permute,
    .Queens = @import("queens.zig").Queens,
    .Sieve = @import("sieve.zig").Sieve,
    .Storage = @import("storage.zig").Storage,
    .Towers = @import("towers.zig").Towers,
};

const usage =
    \\harness [benchmark] [num-iterations [inner-iter]]
    \\
    \\  benchmark      - benchmark class name
    \\  num-iterations - number of times to execute benchmark, default: 1
    \\  inner-iter     - number of times the benchmark is executed in an inner loop,
    \\                   which is measured in total, default: 1
    \\
;

const Run = struct {
    io: Io,
    name: []const u8,
    num_iterations: i32 = 1,
    inner_iterations: i32 = 1,
    total: i64 = 0,

    fn print(self: *const Run, comptime fmt: []const u8, args: anytype) !void {
        var buffer: [256]u8 = undefined;
        try Io.File.stdout().writeStreamingAll(self.io, try std.fmt.bufPrint(&buffer, fmt, args));
    }

    fn measure(self: *Run, bench: Benchmark) !void {
        const start: Io.Timestamp = .now(self.io, .awake);
        const ok = bench.innerBenchmarkLoop(self.inner_iterations);
        const run_time = start.untilNow(self.io, .awake).toMicroseconds();
        if (!ok) fatal("Benchmark failed with incorrect result", .{});

        try self.print("{s}: iterations=1 runtime: {d}us\n", .{ self.name, run_time });
        self.total += run_time;
    }

    fn runBenchmark(self: *Run, bench: Benchmark) !void {
        try self.print("Starting {s} benchmark ...\n", .{self.name});
        var i: i32 = 0;
        while (i < self.num_iterations) : (i += 1) try self.measure(bench);

        const average = if (self.num_iterations > 0) @divTrunc(self.total, self.num_iterations) else 0;
        try self.print(
            "{s}: iterations={d} average: {d}us total: {d}us\n\n\n",
            .{ self.name, self.num_iterations, average, self.total },
        );
        try self.print("Total Runtime: {d}us\n", .{self.total});
    }
};

fn parseCount(arg: []const u8) i32 {
    return std.fmt.parseInt(i32, arg, 10) catch fatal("not a number: {s}", .{arg});
}

pub fn main(init: std.process.Init) !void {
    var args = init.minimal.args.iterate();
    _ = args.skip();

    var run: Run = .{
        .io = init.io,
        .name = args.next() orelse {
            try Io.File.stdout().writeStreamingAll(init.io, usage);
            std.process.exit(1);
        },
    };
    if (args.next()) |arg| run.num_iterations = parseCount(arg);
    if (args.next()) |arg| run.inner_iterations = parseCount(arg);

    inline for (comptime std.meta.fieldNames(@TypeOf(benchmarks))) |name| {
        if (std.mem.eql(u8, name, run.name)) {
            var instance: @field(benchmarks, name) = .init();
            return run.runBenchmark(.from(&instance));
        }
    }
    fatal("unknown benchmark {s}", .{run.name});
}
