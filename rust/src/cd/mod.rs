mod red_black_tree;

use std::cmp::Ordering;

use crate::benchmark::Benchmark;
use crate::som::Vector;
use red_black_tree::{Key, RedBlackTree};

#[derive(Clone, Copy)]
struct Vector2D {
    x: f64,
    y: f64,
}

impl Vector2D {
    fn plus(self, other: Self) -> Self {
        Vector2D {
            x: self.x + other.x,
            y: self.y + other.y,
        }
    }

    fn minus(self, other: Self) -> Self {
        Vector2D {
            x: self.x - other.x,
            y: self.y - other.y,
        }
    }
}

fn compare_numbers(a: f64, b: f64) -> Ordering {
    if a == b {
        return Ordering::Equal;
    }
    if a < b {
        return Ordering::Less;
    }
    if a > b {
        return Ordering::Greater;
    }

    // We say that NaN is smaller than non-NaN.
    if !a.is_nan() {
        return Ordering::Greater;
    }
    Ordering::Less
}

impl Key for Vector2D {
    fn compare_to(self, other: Self) -> Ordering {
        let result = compare_numbers(self.x, other.x);
        if result != Ordering::Equal {
            return result;
        }
        compare_numbers(self.y, other.y)
    }
}

#[derive(Clone, Copy)]
struct Vector3D {
    x: f64,
    y: f64,
    z: f64,
}

impl Vector3D {
    fn new(x: f64, y: f64, z: f64) -> Self {
        Vector3D { x, y, z }
    }

    fn plus(self, other: Self) -> Self {
        Vector3D::new(self.x + other.x, self.y + other.y, self.z + other.z)
    }

    fn minus(self, other: Self) -> Self {
        Vector3D::new(self.x - other.x, self.y - other.y, self.z - other.z)
    }

    fn dot(self, other: Self) -> f64 {
        self.x * other.x + self.y * other.y + self.z * other.z
    }

    fn squared_magnitude(self) -> f64 {
        self.dot(self)
    }

    fn magnitude(self) -> f64 {
        self.squared_magnitude().sqrt()
    }

    fn times(self, amount: f64) -> Self {
        Vector3D::new(self.x * amount, self.y * amount, self.z * amount)
    }
}

#[derive(Clone, Copy)]
struct CallSign {
    value: i32,
}

impl Key for CallSign {
    fn compare_to(self, other: Self) -> Ordering {
        self.value.cmp(&other.value)
    }
}

#[allow(dead_code)] // only counted, as upstream
struct Collision {
    aircraft_a: CallSign,
    aircraft_b: CallSign,
    position: Vector3D,
}

const MIN_X: f64 = 0.0;
const MIN_Y: f64 = 0.0;
const MAX_X: f64 = 1000.0;
const MAX_Y: f64 = 1000.0;
const MIN_Z: f64 = 0.0;
const MAX_Z: f64 = 10.0;
const PROXIMITY_RADIUS: f64 = 1.0;
const GOOD_VOXEL_SIZE: f64 = PROXIMITY_RADIUS * 2.0;

fn is_in_voxel(voxel: Vector2D, motion: &Motion) -> bool {
    if voxel.x > MAX_X || voxel.x < MIN_X || voxel.y > MAX_Y || voxel.y < MIN_Y {
        return false;
    }

    let init = motion.pos_one;
    let fin = motion.pos_two;

    let v_s = GOOD_VOXEL_SIZE;
    let r = PROXIMITY_RADIUS / 2.0;

    let v_x = voxel.x;
    let x0 = init.x;
    let xv = fin.x - init.x;

    let v_y = voxel.y;
    let y0 = init.y;
    let yv = fin.y - init.y;

    let mut low_x = (v_x - r - x0) / xv;
    let mut high_x = (v_x + v_s + r - x0) / xv;

    if xv < 0.0 {
        std::mem::swap(&mut low_x, &mut high_x);
    }

    let mut low_y = (v_y - r - y0) / yv;
    let mut high_y = (v_y + v_s + r - y0) / yv;

    if yv < 0.0 {
        std::mem::swap(&mut low_y, &mut high_y);
    }

    ((xv == 0.0 && v_x <= x0 + r && x0 - r <= v_x + v_s) // no motion in x
        || (low_x <= 1.0 && 1.0 <= high_x)
        || (low_x <= 0.0 && 0.0 <= high_x)
        || (0.0 <= low_x && high_x <= 1.0))
        && ((yv == 0.0 && v_y <= y0 + r && y0 - r <= v_y + v_s) // no motion in y
            || (low_y <= 1.0 && 1.0 <= high_y)
            || (low_y <= 0.0 && 0.0 <= high_y)
            || (0.0 <= low_y && high_y <= 1.0))
        && (xv == 0.0
            || yv == 0.0 // no motion in x or y or both
            || (low_y <= high_x && high_x <= high_y)
            || (low_y <= low_x && low_x <= high_y)
            || (low_x <= low_y && high_y <= high_x))
}

