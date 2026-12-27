const std = @import("std");

const pi = 3.141592653589793;
const solar_mass: f64 = @as(f64, 4 * @as(f64, pi)) * @as(f64, pi);
const days_per_year: f64 = 365.24;

const Body = struct {
    x: f64,
    y: f64,
    z: f64,
    vx: f64,
    vy: f64,
    vz: f64,
    mass: f64,

    fn init(x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64, mass: f64) Body {
        return .{
            .x = x,
            .y = y,
            .z = z,
            .vx = vx * days_per_year,
            .vy = vy * days_per_year,
            .vz = vz * days_per_year,
            .mass = mass * solar_mass,
        };
    }

    fn offsetMomentum(self: *Body, px: f64, py: f64, pz: f64) void {
        self.vx = -(px / solar_mass);
        self.vy = -(py / solar_mass);
        self.vz = -(pz / solar_mass);
    }

    fn jupiter() Body {
        return .init(
            4.8414314424647209,
            -1.16032004402742839,
            -1.03622044471123109e-1,
            1.66007664274403694e-3,
            7.69901118419740425e-3,
            -6.90460016972063023e-5,
            9.54791938424326609e-4,
        );
    }

    fn saturn() Body {
        return .init(
            8.34336671824457987,
            4.12479856412430479,
            -4.03523417114321381e-1,
            -2.76742510726862411e-3,
            4.99852801234917238e-3,
            2.30417297573763929e-5,
            2.85885980666130812e-4,
        );
    }

    fn uranus() Body {
        return .init(
            1.2894369562139131e1,
            -1.51111514016986312e1,
            -2.23307578892655734e-1,
            2.96460137564761618e-3,
            2.3784717395948095e-3,
            -2.96589568540237556e-5,
            4.36624404335156298e-5,
        );
    }

    fn neptune() Body {
        return .init(
            1.53796971148509165e1,
            -2.59193146099879641e1,
            1.79258772950371181e-1,
            2.68067772490389322e-3,
            1.62824170038242295e-3,
            -9.5159225451971587e-5,
            5.15138902046611451e-5,
        );
    }

    fn sun() Body {
        return .init(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0);
    }
};

const NBodySystem = struct {
    bodies: [5]Body,

    fn init() NBodySystem {
        return .{ .bodies = createBodies() };
    }

    fn createBodies() [5]Body {
        var bodies: [5]Body = .{
            .sun(),
            .jupiter(),
            .saturn(),
            .uranus(),
            .neptune(),
        };

        var px: f64 = 0.0;
        var py: f64 = 0.0;
        var pz: f64 = 0.0;

        for (&bodies) |*b| {
            px += b.vx * b.mass;
            py += b.vy * b.mass;
            pz += b.vz * b.mass;
        }

        bodies[0].offsetMomentum(px, py, pz);
        return bodies;
    }

    fn advance(self: *NBodySystem, dt: f64) void {
        for (0..self.bodies.len) |i| {
            const i_body = &self.bodies[i];

            for (i + 1..self.bodies.len) |j| {
                const j_body = &self.bodies[j];
                const dx = i_body.x - j_body.x;
                const dy = i_body.y - j_body.y;
                const dz = i_body.z - j_body.z;

                const d_squared = dx * dx + dy * dy + dz * dz;
                const distance = @sqrt(d_squared);
                const mag = dt / (d_squared * distance);

                i_body.vx -= dx * j_body.mass * mag;
                i_body.vy -= dy * j_body.mass * mag;
                i_body.vz -= dz * j_body.mass * mag;

                j_body.vx += dx * i_body.mass * mag;
                j_body.vy += dy * i_body.mass * mag;
                j_body.vz += dz * i_body.mass * mag;
            }
        }

        for (&self.bodies) |*body| {
            body.x += dt * body.vx;
            body.y += dt * body.vy;
            body.z += dt * body.vz;
        }
    }

    fn energy(self: *const NBodySystem) f64 {
        var e: f64 = 0.0;

        for (0..self.bodies.len) |i| {
            const i_body = &self.bodies[i];
            e += 0.5 * i_body.mass *
                (i_body.vx * i_body.vx + i_body.vy * i_body.vy + i_body.vz * i_body.vz);

            for (i + 1..self.bodies.len) |j| {
                const j_body = &self.bodies[j];
                const dx = i_body.x - j_body.x;
                const dy = i_body.y - j_body.y;
                const dz = i_body.z - j_body.z;

                const distance = @sqrt(dx * dx + dy * dy + dz * dz);
                e -= (i_body.mass * j_body.mass) / distance;
            }
        }
        return e;
    }
};

pub const NBody = struct {
    pub fn init() NBody {
        return .{};
    }

    pub fn innerBenchmarkLoop(_: *NBody, inner_iterations: i32) bool {
        var system: NBodySystem = .init();
        var i: i32 = 0;
        while (i < inner_iterations) : (i += 1) system.advance(0.01);
        return verifyResult(system.energy(), inner_iterations);
    }

    fn verifyResult(result: f64, inner_iterations: i32) bool {
        return result == @as(f64, switch (inner_iterations) {
            1 => -0.16907495402506745,
            1000 => -0.169087605234606,
            2500 => -0.16904494640912998,
            6000 => -0.16906451438666262,
            15000 => -0.169057006678299,
            40000 => -0.16905240492390325,
            100000 => -0.16907985939165887,
            250000 => -0.1690859889909308,
            600000 => -0.16909732952327347,
            1500000 => -0.1690571525383204,
            4000000 => -0.1690492626284344,
            10000000 => -0.1690778416543499,
            16000000 => -0.1690175726653723,
            else => {
                std.log.err("No verification result for {d} found", .{inner_iterations});
                std.log.err("Result is: {d}", .{result});
                return false;
            },
        });
    }
};
