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
/// Compares elements with `==`; every lookup is a linear search, as upstream.
struct Set[T] {
  items : Vector[T]
}

///|
pub fn[T] Set::Set(size~ : Int32 = INITIAL_SIZE) -> Set[T] {
  { items: Vector(size~), }
}

///|
pub fn[T] Set::size(self : Set[T]) -> Int32 {
  self.items.size()
}

///|
pub fn[T] Set::for_each(self : Set[T], f : (T) -> Unit) -> Unit {
  self.items.for_each(f)
}

///|
pub fn[T] Set::has_some(self : Set[T], f : (T) -> Bool) -> Bool {
  self.items.has_some(f)
}

///|
pub fn[T] Set::get_one(self : Set[T], f : (T) -> Bool) -> T? {
  self.items.get_one(f)
}

///|
pub fn[T : Eq] Set::add(self : Set[T], obj : T) -> Unit {
  if !self.contains(obj) {
    self.items.append(obj)
  }
}

///|
pub fn[T : Eq] Set::contains(self : Set[T], obj : T) -> Bool {
  self.has_some(e => e == obj)
}

///|
pub fn[T] Set::remove_all(self : Set[T]) -> Unit {
  self.items.remove_all()
}

///|
/// Like `Set`, but compares elements by reference.
struct IdentitySet[T] {
  items : Vector[T]
}

///|
pub fn[T] IdentitySet::IdentitySet(
  size~ : Int32 = INITIAL_SIZE,
) -> IdentitySet[T] {
  { items: Vector(size~), }
}

///|
pub fn[T] IdentitySet::size(self : IdentitySet[T]) -> Int32 {
  self.items.size()
}

///|
pub fn[T] IdentitySet::for_each(self : IdentitySet[T], f : (T) -> Unit) -> Unit {
  self.items.for_each(f)
}

///|
pub fn[T] IdentitySet::has_some(self : IdentitySet[T], f : (T) -> Bool) -> Bool {
  self.items.has_some(f)
}

///|
pub fn[T] IdentitySet::add(self : IdentitySet[T], obj : T) -> Unit {
  if !self.contains(obj) {
    self.items.append(obj)
  }
}

///|
pub fn[T] IdentitySet::contains(self : IdentitySet[T], obj : T) -> Bool {
  self.has_some(e => physical_equal(e, obj))
}
