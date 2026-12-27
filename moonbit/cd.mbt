// Copyright (c) 2001-2010, Purdue University. All rights reserved.
// Copyright (C) 2015 Apple Inc. All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//  * Redistributions of source code must retain the above copyright
//    notice, this list of conditions and the following disclaimer.
//  * Redistributions in binary form must reproduce the above copyright
//    notice, this list of conditions and the following disclaimer in the
//    documentation and/or other materials provided with the distribution.
//  * Neither the name of the Purdue University nor the
//    names of its contributors may be used to endorse or promote products
//    derived from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER BE LIABLE FOR ANY
// DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
// ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
struct Vector2D {
  x : Double
  y : Double
}

///|
fn Vector2D::plus(self : Vector2D, other : Vector2D) -> Vector2D {
  { x: self.x + other.x, y: self.y + other.y, }
}

///|
fn Vector2D::minus(self : Vector2D, other : Vector2D) -> Vector2D {
  { x: self.x - other.x, y: self.y - other.y, }
}

///|
fn compare_numbers(a : Double, b : Double) -> Int32 {
  if a == b {
    return 0
  }
  if a < b {
    return -1
  }
  if a > b {
    return 1
  }
  // We say that NaN is smaller than non-NaN.
  if a == a {
    return 1
  }
  -1
}

///|
impl Comparable for Vector2D with fn compare_to(self, other) {
  let result = compare_numbers(self.x, other.x)
  if result != 0 {
    return result
  }
  compare_numbers(self.y, other.y)
}

///|
struct Vector3D {
  x : Double
  y : Double
  z : Double
}

///|
fn Vector3D::plus(self : Vector3D, other : Vector3D) -> Vector3D {
  { x: self.x + other.x, y: self.y + other.y, z: self.z + other.z, }
}

///|
fn Vector3D::minus(self : Vector3D, other : Vector3D) -> Vector3D {
  { x: self.x - other.x, y: self.y - other.y, z: self.z - other.z, }
}

///|
fn Vector3D::dot(self : Vector3D, other : Vector3D) -> Double {
  self.x * other.x + self.y * other.y + self.z * other.z
}

///|
fn Vector3D::squared_magnitude(self : Vector3D) -> Double {
  self.dot(self)
}

///|
fn Vector3D::magnitude(self : Vector3D) -> Double {
  self.squared_magnitude().sqrt()
}

///|
fn Vector3D::times(self : Vector3D, amount : Double) -> Vector3D {
  { x: self.x * amount, y: self.y * amount, z: self.z * amount, }
}

///|
struct CallSign {
  value : Int32
}

///|
impl Comparable for CallSign with fn compare_to(self, other) {
  if self.value == other.value {
    0
  } else if self.value < other.value {
    -1
  } else {
    1
  }
}

///|
#warnings("-unused_field")
struct Collision {
  aircraft_a : CallSign
  aircraft_b : CallSign
  position : Vector3D
}

///|
const MIN_X = 0.0

///|
const MIN_Y = 0.0

///|
const MAX_X = 1000.0

///|
const MAX_Y = 1000.0

///|
const MIN_Z = 0.0

///|
const MAX_Z = 10.0

///|
const PROXIMITY_RADIUS = 1.0

///|
const GOOD_VOXEL_SIZE = 2.0 // PROXIMITY_RADIUS * 2

