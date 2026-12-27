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
const INITIAL_SIZE = 10

///|
/// Upstream's som Vector. An unset slot (`undefined` upstream) is `None`.
struct Vector[T] {
  mut storage : FixedArray[T?]?
  mut first_idx : Int32
  mut last_idx : Int32
}

///|
pub fn[T] Vector::Vector(size~ : Int32 = 0) -> Vector[T] {
  {
    storage: if size == 0 {
      None
    } else {
      Some(FixedArray::make(size, None))
    },
    first_idx: 0,
    last_idx: 0,
  }
}

///|
pub fn[T] Vector::at(self : Vector[T], idx : Int32) -> T? {
  match self.storage {
    Some(storage) if idx < storage.length() => storage[idx]
    _ => None
  }
}

///|
fn[T] grow(storage : FixedArray[T?], new_length : Int32) -> FixedArray[T?] {
  let result : FixedArray[T?] = FixedArray::make(new_length, None)
  storage.blit_to(result, len=storage.length())
  result
}

///|
pub fn[T] Vector::at_put(self : Vector[T], idx : Int32, val : T) -> Unit {
  let storage = match self.storage {
    None => {
      let storage : FixedArray[T?] = FixedArray::make(
        if idx + 1 > INITIAL_SIZE {
          idx + 1
        } else {
          INITIAL_SIZE
        },
        None,
      )
      self.storage = Some(storage)
      storage
    }
    Some(storage) if idx >= storage.length() => {
      let mut new_length = storage.length()
      while new_length <= idx {
        new_length *= 2
      }
      let storage = grow(storage, new_length)
      self.storage = Some(storage)
      storage
    }
    Some(storage) => storage
  }
  storage[idx] = Some(val)
  if self.last_idx < idx + 1 {
    self.last_idx = idx + 1
  }
}

///|
pub fn[T] Vector::append(self : Vector[T], elem : T) -> Unit {
  let storage = match self.storage {
    None => {
      let storage : FixedArray[T?] = FixedArray::make(INITIAL_SIZE, None)
      self.storage = Some(storage)
      storage
    }
    Some(storage) if self.last_idx >= storage.length() => {
      let storage = grow(storage, storage.length() * 2)
      self.storage = Some(storage)
      storage
    }
    Some(storage) => storage
  }
  storage[self.last_idx] = Some(elem)
  self.last_idx += 1
}

///|
pub fn[T] Vector::is_empty(self : Vector[T]) -> Bool {
  self.last_idx == self.first_idx
}

///|
pub fn[T] Vector::for_each(self : Vector[T], f : (T) -> Unit) -> Unit {
  for i = self.first_idx; i < self.last_idx; i = i + 1 {
    f(self.storage.unwrap()[i].unwrap())
  }
}

///|
pub fn[T] Vector::has_some(self : Vector[T], f : (T) -> Bool) -> Bool {
  for i = self.first_idx; i < self.last_idx; i = i + 1 {
    if f(self.storage.unwrap()[i].unwrap()) {
      return true
    }
  }
  false
}

///|
pub fn[T] Vector::get_one(self : Vector[T], f : (T) -> Bool) -> T? {
  for i = self.first_idx; i < self.last_idx; i = i + 1 {
    let e = self.storage.unwrap()[i].unwrap()
    if f(e) {
      return Some(e)
    }
  }
  None
}

///|
pub fn[T] Vector::remove_first(self : Vector[T]) -> T? {
  if self.is_empty() {
    return None
  }
  self.first_idx += 1
  self.storage.unwrap()[self.first_idx - 1]
}

///|
pub fn[T] Vector::remove_all(self : Vector[T]) -> Unit {
  self.first_idx = 0
  self.last_idx = 0
  if self.storage is Some(storage) {
    self.storage = Some(FixedArray::make(storage.length(), None))
  }
}

///|
pub fn[T] Vector::size(self : Vector[T]) -> Int32 {
  self.last_idx - self.first_idx
}

///|
pub fn[T] Vector::capacity(self : Vector[T]) -> Int32 {
  match self.storage {
    None => 0
    Some(storage) => storage.length()
  }
}
