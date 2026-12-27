// This code is derived from the SOM benchmarks, see AUTHORS.md file.
//
// Copyright (c) 2015-2016 Stefan Marr <git@stefan-marr.de>
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the 'Software'), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED 'AS IS', WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.

///|
struct Ball {
  mut x : Int32
  mut y : Int32
  mut x_vel : Int32
  mut y_vel : Int32
}

///|
fn Ball::Ball(random : @som.Random) -> Ball {
  let x = random.next() % 500
  let y = random.next() % 500
  let x_vel = random.next() % 300 - 150
  let y_vel = random.next() % 300 - 150
  { x, y, x_vel, y_vel, }
}

///|
fn Ball::bounce(self : Ball) -> Bool {
  let x_limit = 500
  let y_limit = 500
  let mut bounced = false
  self.x += self.x_vel
  self.y += self.y_vel
  if self.x > x_limit {
    self.x = x_limit
    self.x_vel = -self.x_vel.abs()
    bounced = true
  }
  if self.x < 0 {
    self.x = 0
    self.x_vel = self.x_vel.abs()
    bounced = true
  }
  if self.y > y_limit {
    self.y = y_limit
    self.y_vel = -self.y_vel.abs()
    bounced = true
  }
  if self.y < 0 {
    self.y = 0
    self.y_vel = self.y_vel.abs()
    bounced = true
  }
  bounced
}

///|
struct Bounce {}

///|
fn Bounce::Bounce() -> Bounce {
  Bounce::{ }
}

///|
fn Bounce::benchmark(_self : Bounce) -> Int32 {
  let random = @som.Random()
  let ball_count = 100
  let mut bounces = 0
  let balls = FixedArray::makei(ball_count, _ => Ball(random))
  for _ in 0..<50 {
    for ball in balls {
      if ball.bounce() {
        bounces += 1
      }
    }
  }
  bounces
}

///|
impl Benchmark for Bounce with fn run_once(self) {
  self.benchmark() == 1331
}

///|
struct Element {
  val : Int32
  next : Element?
}

///|
fn Element::sum(self : Element) -> Int32 {
  match self.next {
    None => self.val
    Some(next) => self.val + next.sum()
  }
}

///|
fn Element::length(self : Element) -> Int32 {
  match self.next {
    None => 1
    Some(next) => 1 + next.length()
  }
}

///|
struct List {
  mut tak_count : Int32
}

///|
fn List::List() -> List {
  { tak_count: 0, }
}

///|
fn List::benchmark(self : List) -> Int32 {
  self.tak_count = 0
  let result = self
    .tak(self.make_list(15), self.make_list(10), self.make_list(6))
    .unwrap()
  result.length() + result.sum()
}

///|
fn List::make_list(self : List, length : Int32) -> Element? {
  if length == 0 {
    None
  } else {
    Some({ val: length, next: self.make_list(length - 1), })
  }
}

///|
fn List::is_shorter_than(_self : List, x : Element?, y : Element?) -> Bool {
  let mut x_tail = x
  let mut y_tail = y
  while y_tail is Some(y) {
    guard x_tail is Some(x) else { return true }
    x_tail = x.next
    y_tail = y.next
  }
  false
}

///|
fn List::tak(self : List, x : Element?, y : Element?, z : Element?) -> Element? {
  self.tak_count += 1
  if self.is_shorter_than(y, x) {
    self.tak(
      self.tak(x.unwrap().next, y, z),
      self.tak(y.unwrap().next, z, x),
      self.tak(z.unwrap().next, x, y),
    )
  } else {
    z
  }
}

///|
impl Benchmark for List with fn run_once(self) {
  self.benchmark() == 65 && self.tak_count == 2809
}

///|
struct Permute {
  mut count : Int32
  mut checksum : Int32
  mut v : FixedArray[Int32]
}

///|
fn Permute::Permute() -> Permute {
  { count: 0, checksum: 0, v: [], }
}

