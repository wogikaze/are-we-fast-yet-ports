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
const INITIAL_CAPACITY = 16

///|
pub(open) trait CustomHash {
  fn custom_hash(Self) -> Int32
}

///|
priv struct DictEntry[K, V] {
  hash : Int32
  key : K
  mut value : V
  mut next : DictEntry[K, V]?
}

///|
fn[K, V] DictEntry::matches(
  self : DictEntry[K, V],
  hash : Int32,
  key : K,
) -> Bool {
  self.hash == hash && physical_equal(self.key, key)
}

///|
/// Upstream's Dictionary and IdentityDictionary: both compare keys by reference.
struct IdentityDictionary[K, V] {
  mut buckets : FixedArray[DictEntry[K, V]?]
  mut size : Int32
}

///|
fn[K : CustomHash] hash_fn(key : K) -> Int32 {
  let hash = key.custom_hash()
  hash ^ (hash.reinterpret_as_uint() >> 16).reinterpret_as_int()
}

///|
pub fn[K, V] IdentityDictionary::IdentityDictionary(
  size~ : Int32 = INITIAL_CAPACITY,
) -> IdentityDictionary[K, V] {
  { buckets: FixedArray::make(size, None), size: 0, }
}

///|
pub fn[K, V] IdentityDictionary::size(self : IdentityDictionary[K, V]) -> Int32 {
  self.size
}

///|
pub fn[K, V] IdentityDictionary::is_empty(
  self : IdentityDictionary[K, V],
) -> Bool {
  self.size == 0
}

///|
fn[K, V] IdentityDictionary::get_bucket_idx(
  self : IdentityDictionary[K, V],
  hash : Int32,
) -> Int32 {
  (self.buckets.length() - 1) & hash
}

///|
fn[K, V] IdentityDictionary::get_bucket(
  self : IdentityDictionary[K, V],
  hash : Int32,
) -> DictEntry[K, V]? {
  self.buckets[self.get_bucket_idx(hash)]
}

///|
pub fn[K : CustomHash, V] IdentityDictionary::at(
  self : IdentityDictionary[K, V],
  key : K,
) -> V? {
  let hash = hash_fn(key)
  let mut e = self.get_bucket(hash)
  while e is Some(entry) {
    if entry.matches(hash, key) {
      return Some(entry.value)
    }
    e = entry.next
  }
  None
}

///|
pub fn[K : CustomHash, V] IdentityDictionary::contains_key(
  self : IdentityDictionary[K, V],
  key : K,
) -> Bool {
  let hash = hash_fn(key)
  let mut e = self.get_bucket(hash)
  while e is Some(entry) {
    if entry.matches(hash, key) {
      return true
    }
    e = entry.next
  }
  false
}

///|
pub fn[K : CustomHash, V] IdentityDictionary::at_put(
  self : IdentityDictionary[K, V],
  key : K,
  value : V,
) -> Unit {
  let hash = hash_fn(key)
  let i = self.get_bucket_idx(hash)
  match self.buckets[i] {
    None => {
      self.buckets[i] = Some({ hash, key, value, next: None, })
      self.size += 1
    }
    Some(current) => self.insert_bucket_entry(key, value, hash, current)
  }
  if self.size > self.buckets.length() {
    self.resize()
  }
}

///|
fn[K, V] IdentityDictionary::insert_bucket_entry(
  self : IdentityDictionary[K, V],
  key : K,
  value : V,
  hash : Int32,
  head : DictEntry[K, V],
) -> Unit {
  let mut current = head
  while true {
    if current.matches(hash, key) {
      current.value = value
      return
    }
    match current.next {
      None => {
        self.size += 1
        current.next = Some({ hash, key, value, next: None, })
        return
      }
      Some(next) => current = next
    }
  }
}

///|
fn[K, V] IdentityDictionary::resize(self : IdentityDictionary[K, V]) -> Unit {
  let old_storage = self.buckets
  self.buckets = FixedArray::make(old_storage.length() * 2, None)
  self.transfer_entries(old_storage)
}

///|
fn[K, V] IdentityDictionary::transfer_entries(
  self : IdentityDictionary[K, V],
  old_storage : FixedArray[DictEntry[K, V]?],
) -> Unit {
  for i = 0; i < old_storage.length(); i = i + 1 {
    if old_storage[i] is Some(current) {
      old_storage[i] = None
      if current.next is None {
        self.buckets[current.hash & (self.buckets.length() - 1)] = Some(current)
      } else {
        self.split_bucket(old_storage, i, current)
      }
    }
  }
}

///|
fn[K, V] IdentityDictionary::split_bucket(
  self : IdentityDictionary[K, V],
  old_storage : FixedArray[DictEntry[K, V]?],
  i : Int32,
  head : DictEntry[K, V],
) -> Unit {
  let mut lo_head : DictEntry[K, V]? = None
  let mut lo_tail : DictEntry[K, V]? = None
  let mut hi_head : DictEntry[K, V]? = None
  let mut hi_tail : DictEntry[K, V]? = None
  let mut current = Some(head)
  while current is Some(entry) {
    if (entry.hash & old_storage.length()) == 0 {
      match lo_tail {
        None => lo_head = current
        Some(tail) => tail.next = current
      }
      lo_tail = current
    } else {
      match hi_tail {
        None => hi_head = current
        Some(tail) => tail.next = current
      }
      hi_tail = current
    }
    current = entry.next
  }
  if lo_tail is Some(tail) {
    tail.next = None
    self.buckets[i] = lo_head
  }
  if hi_tail is Some(tail) {
    tail.next = None
    self.buckets[i + old_storage.length()] = hi_head
  }
}

///|
pub fn[K, V] IdentityDictionary::remove_all(
  self : IdentityDictionary[K, V],
) -> Unit {
  self.buckets = FixedArray::make(self.buckets.length(), None)
  self.size = 0
}

///|
pub fn[K, V] IdentityDictionary::get_keys(
  self : IdentityDictionary[K, V],
) -> Vector[K] {
  let keys = Vector(size=self.size)
  for i = 0; i < self.buckets.length(); i = i + 1 {
    let mut current = self.buckets[i]
    while current is Some(entry) {
      keys.append(entry.key)
      current = entry.next
    }
  }
  keys
}

///|
pub fn[K, V] IdentityDictionary::get_values(
  self : IdentityDictionary[K, V],
) -> Vector[V] {
  let values = Vector(size=self.size)
  for i = 0; i < self.buckets.length(); i = i + 1 {
    let mut current = self.buckets[i]
    while current is Some(entry) {
      values.append(entry.value)
      current = entry.next
    }
  }
  values
}