type VoxelMap<'a> = RedBlackTree<Vector2D, Vector<&'a Motion>>;

fn put_into_map<'a>(voxel_map: &mut VoxelMap<'a>, voxel: Vector2D, motion: &'a Motion) {
    if let Some(vec) = voxel_map.get_mut(voxel) {
        vec.append(motion);
    } else {
        let mut vec = Vector::new();
        vec.append(motion);
        voxel_map.put(voxel, vec);
    }
}

const HORIZONTAL: Vector2D = Vector2D {
    x: GOOD_VOXEL_SIZE,
    y: 0.0,
};
const VERTICAL: Vector2D = Vector2D {
    x: 0.0,
    y: GOOD_VOXEL_SIZE,
};

fn recurse<'a>(
    voxel_map: &mut VoxelMap<'a>,
    seen: &mut RedBlackTree<Vector2D, bool>,
    next_voxel: Vector2D,
    motion: &'a Motion,
) {
    if !is_in_voxel(next_voxel, motion) {
        return;
    }
    if seen.put(next_voxel, true).is_some() {
        return;
    }

    put_into_map(voxel_map, next_voxel, motion);

    recurse(voxel_map, seen, next_voxel.minus(HORIZONTAL), motion);
    recurse(voxel_map, seen, next_voxel.plus(HORIZONTAL), motion);
    recurse(voxel_map, seen, next_voxel.minus(VERTICAL), motion);
    recurse(voxel_map, seen, next_voxel.plus(VERTICAL), motion);
    recurse(
        voxel_map,
        seen,
        next_voxel.minus(HORIZONTAL).minus(VERTICAL),
        motion,
    );
    recurse(
        voxel_map,
        seen,
        next_voxel.minus(HORIZONTAL).plus(VERTICAL),
        motion,
    );
    recurse(
        voxel_map,
        seen,
        next_voxel.plus(HORIZONTAL).minus(VERTICAL),
        motion,
    );
    recurse(
        voxel_map,
        seen,
        next_voxel.plus(HORIZONTAL).plus(VERTICAL),
        motion,
    );
}

fn voxel_hash(position: Vector3D) -> Vector2D {
    let x_div = (position.x / GOOD_VOXEL_SIZE) as i32;
    let y_div = (position.y / GOOD_VOXEL_SIZE) as i32;

    let mut result = Vector2D {
        x: GOOD_VOXEL_SIZE * f64::from(x_div),
        y: GOOD_VOXEL_SIZE * f64::from(y_div),
    };

    if position.x < 0.0 {
        result.x -= GOOD_VOXEL_SIZE;
    }

    if position.y < 0.0 {
        result.y -= GOOD_VOXEL_SIZE;
    }

    result
}

fn draw_motion_on_voxel_map<'a>(voxel_map: &mut VoxelMap<'a>, motion: &'a Motion) {
    let mut seen = RedBlackTree::new();
    recurse(voxel_map, &mut seen, voxel_hash(motion.pos_one), motion);
}