///|
fn Permute::benchmark(self : Permute) -> Int32 {
  self.count = 0
  self.checksum = 0
  self.v = [0, 1, 2, 3, 4, 5, 6]
  self.permute(7)
  self.checksum
}

///|
fn Permute::permute(self : Permute, n : Int32) -> Unit {
  self.count += 1
  if n != 1 {
    self.permute(n - 1)
    for i = n - 2; i >= 0; i = i - 1 {
      self.swap(n - 1, i)
      self.permute(n - 1)
      self.swap(n - 1, i)
    }
  } else {
    self.checksum = (self.checksum * 31 + self.v[0]) & 65535
  }
}

///|
fn Permute::swap(self : Permute, i : Int32, j : Int32) -> Unit {
  let tmp = self.v[i]
  self.v[i] = self.v[j]
  self.v[j] = tmp
}

///|
impl Benchmark for Permute with fn run_once(self) {
  self.benchmark() == 720 && self.count == 8660
}

///|
struct Queens {
  mut free_maxs : FixedArray[Bool]
  mut free_rows : FixedArray[Bool]
  mut free_mins : FixedArray[Bool]
  mut queen_rows : FixedArray[Int32]
  mut count : Int32
  mut checksum : Int32
}

///|
fn Queens::Queens() -> Queens {
  {
    free_maxs: [],
    free_rows: [],
    free_mins: [],
    queen_rows: [],
    count: 0,
    checksum: 0,
  }
}

///|
fn Queens::benchmark(self : Queens) -> Bool {
  self.count = 0
  self.checksum = 0
  let mut result = true
  for _ in 0..<10 {
    result = result && self.queens()
  }
  result
}

///|
fn Queens::queens(self : Queens) -> Bool {
  self.free_rows = FixedArray::make(8, true)
  self.free_maxs = FixedArray::make(16, true)
  self.free_mins = FixedArray::make(16, true)
  self.queen_rows = FixedArray::make(8, -1)
  let result = self.place_queen(0)
  self.checksum = (
      (self.checksum * 31 + self.queen_rows[0]) * 31 + self.queen_rows[7]
    ) &
    65535
  result
}

///|
fn Queens::place_queen(self : Queens, c : Int32) -> Bool {
  self.count += 1
  for r = 0; r < 8; r = r + 1 {
    if self.get_row_column(r, c) {
      self.queen_rows[r] = c
      self.set_row_column(r, c, false)
      if c == 7 {
        return true
      }
      if self.place_queen(c + 1) {
        return true
      }
      self.set_row_column(r, c, true)
    }
  }
  false
}

///|
fn Queens::get_row_column(self : Queens, r : Int32, c : Int32) -> Bool {
  self.free_rows[r] && self.free_maxs[c + r] && self.free_mins[c - r + 7]
}

///|
fn Queens::set_row_column(
  self : Queens,
  r : Int32,
  c : Int32,
  v : Bool,
) -> Unit {
  self.free_rows[r] = v
  self.free_maxs[c + r] = v
  self.free_mins[c - r + 7] = v
}

///|
impl Benchmark for Queens with fn run_once(self) {
  self.benchmark() && self.count == 1130 && self.checksum == 20884
}

///|
struct Sieve {}

///|
fn Sieve::Sieve() -> Sieve {
  Sieve::{ }
}

///|
fn Sieve::sieve(_self : Sieve, flags : FixedArray[Bool], size : Int32) -> Int32 {
  let mut prime_count = 0
  for i = 2; i <= size; i = i + 1 {
    if flags[i - 1] {
      prime_count += 1
      let mut k = i + i
      while k <= size {
        flags[k - 1] = false
        k += i
      }
    }
  }
  prime_count
}

///|
fn Sieve::benchmark(self : Sieve) -> Int32 {
  let flags = FixedArray::make(5000, true)
  self.sieve(flags, 5000)
}

///|
impl Benchmark for Sieve with fn run_once(self) {
  self.benchmark() == 669
}

