use std::f64::consts::PI;

use crate::benchmark::Benchmark;

const SOLAR_MASS: f64 = 4.0 * PI * PI;
const DAYS_PER_YEAR: f64 = 365.24;

struct Body {
    x: f64,
    y: f64,
    z: f64,
    vx: f64,
    vy: f64,
    vz: f64,
    mass: f64,
}

impl Body {
    fn new(x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64, mass: f64) -> Self {
        Body {
            x,
            y,
            z,
            vx: vx * DAYS_PER_YEAR,
            vy: vy * DAYS_PER_YEAR,
            vz: vz * DAYS_PER_YEAR,
            mass: mass * SOLAR_MASS,
        }
    }

    fn offset_momentum(&mut self, px: f64, py: f64, pz: f64) {
        self.vx = -(px / SOLAR_MASS);
        self.vy = -(py / SOLAR_MASS);
        self.vz = -(pz / SOLAR_MASS);
    }

    fn jupiter() -> Self {
        Body::new(
            4.8414314424647209,
            -1.16032004402742839,
            -1.03622044471123109e-1,
            1.66007664274403694e-3,
            7.69901118419740425e-3,
            -6.90460016972063023e-5,
            9.54791938424326609e-4,
        )
    }

    fn saturn() -> Self {
        Body::new(
            8.34336671824457987,
            4.12479856412430479,
            -4.03523417114321381e-1,
            -2.76742510726862411e-3,
            4.99852801234917238e-3,
            2.30417297573763929e-5,
            2.85885980666130812e-4,
        )
    }

    fn uranus() -> Self {
        Body::new(
            1.2894369562139131e1,
            -1.51111514016986312e1,
            -2.23307578892655734e-1,
            2.96460137564761618e-3,
            2.3784717395948095e-3,
            -2.96589568540237556e-5,
            4.36624404335156298e-5,
        )
    }

    fn neptune() -> Self {
        Body::new(
            1.53796971148509165e1,
            -2.59193146099879641e1,
            1.79258772950371181e-1,
            2.68067772490389322e-3,
            1.62824170038242295e-3,
            -9.5159225451971587e-5,
            5.15138902046611451e-5,
        )
    }

    fn sun() -> Self {
        Body::new(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0)
    }
}

struct NBodySystem {
    bodies: [Body; 5],
}

impl NBodySystem {
    fn new() -> Self {
        NBodySystem {
            bodies: Self::create_bodies(),
        }
    }

    fn create_bodies() -> [Body; 5] {
        let mut bodies = [
            Body::sun(),
            Body::jupiter(),
            Body::saturn(),
            Body::uranus(),
            Body::neptune(),
        ];

        let mut px = 0.0;
        let mut py = 0.0;
        let mut pz = 0.0;

        for b in &bodies {
            px += b.vx * b.mass;
            py += b.vy * b.mass;
            pz += b.vz * b.mass;
        }

        bodies[0].offset_momentum(px, py, pz);

        bodies
    }

    fn advance(&mut self, dt: f64) {
        for i in 0..self.bodies.len() {
            let (head, tail) = self.bodies.split_at_mut(i + 1);
            let i_body = &mut head[i];

            for j_body in tail {
                let dx = i_body.x - j_body.x;
                let dy = i_body.y - j_body.y;
                let dz = i_body.z - j_body.z;

                let d_squared = dx * dx + dy * dy + dz * dz;
                let distance = d_squared.sqrt();
                let mag = dt / (d_squared * distance);

                i_body.vx -= dx * j_body.mass * mag;
                i_body.vy -= dy * j_body.mass * mag;
                i_body.vz -= dz * j_body.mass * mag;

                j_body.vx += dx * i_body.mass * mag;
                j_body.vy += dy * i_body.mass * mag;
                j_body.vz += dz * i_body.mass * mag;
            }
        }

        for body in &mut self.bodies {
            body.x += dt * body.vx;
            body.y += dt * body.vy;
            body.z += dt * body.vz;
        }
    }

    fn energy(&self) -> f64 {
        let mut e = 0.0;

        for (i, i_body) in self.bodies.iter().enumerate() {
            e += 0.5
                * i_body.mass
                * (i_body.vx * i_body.vx + i_body.vy * i_body.vy + i_body.vz * i_body.vz);

            for j_body in &self.bodies[i + 1..] {
                let dx = i_body.x - j_body.x;
                let dy = i_body.y - j_body.y;
                let dz = i_body.z - j_body.z;

                let distance = (dx * dx + dy * dy + dz * dz).sqrt();
                e -= (i_body.mass * j_body.mass) / distance;
            }
        }
        e
    }
}

fn verify(result: f64, inner_iterations: i32) -> bool {
    let expected = match inner_iterations {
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
        _ => {
            eprintln!("No verification result for {inner_iterations} found");
            eprintln!("Result is: {result}");
            return false;
        }
    };
    result == expected
}

pub struct NBody;

impl Benchmark for NBody {
    type Output = f64;

    fn inner_benchmark_loop(&mut self, inner_iterations: i32) -> bool {
        let mut system = NBodySystem::new();
        for _ in 0..inner_iterations {
            system.advance(0.01);
        }

        verify(system.energy(), inner_iterations)
    }
}