fn reduce_collision_set(motions: &Vector<Motion>) -> Vector<Vector<&Motion>> {
    let mut voxel_map = RedBlackTree::new();
    for i in 0..motions.size() {
        draw_motion_on_voxel_map(&mut voxel_map, motions.at(i).unwrap());
    }

    let mut result = Vector::new();
    voxel_map.for_each(|_, value| {
        if value.size() > 1 {
            result.append(std::mem::take(value));
        }
    });
    result
}

struct Motion {
    callsign: CallSign,
    pos_one: Vector3D,
    pos_two: Vector3D,
}

impl Motion {
    fn delta(&self) -> Vector3D {
        self.pos_two.minus(self.pos_one)
    }

    fn find_intersection(&self, other: &Motion) -> Option<Vector3D> {
        let init1 = self.pos_one;
        let init2 = other.pos_one;
        let vec1 = self.delta();
        let vec2 = other.delta();
        let radius = PROXIMITY_RADIUS;

        // this test is not geometrical 3-d intersection test, it takes the fact that the aircraft
        // move into account ; so it is more like a 4d test
        // (it assumes that both of the aircraft have a constant speed over the tested interval)

        // we thus have two points,
        // each of them moving on its line segment at constant speed ; we are looking
        // for times when the distance between these two points is smaller than r

        // vec1 is vector of aircraft 1
        // vec2 is vector of aircraft 2

        // a = (V2 - V1)^T * (V2 - V1)
        let a = vec2.minus(vec1).squared_magnitude();

        if a != 0.0 {
            // we are first looking for instances of time when the planes are exactly r from each
            // other. at least one plane is moving ; if the planes are moving in parallel,
            // they do not have constant speed

            // if the planes are moving in parallel, then
            //   if the faster starts behind the slower, we can have 2, 1, or 0 solutions
            //   if the faster plane starts in front of the slower, we can have 0 or 1 solutions

            // if the planes are not moving in parallel, then

            // point P1 = I1 + vV1
            // point P2 = I2 + vV2
            //   - looking for v, such that dist(P1,P2) = || P1 - P2 || = r

            // it follows that || P1 - P2 || = sqrt( < P1-P2, P1-P2 > )
            //   0 = -r^2 + < P1 - P2, P1 - P2 >
            //  from properties of dot product
            //   0 = -r^2 + <I1-I2,I1-I2> + v * 2<I1-I2, V1-V2> + v^2 *<V1-V2,V1-V2>
            //   so we calculate a, b, c - and solve the quadratic equation
            //   0 = c + bv + av^2

            // b = 2 * <I1-I2, V1-V2>
            let b = 2.0 * init1.minus(init2).dot(vec1.minus(vec2));

            // c = -r^2 + (I2 - I1)^T * (I2 - I1)
            let c = -radius * radius + init2.minus(init1).squared_magnitude();

            let discr = b * b - 4.0 * a * c;
            if discr < 0.0 {
                return None;
            }

            let v1 = (-b - discr.sqrt()) / (2.0 * a);
            let v2 = (-b + discr.sqrt()) / (2.0 * a);

            if v1 <= v2
                && ((v1 <= 1.0 && 1.0 <= v2)
                    || (v1 <= 0.0 && 0.0 <= v2)
                    || (0.0 <= v1 && v2 <= 1.0))
            {
                // Pick a good "time" at which to report the collision.
                let v = if v1 <= 0.0 {
                    // The collision started before this frame. Report it at the start of the frame.
                    0.0
                } else {
                    // The collision started during this frame. Report it at that moment.
                    v1
                };

                let result1 = init1.plus(vec1.times(v));
                let result2 = init2.plus(vec2.times(v));

                let result = result1.plus(result2).times(0.5);
                if result.x >= MIN_X
                    && result.x <= MAX_X
                    && result.y >= MIN_Y
                    && result.y <= MAX_Y
                    && result.z >= MIN_Z
                    && result.z <= MAX_Z
                {
                    return Some(result);
                }
            }

            return None;
        }

        // the planes have the same speeds and are moving in parallel (or they are not moving at all)
        // they  thus have the same distance all the time ; we calculate it from the initial point

        // dist = || i2 - i1 || = sqrt(  ( i2 - i1 )^T * ( i2 - i1 ) )
        let dist = init2.minus(init1).magnitude();
        if dist <= radius {
            return Some(init1.plus(init2).times(0.5));
        }

        None
    }
}