///|
fn is_in_voxel(voxel : Vector2D, motion : Motion) -> Bool {
  if voxel.x > MAX_X || voxel.x < MIN_X || voxel.y > MAX_Y || voxel.y < MIN_Y {
    return false
  }
  let init = motion.pos_one
  let fin = motion.pos_two
  let v_s = GOOD_VOXEL_SIZE
  let r = PROXIMITY_RADIUS / 2.0
  let v_x = voxel.x
  let x0 = init.x
  let xv = fin.x - init.x
  let v_y = voxel.y
  let y0 = init.y
  let yv = fin.y - init.y
  let mut low_x = (v_x - r - x0) / xv
  let mut high_x = (v_x + v_s + r - x0) / xv
  if xv < 0.0 {
    let tmp = low_x
    low_x = high_x
    high_x = tmp
  }
  let mut low_y = (v_y - r - y0) / yv
  let mut high_y = (v_y + v_s + r - y0) / yv
  if yv < 0.0 {
    let tmp = low_y
    low_y = high_y
    high_y = tmp
  }
  // no motion in x
  (
    (xv == 0.0 && v_x <= x0 + r && x0 - r <= v_x + v_s) ||
    (low_x <= 1.0 && 1.0 <= high_x) ||
    (low_x <= 0.0 && 0.0 <= high_x) ||
    (0.0 <= low_x && high_x <= 1.0)
  ) &&
  // no motion in y
  (
    (yv == 0.0 && v_y <= y0 + r && y0 - r <= v_y + v_s) ||
    (low_y <= 1.0 && 1.0 <= high_y) ||
    (low_y <= 0.0 && 0.0 <= high_y) ||
    (0.0 <= low_y && high_y <= 1.0)
  ) &&
  // no motion in x or y or both
  (
    xv == 0.0 ||
    yv == 0.0 ||
    (low_y <= high_x && high_x <= high_y) ||
    (low_y <= low_x && low_x <= high_y) ||
    (low_x <= low_y && high_y <= high_x)
  )
}

///|
fn put_into_map(
  voxel_map : RedBlackTree[Vector2D, @som.Vector[Motion]],
  voxel : Vector2D,
  motion : Motion,
) -> Unit {
  let vec = match voxel_map.get(voxel) {
    Some(vec) => vec
    None => {
      let vec = @som.Vector()
      voxel_map.put(voxel, vec) |> ignore
      vec
    }
  }
  vec.append(motion)
}

///|
let horizontal : Vector2D = { x: GOOD_VOXEL_SIZE, y: 0.0, }

///|
let vertical : Vector2D = { x: 0.0, y: GOOD_VOXEL_SIZE, }

///|
fn recurse(
  voxel_map : RedBlackTree[Vector2D, @som.Vector[Motion]],
  seen : RedBlackTree[Vector2D, Bool],
  next_voxel : Vector2D,
  motion : Motion,
) -> Unit {
  if !is_in_voxel(next_voxel, motion) {
    return
  }
  if seen.put(next_voxel, true) is Some(true) {
    return
  }
  put_into_map(voxel_map, next_voxel, motion)
  recurse(voxel_map, seen, next_voxel.minus(horizontal), motion)
  recurse(voxel_map, seen, next_voxel.plus(horizontal), motion)
  recurse(voxel_map, seen, next_voxel.minus(vertical), motion)
  recurse(voxel_map, seen, next_voxel.plus(vertical), motion)
  recurse(voxel_map, seen, next_voxel.minus(horizontal).minus(vertical), motion)
  recurse(voxel_map, seen, next_voxel.minus(horizontal).plus(vertical), motion)
  recurse(voxel_map, seen, next_voxel.plus(horizontal).minus(vertical), motion)
  recurse(voxel_map, seen, next_voxel.plus(horizontal).plus(vertical), motion)
}

///|
fn voxel_hash(position : Vector3D) -> Vector2D {
  let x_div = (position.x / GOOD_VOXEL_SIZE).to_int()
  let y_div = (position.y / GOOD_VOXEL_SIZE).to_int()
  let mut x = GOOD_VOXEL_SIZE * x_div.to_double()
  let mut y = GOOD_VOXEL_SIZE * y_div.to_double()
  if position.x < 0.0 {
    x -= GOOD_VOXEL_SIZE
  }
  if position.y < 0.0 {
    y -= GOOD_VOXEL_SIZE
  }
  { x, y, }
}

///|
fn draw_motion_on_voxel_map(
  voxel_map : RedBlackTree[Vector2D, @som.Vector[Motion]],
  motion : Motion,
) -> Unit {
  let seen = RedBlackTree()
  recurse(voxel_map, seen, voxel_hash(motion.pos_one), motion)
}