///|
/// An array whose elements are such arrays. Unset slots hold `no_children`,
/// because MoonBit would box an `Option` of this recursive type.
#warnings("-unused_constructor")
struct ArrayTree(FixedArray[ArrayTree])

///|
let no_children : ArrayTree = ArrayTree([])

///|
struct Storage {
  mut count : Int32
  mut leaf_sum : Int32
}

///|
fn Storage::Storage() -> Storage {
  { count: 0, leaf_sum: 0, }
}

///|
fn Storage::benchmark(self : Storage) -> Int32 {
  let random = @som.Random()
  self.count = 0
  self.leaf_sum = 0
  self.build_tree_depth(7, random) |> ignore
  self.leaf_sum
}

///|
fn Storage::build_tree_depth(
  self : Storage,
  depth : Int32,
  random : @som.Random,
) -> ArrayTree {
  self.count += 1
  if depth == 1 {
    let leaf = FixedArray::make(random.next() % 10 + 1, no_children)
    self.leaf_sum += leaf.length()
    return ArrayTree(leaf)
  }
  let arr = FixedArray::make(4, no_children)
  for i = 0; i < 4; i = i + 1 {
    arr[i] = self.build_tree_depth(depth - 1, random)
  }
  ArrayTree(arr)
}

///|
impl Benchmark for Storage with fn run_once(self) {
  self.benchmark() == 22420 && self.count == 5461
}

///|
struct TowersDisk {
  size : Int32
  mut next : TowersDisk?
}

///|
fn TowersDisk::pile_size(self : TowersDisk) -> Int32 {
  match self.next {
    None => 1
    Some(next) => 1 + next.pile_size()
  }
}

///|
struct Towers {
  mut piles : FixedArray[TowersDisk?]
  mut moves_done : Int32
}

///|
fn Towers::Towers() -> Towers {
  { piles: [], moves_done: 0, }
}

///|
fn Towers::benchmark(self : Towers) -> Int32 {
  self.piles = [None, None, None]
  self.build_tower_at(0, 13)
  self.moves_done = 0
  self.move_disks(13, 0, 1)
  self.moves_done
}

///|
fn Towers::push_disk(self : Towers, disk : TowersDisk, pile : Int32) -> Unit {
  let top = self.piles[pile]
  if top is Some(top) && disk.size >= top.size {
    fail_with("Cannot put a big disk on a smaller one")
  }
  disk.next = top
  self.piles[pile] = Some(disk)
}

///|
fn Towers::pop_disk_from(self : Towers, pile : Int32) -> TowersDisk {
  guard self.piles[pile] is Some(top) else {
    fail_with("Attempting to remove a disk from an empty pile")
  }
  self.piles[pile] = top.next
  top.next = None
  top
}

///|
fn Towers::move_top_disk(
  self : Towers,
  from_pile : Int32,
  to_pile : Int32,
) -> Unit {
  self.push_disk(self.pop_disk_from(from_pile), to_pile)
  self.moves_done += 1
}

///|
fn Towers::build_tower_at(self : Towers, pile : Int32, disks : Int32) -> Unit {
  for i = disks; i > 0; i = i - 1 {
    self.push_disk({ size: i, next: None, }, pile)
  }
}

///|
fn Towers::move_disks(
  self : Towers,
  disks : Int32,
  from_pile : Int32,
  to_pile : Int32,
) -> Unit {
  if disks == 1 {
    self.move_top_disk(from_pile, to_pile)
  } else {
    let other_pile = 3 - from_pile - to_pile
    self.move_disks(disks - 1, from_pile, other_pile)
    self.move_top_disk(from_pile, to_pile)
    self.move_disks(disks - 1, other_pile, to_pile)
  }
}

///|
impl Benchmark for Towers with fn run_once(self) {
  self.benchmark() == 8191 &&
  self.piles[0] is None &&
  self.piles[1] is Some(pile) &&
  pile.pile_size() == 13 &&
  self.piles[2] is None
}