struct CollisionDetector {
    state: RedBlackTree<CallSign, Vector3D>,
}

impl CollisionDetector {
    fn new() -> Self {
        CollisionDetector {
            state: RedBlackTree::new(),
        }
    }

    fn handle_new_frame(&mut self, frame: &Vector<Aircraft>) -> Vector<Collision> {
        let mut motions = Vector::new();
        let mut seen = RedBlackTree::new();

        frame.for_each(|aircraft| {
            let old_position = self.state.put(aircraft.callsign, aircraft.position);
            let new_position = aircraft.position;
            seen.put(aircraft.callsign, true);

            motions.append(Motion {
                callsign: aircraft.callsign,
                // Treat newly introduced aircraft as if they were stationary.
                pos_one: old_position.unwrap_or(new_position),
                pos_two: new_position,
            });
        });

        // Remove aircraft that are no longer present.
        let mut to_remove = Vector::new();
        self.state.for_each(|callsign, _| {
            if seen.get(callsign).is_none() {
                to_remove.append(callsign);
            }
        });

        to_remove.for_each(|&callsign| {
            self.state.remove(callsign);
        });

        let all_reduced = reduce_collision_set(&motions);
        let mut collisions = Vector::new();

        all_reduced.for_each(|reduced| {
            for i in 0..reduced.size() {
                let motion1 = reduced.at(i).unwrap();
                for j in i + 1..reduced.size() {
                    let motion2 = reduced.at(j).unwrap();
                    if let Some(position) = motion1.find_intersection(motion2) {
                        collisions.append(Collision {
                            aircraft_a: motion1.callsign,
                            aircraft_b: motion2.callsign,
                            position,
                        });
                    }
                }
            }
        });

        collisions
    }
}

struct Aircraft {
    callsign: CallSign,
    position: Vector3D,
}

struct Simulator {
    aircraft: Vector<CallSign>,
}

impl Simulator {
    fn new(num_aircraft: i32) -> Self {
        let mut aircraft = Vector::new();
        for i in 0..num_aircraft {
            aircraft.append(CallSign { value: i });
        }
        Simulator { aircraft }
    }

    fn simulate(&self, time: f64) -> Vector<Aircraft> {
        let mut frame = Vector::new();
        for i in (0..self.aircraft.size()).step_by(2) {
            frame.append(Aircraft {
                callsign: *self.aircraft.at(i).unwrap(),
                position: Vector3D::new(time, time.cos() * 2.0 + (i * 3) as f64, 10.0),
            });
            frame.append(Aircraft {
                callsign: *self.aircraft.at(i + 1).unwrap(),
                position: Vector3D::new(time, time.sin() * 2.0 + (i * 3) as f64, 10.0),
            });
        }
        frame
    }
}

fn cd(num_aircrafts: i32) -> usize {
    let num_frames = 200;
    let simulator = Simulator::new(num_aircrafts);
    let mut detector = CollisionDetector::new();

    let mut actual_collisions = 0;
    for i in 0..num_frames {
        let time = f64::from(i) / 10.0;
        let collisions = detector.handle_new_frame(&simulator.simulate(time));
        actual_collisions += collisions.size();
    }
    actual_collisions
}

fn verify(actual_collisions: usize, num_aircrafts: i32) -> bool {
    let expected = match num_aircrafts {
        1000 => 14484,
        500 => 14484,
        250 => 10830,
        200 => 8655,
        100 => 4305,
        10 => 390,
        2 => 42,
        _ => {
            eprintln!("No verification result for {num_aircrafts} found");
            eprintln!("Result is: {actual_collisions}");
            return false;
        }
    };
    actual_collisions == expected
}

pub struct CD;

impl Benchmark for CD {
    type Output = usize;

    fn inner_benchmark_loop(&mut self, inner_iterations: i32) -> bool {
        verify(cd(inner_iterations), inner_iterations)
    }
}
