const std = @import("std");

pub const Mandelbrot = struct {
    pub fn init() Mandelbrot {
        return .{};
    }

    pub fn innerBenchmarkLoop(_: *Mandelbrot, inner_iterations: i32) bool {
        return verifyResult(mandelbrot(inner_iterations), inner_iterations);
    }

    fn verifyResult(result: i32, inner_iterations: i32) bool {
        return result == @as(i32, switch (inner_iterations) {
            1 => 128,
            30 => 13243,
            50 => 37233,
            80 => 84972,
            130 => 232154,
            220 => 639352,
            370 => 1785368,
            500 => 3233055,
            600 => 4605659,
            750 => 7201862,
            1000 => 12761391,
            1700 => 36933170,
            2800 => 99817673,
            else => {
                std.log.err("No verification result for {d} found", .{inner_iterations});
                std.log.err("Result is: {d}", .{result});
                return false;
            },
        });
    }

    fn mandelbrot(size: i32) i32 {
        const size_f: f64 = @floatFromInt(size);
        var sum: i32 = 0;
        var byte_acc: i32 = 0;
        var bit_num: u5 = 0;

        var y: i32 = 0;
        while (y < size) : (y += 1) {
            const ci = (2.0 * @as(f64, @floatFromInt(y))) / size_f - 1.0;

            var x: i32 = 0;
            while (x < size) : (x += 1) {
                var zrzr: f64 = 0.0;
                var zi: f64 = 0.0;
                var zizi: f64 = 0.0;
                const cr = (2.0 * @as(f64, @floatFromInt(x))) / size_f - 1.5;

                var z: i32 = 0;
                var not_done = true;
                var escape: i32 = 0;
                while (not_done and z < 50) {
                    const zr = zrzr - zizi + cr;
                    zi = 2.0 * zr * zi + ci;

                    // preserve recalculation
                    zrzr = zr * zr;
                    zizi = zi * zi;

                    if (zrzr + zizi > 4.0) {
                        not_done = false;
                        escape = 1;
                    }
                    z += 1;
                }

                byte_acc = (byte_acc << 1) + escape;
                bit_num += 1;

                // Code is very similar for these cases, but using separate blocks
                // ensures we skip the shifting when it's unnecessary, which is most cases.
                if (bit_num == 8) {
                    sum += byte_acc;
                    byte_acc = 0;
                    bit_num = 0;
                } else if (x == size - 1) {
                    byte_acc <<= 8 - bit_num;
                    sum += byte_acc;
                    byte_acc = 0;
                    bit_num = 0;
                }
            }
        }
        return sum;
    }
};
