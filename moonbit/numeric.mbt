// This benchmark is adapted to match the SOM version.
//
// Copyright © 2004-2013 Brent Fulgham
//
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
//   * Redistributions of source code must retain the above copyright notice,
//     this list of conditions and the following disclaimer.
//
//   * Redistributions in binary form must reproduce the above copyright notice,
//     this list of conditions and the following disclaimer in the documentation
//     and/or other materials provided with the distribution.
//
//   * Neither the name of "The Computer Language Benchmarks Game" nor the name
//     of "The Computer Language Shootout Benchmarks" nor the names of its
//     contributors may be used to endorse or promote products derived from this
//     software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

// The Computer Language Benchmarks Game
// http://benchmarksgame.alioth.debian.org
//
//  contributed by Karl von Laudermann
//  modified by Jeremy Echols
//  modified by Detlef Reichl
//  modified by Joseph LaFata
//  modified by Peter Zotov

// http://benchmarksgame.alioth.debian.org/u64q/program.php?test=mandelbrot&lang=yarv&id=3

// The Computer Language Benchmarks Game
// http://shootout.alioth.debian.org/
//
//     contributed by Mark C. Lewis
// modified slightly by Chad Whipkey
//
// Based on nbody.java ported to SOM, and then JavaScript by Stefan Marr.

///|
fn[T : Show] no_verification_result(
  inner_iterations : Int32,
  result : T,
) -> Bool {
  println("No verification result for \{inner_iterations} found")
  println("Result is: \{result}")
  false
}

///|
struct Mandelbrot {}

///|
fn Mandelbrot::Mandelbrot() -> Mandelbrot {
  Mandelbrot::{ }
}

///|
fn Mandelbrot::verify_result(
  _self : Mandelbrot,
  result : Int32,
  inner_iterations : Int32,
) -> Bool {
  match inner_iterations {
    1 => result == 128
    30 => result == 13243
    50 => result == 37233
    80 => result == 84972
    130 => result == 232154
    220 => result == 639352
    370 => result == 1785368
    500 => result == 3233055
    600 => result == 4605659
    750 => result == 7201862
    1000 => result == 12761391
    1700 => result == 36933170
    2800 => result == 99817673
    _ => no_verification_result(inner_iterations, result)
  }
}

///|
fn Mandelbrot::mandelbrot(_self : Mandelbrot, size : Int32) -> Int32 {
  let mut sum = 0
  let mut byte_acc = 0
  let mut bit_num = 0
  let mut y = 0
  while y < size {
    let ci = 2.0 * y.to_double() / size.to_double() - 1.0
    let mut x = 0
    while x < size {
      let mut zrzr = 0.0
      let mut zi = 0.0
      let mut zizi = 0.0
      let cr = 2.0 * x.to_double() / size.to_double() - 1.5
      let mut z = 0
      let mut not_done = true
      let mut escape = 0
      while not_done && z < 50 {
        let zr = zrzr - zizi + cr
        zi = 2.0 * zr * zi + ci
        // preserve recalculation
        zrzr = zr * zr
        zizi = zi * zi
        if zrzr + zizi > 4.0 {
          not_done = false
          escape = 1
        }
        z += 1
      }
      byte_acc = (byte_acc << 1) + escape
      bit_num += 1
      // Code is very similar for these cases, but using separate blocks
      // ensures we skip the shifting when it's unnecessary, which is most cases.
      if bit_num == 8 {
        sum += byte_acc
        byte_acc = 0
        bit_num = 0
      } else if x == size - 1 {
        byte_acc = byte_acc << (8 - bit_num)
        sum += byte_acc
        byte_acc = 0
        bit_num = 0
      }
      x += 1
    }
    y += 1
  }
  sum
}

///|
impl Benchmark for Mandelbrot with fn inner_benchmark_loop(
  self,
  inner_iterations,
) {
  self.verify_result(self.mandelbrot(inner_iterations), inner_iterations)
}

///|
const PI = 3.141592653589793

///|
let solar_mass : Double = 4.0 * PI * PI

///|
const DAYS_PER_YEAR = 365.24

///|
struct Body {
  mut x : Double
  mut y : Double
  mut z : Double
  mut vx : Double
  mut vy : Double
  mut vz : Double
  mass : Double
}

///|
fn Body::Body(
  x : Double,
  y : Double,
  z : Double,
  vx : Double,
  vy : Double,
  vz : Double,
  mass : Double,
) -> Body {
  {
    x,
    y,
    z,
    vx: vx * DAYS_PER_YEAR,
    vy: vy * DAYS_PER_YEAR,
    vz: vz * DAYS_PER_YEAR,
    mass: mass * solar_mass,
  }
}

///|
fn Body::offset_momentum(
  self : Body,
  px : Double,
  py : Double,
  pz : Double,
) -> Unit {
  self.vx = -(px / solar_mass)
  self.vy = -(py / solar_mass)
  self.vz = -(pz / solar_mass)
}