///|
fn reduce_collision_set(
  motions : @som.Vector[Motion],
) -> @som.Vector[@som.Vector[Motion]] {
  let voxel_map = RedBlackTree()
  motions.for_each(motion => draw_motion_on_voxel_map(voxel_map, motion))
  let result = @som.Vector()
  voxel_map.for_each(e => if e.value.size() > 1 { result.append(e.value) })
  result
}

///|
struct Motion {
  callsign : CallSign
  pos_one : Vector3D
  pos_two : Vector3D
}

///|
fn Motion::delta(self : Motion) -> Vector3D {
  self.pos_two.minus(self.pos_one)
}

///|
fn Motion::find_intersection(self : Motion, other : Motion) -> Vector3D? {
  let init1 = self.pos_one
  let init2 = other.pos_one
  let vec1 = self.delta()
  let vec2 = other.delta()
  let radius = PROXIMITY_RADIUS

  // this test is not geometrical 3-d intersection test, it takes the fact that
  // the aircraft move into account; so it is more like a 4d test
  // (it assumes that both of the aircraft have a constant speed over the tested
  // interval)
  //
  // we thus have two points, each of them moving on its line segment at constant
  // speed; we are looking for times when the distance between these two points is
  // smaller than r
  //
  // vec1 is vector of aircraft 1
  // vec2 is vector of aircraft 2

  // a = (V2 - V1)^T * (V2 - V1)
  let a = vec2.minus(vec1).squared_magnitude()
  if a != 0.0 {
    // we are first looking for instances of time when the planes are exactly r
    // from each other; at least one plane is moving; with
    //   P1 = I1 + vV1, P2 = I2 + vV2, look for v such that || P1 - P2 || = r
    //   0 = -r^2 + <I1-I2,I1-I2> + v * 2<I1-I2, V1-V2> + v^2 *<V1-V2,V1-V2>
    // so we calculate a, b, c - and solve the quadratic equation
    //   0 = c + bv + av^2

    // b = 2 * <I1-I2, V1-V2>
    let b = 2.0 * init1.minus(init2).dot(vec1.minus(vec2))

    // c = -r^2 + (I2 - I1)^T * (I2 - I1)
    let c = -radius * radius + init2.minus(init1).squared_magnitude()
    let discr = b * b - 4.0 * a * c
    if discr < 0.0 {
      return None
    }
    let v1 = (-b - discr.sqrt()) / (2.0 * a)
    let v2 = (-b + discr.sqrt()) / (2.0 * a)
    if v1 <= v2 &&
      (
        (v1 <= 1.0 && 1.0 <= v2) ||
        (v1 <= 0.0 && 0.0 <= v2) ||
        (0.0 <= v1 && v2 <= 1.0)
      ) {
      // Pick a good "time" at which to report the collision.
      let v = if v1 <= 0.0 {
        // The collision started before this frame. Report it at the start of the
        // frame.
        0.0
      } else {
        // The collision started during this frame. Report it at that moment.
        v1
      }
      let result1 = init1.plus(vec1.times(v))
      let result2 = init2.plus(vec2.times(v))
      let result = result1.plus(result2).times(0.5)
      if result.x >= MIN_X &&
        result.x <= MAX_X &&
        result.y >= MIN_Y &&
        result.y <= MAX_Y &&
        result.z >= MIN_Z &&
        result.z <= MAX_Z {
        return Some(result)
      }
    }
    return None
  }

  // the planes have the same speeds and are moving in parallel (or they are not
  // moving at all); they thus have the same distance all the time; we calculate
  // it from the initial point

  // dist = || i2 - i1 || = sqrt(  ( i2 - i1 )^T * ( i2 - i1 ) )
  let dist = init2.minus(init1).magnitude()
  if dist <= radius {
    return Some(init1.plus(init2).times(0.5))
  }
  None
}

///|
struct CollisionDetector {
  state : RedBlackTree[CallSign, Vector3D]
}

///|
fn CollisionDetector::CollisionDetector() -> CollisionDetector {
  { state: RedBlackTree(), }
}