///|
fn Body::jupiter() -> Body {
  Body(
    4.8414314424647209, -1.16032004402742839, -1.03622044471123109e-1, 1.66007664274403694e-3,
    7.69901118419740425e-3, -6.90460016972063023e-5, 9.54791938424326609e-4,
  )
}

///|
fn Body::saturn() -> Body {
  Body(
    8.34336671824457987, 4.12479856412430479, -4.03523417114321381e-1, -2.76742510726862411e-3,
    4.99852801234917238e-3, 2.30417297573763929e-5, 2.85885980666130812e-4,
  )
}

///|
fn Body::uranus() -> Body {
  Body(
    1.2894369562139131e1, -1.51111514016986312e1, -2.23307578892655734e-1, 2.96460137564761618e-3,
    2.3784717395948095e-3, -2.96589568540237556e-5, 4.36624404335156298e-5,
  )
}

///|
fn Body::neptune() -> Body {
  Body(
    1.53796971148509165e1, -2.59193146099879641e1, 1.79258772950371181e-1, 2.68067772490389322e-3,
    1.62824170038242295e-3, -9.5159225451971587e-5, 5.15138902046611451e-5,
  )
}

///|
fn Body::sun() -> Body {
  Body(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0)
}

///|
struct NBodySystem {
  bodies : FixedArray[Body]
}

///|
fn NBodySystem::NBodySystem() -> NBodySystem {
  let bodies : FixedArray[Body] = [
    Body::sun(),
    Body::jupiter(),
    Body::saturn(),
    Body::uranus(),
    Body::neptune(),
  ]
  let mut px = 0.0
  let mut py = 0.0
  let mut pz = 0.0
  bodies.each(b => {
    px += b.vx * b.mass
    py += b.vy * b.mass
    pz += b.vz * b.mass
  })
  bodies[0].offset_momentum(px, py, pz)
  { bodies, }
}

///|
fn NBodySystem::advance(self : NBodySystem, dt : Double) -> Unit {
  for i = 0; i < self.bodies.length(); i = i + 1 {
    let i_body = self.bodies[i]
    for j = i + 1; j < self.bodies.length(); j = j + 1 {
      let j_body = self.bodies[j]
      let dx = i_body.x - j_body.x
      let dy = i_body.y - j_body.y
      let dz = i_body.z - j_body.z
      let d_squared = dx * dx + dy * dy + dz * dz
      let distance = d_squared.sqrt()
      let mag = dt / (d_squared * distance)
      i_body.vx -= dx * j_body.mass * mag
      i_body.vy -= dy * j_body.mass * mag
      i_body.vz -= dz * j_body.mass * mag
      j_body.vx += dx * i_body.mass * mag
      j_body.vy += dy * i_body.mass * mag
      j_body.vz += dz * i_body.mass * mag
    }
  }
  self.bodies.each(body => {
    body.x += dt * body.vx
    body.y += dt * body.vy
    body.z += dt * body.vz
  })
}

///|
fn NBodySystem::energy(self : NBodySystem) -> Double {
  let mut e = 0.0
  for i = 0; i < self.bodies.length(); i = i + 1 {
    let i_body = self.bodies[i]
    e += 0.5 *
      i_body.mass *
      (i_body.vx * i_body.vx + i_body.vy * i_body.vy + i_body.vz * i_body.vz)
    for j = i + 1; j < self.bodies.length(); j = j + 1 {
      let j_body = self.bodies[j]
      let dx = i_body.x - j_body.x
      let dy = i_body.y - j_body.y
      let dz = i_body.z - j_body.z
      let distance = (dx * dx + dy * dy + dz * dz).sqrt()
      e -= i_body.mass * j_body.mass / distance
    }
  }
  e
}

///|
struct NBody {}

///|
fn NBody::NBody() -> NBody {
  NBody::{ }
}

///|
fn NBody::verify_result(
  _self : NBody,
  result : Double,
  inner_iterations : Int32,
) -> Bool {
  match inner_iterations {
    1 => result == -0.16907495402506745
    1000 => result == -0.169087605234606
    2500 => result == -0.16904494640912998
    6000 => result == -0.16906451438666262
    15000 => result == -0.169057006678299
    40000 => result == -0.16905240492390325
    100000 => result == -0.16907985939165887
    250000 => result == -0.1690859889909308
    600000 => result == -0.16909732952327347
    1500000 => result == -0.1690571525383204
    4000000 => result == -0.1690492626284344
    10000000 => result == -0.1690778416543499
    16000000 => result == -0.1690175726653723
    _ => no_verification_result(inner_iterations, result)
  }
}

///|
impl Benchmark for NBody with fn inner_benchmark_loop(self, inner_iterations) {
  let system = NBodySystem()
  for i = 0; i < inner_iterations; i = i + 1 {
    system.advance(0.01)
  }
  self.verify_result(system.energy(), inner_iterations)
}