///|
fn CollisionDetector::handle_new_frame(
  self : CollisionDetector,
  frame : @som.Vector[Aircraft],
) -> @som.Vector[Collision] {
  let motions = @som.Vector()
  let seen : RedBlackTree[CallSign, Bool] = RedBlackTree()
  frame.for_each(aircraft => {
    let new_position = aircraft.position
    let old_position = match self.state.put(aircraft.callsign, new_position) {
      Some(old_position) => old_position
      // Treat newly introduced aircraft as if they were stationary.
      None => new_position
    }
    seen.put(aircraft.callsign, true) |> ignore
    motions.append({
      callsign: aircraft.callsign,
      pos_one: old_position,
      pos_two: new_position,
    })
  })

  // Remove aircraft that are no longer present.
  let to_remove = @som.Vector()
  self.state.for_each(e => {
    if !(seen.get(e.key) is Some(true)) {
      to_remove.append(e.key)
    }
  })
  to_remove.for_each(e => self.state.remove(e) |> ignore)
  let all_reduced = reduce_collision_set(motions)
  let collisions = @som.Vector()
  all_reduced.for_each(reduced => {
    for i = 0; i < reduced.size(); i = i + 1 {
      let motion1 = reduced.at(i).unwrap()
      for j = i + 1; j < reduced.size(); j = j + 1 {
        let motion2 = reduced.at(j).unwrap()
        if motion1.find_intersection(motion2) is Some(position) {
          collisions.append({
            aircraft_a: motion1.callsign,
            aircraft_b: motion2.callsign,
            position,
          })
        }
      }
    }
  })
  collisions
}

///|
struct Aircraft {
  callsign : CallSign
  position : Vector3D
}

///|
struct Simulator {
  aircraft : @som.Vector[CallSign]
}

///|
fn Simulator::Simulator(num_aircraft : Int32) -> Simulator {
  let aircraft = @som.Vector()
  for i = 0; i < num_aircraft; i = i + 1 {
    aircraft.append(CallSign::{ value: i, })
  }
  { aircraft, }
}

///|
fn Simulator::simulate(
  self : Simulator,
  time : Double,
) -> @som.Vector[Aircraft] {
  let frame = @som.Vector()
  for i = 0; i < self.aircraft.size(); i = i + 2 {
    frame.append({
      callsign: self.aircraft.at(i).unwrap(),
      position: {
        x: time,
        y: @math.cos(time) * 2.0 + (i * 3).to_double(),
        z: 10.0,
      },
    })
    frame.append({
      callsign: self.aircraft.at(i + 1).unwrap(),
      position: {
        x: time,
        y: @math.sin(time) * 2.0 + (i * 3).to_double(),
        z: 10.0,
      },
    })
  }
  frame
}

///|
struct CD {}

///|
fn CD::CD() -> CD {
  CD::{ }
}

///|
fn CD::cd(_self : CD, num_aircrafts : Int32) -> Int32 {
  let num_frames = 200
  let simulator = Simulator(num_aircrafts)
  let detector = CollisionDetector()
  let mut actual_collisions = 0
  for i = 0; i < num_frames; i = i + 1 {
    let time = i.to_double() / 10.0
    let collisions = detector.handle_new_frame(simulator.simulate(time))
    actual_collisions += collisions.size()
  }
  actual_collisions
}

///|
fn CD::verify_result(
  _self : CD,
  actual_collisions : Int32,
  num_aircrafts : Int32,
) -> Bool {
  match num_aircrafts {
    1000 => actual_collisions == 14484
    500 => actual_collisions == 14484
    250 => actual_collisions == 10830
    200 => actual_collisions == 8655
    100 => actual_collisions == 4305
    10 => actual_collisions == 390
    2 => actual_collisions == 42
    _ => no_verification_result(num_aircrafts, actual_collisions)
  }
}

///|
impl Benchmark for CD with fn inner_benchmark_loop(self, inner_iterations) {
  self.verify_result(self.cd(inner_iterations), inner_iterations)
}
