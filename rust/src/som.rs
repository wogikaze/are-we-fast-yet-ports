//! Port of the parts of upstream's som library that the benchmarks use.

const INITIAL_SIZE: usize = 10;
const INITIAL_CAPACITY: usize = 16;

/// `storage.capacity()` is the length of upstream's fixed-size array and
/// `storage.len()` is upstream's `lastIdx`, so no slot is ever read before it
/// is written. Growing always moves into a new array of twice the size.
pub struct Vector<T> {
    storage: Vec<T>,
    first_idx: usize,
}

impl<T> Default for Vector<T> {
    fn default() -> Self {
        Self::new()
    }
}

impl<T> Vector<T> {
    pub fn new() -> Self {
        Self::with_size(0)
    }

    pub fn with_size(size: usize) -> Self {
        Vector {
            storage: Vec::with_capacity(size),
            first_idx: 0,
        }
    }

    pub fn at(&self, idx: usize) -> Option<&T> {
        self.storage.get(idx)
    }

    pub fn at_mut(&mut self, idx: usize) -> Option<&mut T> {
        self.storage.get_mut(idx)
    }

    /// Upstream can leave holes when `idx` is past the end. No benchmark does.
    pub fn at_put(&mut self, idx: usize, val: T) {
        let last_idx = self.storage.len();
        assert!(idx <= last_idx, "at_put would leave a hole");
        if idx == last_idx {
            self.append(val);
        } else {
            self.storage[idx] = val;
        }
    }

    pub fn append(&mut self, elem: T) {
        if self.storage.capacity() == 0 {
            self.storage = Vec::with_capacity(INITIAL_SIZE);
        } else if self.storage.len() >= self.storage.capacity() {
            // Copy storage to comply with rules, but don't extend storage
            let mut new_storage = Vec::with_capacity(self.storage.capacity() * 2);
            new_storage.append(&mut self.storage);
            self.storage = new_storage;
        }
        self.storage.push(elem);
    }

    pub fn is_empty(&self) -> bool {
        self.storage.len() == self.first_idx
    }

    pub fn for_each(&self, f: impl FnMut(&T)) {
        self.storage[self.first_idx..].iter().for_each(f);
    }

    pub fn has_some(&self, f: impl FnMut(&T) -> bool) -> bool {
        self.storage[self.first_idx..].iter().any(f)
    }

    pub fn remove_all(&mut self) {
        self.first_idx = 0;
        self.storage = Vec::with_capacity(self.storage.capacity());
    }

    pub fn size(&self) -> usize {
        self.storage.len() - self.first_idx
    }
}

impl<T: Copy> Vector<T> {
    pub fn remove_first(&mut self) -> Option<T> {
        if self.is_empty() {
            return None;
        }
        self.first_idx += 1;
        Some(self.storage[self.first_idx - 1])
    }
}

pub struct Set<T> {
    items: Vector<T>,
}

/// Upstream's elements compare by identity. Here they are typed indices or
/// integers, for which `==` is the identity, so both sets are one type.
pub type IdentitySet<T> = Set<T>;

impl<T: PartialEq> Set<T> {
    pub fn new() -> Self {
        Set {
            items: Vector::with_size(INITIAL_SIZE),
        }
    }

    pub fn size(&self) -> usize {
        self.items.size()
    }

    /// The element at a position, for loops whose body has to change the
    /// owner of the set and so cannot hold a borrow as `for_each` does.
    pub fn at(&self, idx: usize) -> Option<&T> {
        self.items.at(idx)
    }

    pub fn add(&mut self, obj: T) {
        if !self.contains(&obj) {
            self.items.append(obj);
        }
    }

    pub fn contains(&self, obj: &T) -> bool {
        self.items.has_some(|e| e == obj)
    }
}

pub trait DictKey: Copy {
    fn custom_hash(self) -> u32;
    fn is_same(self, other: Self) -> bool;
}

struct DictEntry<K, V> {
    hash: u32,
    key: K,
    value: V,
    next: Option<Box<DictEntry<K, V>>>,
}

type Bucket<K, V> = Option<Box<DictEntry<K, V>>>;

impl<K: DictKey, V> DictEntry<K, V> {
    fn matches(&self, hash: u32, key: K) -> bool {
        self.hash == hash && self.key.is_same(key)
    }
}

fn hash_fn<K: DictKey>(key: K) -> u32 {
    let hash = key.custom_hash();
    hash ^ (hash >> 16)
}

pub struct IdentityDictionary<K, V> {
    buckets: Box<[Bucket<K, V>]>,
    size: usize,
}

impl<K: DictKey, V: Copy> IdentityDictionary<K, V> {
    pub fn new() -> Self {
        IdentityDictionary {
            buckets: Self::new_buckets(INITIAL_CAPACITY),
            size: 0,
        }
    }

    fn new_buckets(size: usize) -> Box<[Bucket<K, V>]> {
        (0..size).map(|_| None).collect()
    }

    fn get_bucket_idx(&self, hash: u32) -> usize {
        (self.buckets.len() - 1) & hash as usize
    }

    fn new_entry(key: K, value: V, hash: u32) -> Box<DictEntry<K, V>> {
        Box::new(DictEntry {
            hash,
            key,
            value,
            next: None,
        })
    }

    pub fn at(&self, key: K) -> Option<V> {
        let hash = hash_fn(key);
        let mut e = self.buckets[self.get_bucket_idx(hash)].as_deref();

        while let Some(entry) = e {
            if entry.matches(hash, key) {
                return Some(entry.value);
            }
            e = entry.next.as_deref();
        }
        None
    }

    pub fn at_put(&mut self, key: K, value: V) {
        let hash = hash_fn(key);
        let i = self.get_bucket_idx(hash);

        match &mut self.buckets[i] {
            Some(head) => {
                if Self::insert_bucket_entry(key, value, hash, head) {
                    self.size += 1;
                }
            }
            empty => {
                *empty = Some(Self::new_entry(key, value, hash));
                self.size += 1;
            }
        }

        if self.size > self.buckets.len() {
            self.resize();
        }
    }

    /// Returns whether a new entry was added.
    fn insert_bucket_entry(key: K, value: V, hash: u32, head: &mut DictEntry<K, V>) -> bool {
        let mut current = head;
        loop {
            if current.matches(hash, key) {
                current.value = value;
                return false;
            }
            if current.next.is_none() {
                current.next = Some(Self::new_entry(key, value, hash));
                return true;
            }
            current = current.next.as_mut().unwrap();
        }
    }

    fn resize(&mut self) {
        let new_buckets = Self::new_buckets(self.buckets.len() * 2);
        let old_storage = std::mem::replace(&mut self.buckets, new_buckets);
        self.transfer_entries(old_storage);
    }

    fn transfer_entries(&mut self, mut old_storage: Box<[Bucket<K, V>]>) {
        let old_len = old_storage.len();
        for (i, slot) in old_storage.iter_mut().enumerate() {
            if let Some(current) = slot.take() {
                if current.next.is_none() {
                    let idx = self.get_bucket_idx(current.hash);
                    self.buckets[idx] = Some(current);
                } else {
                    self.split_bucket(old_len, i, current);
                }
            }
        }
    }

    fn split_bucket(&mut self, old_len: usize, i: usize, head: Box<DictEntry<K, V>>) {
        let mut lo_head = None;
        let mut hi_head = None;
        let mut lo_tail = &mut lo_head;
        let mut hi_tail = &mut hi_head;
        let mut current = Some(head);

        while let Some(mut entry) = current {
            current = entry.next.take();
            if entry.hash as usize & old_len == 0 {
                lo_tail = &mut lo_tail.insert(entry).next;
            } else {
                hi_tail = &mut hi_tail.insert(entry).next;
            }
        }

        if lo_head.is_some() {
            self.buckets[i] = lo_head;
        }
        if hi_head.is_some() {
            self.buckets[i + old_len] = hi_head;
        }
    }

    pub fn remove_all(&mut self) {
        self.buckets = Self::new_buckets(self.buckets.len());
        self.size = 0;
    }
}

pub struct Random {
    seed: i32,
}

impl Random {
    pub fn new() -> Self {
        Random { seed: 74755 }
    }

    pub fn next(&mut self) -> i32 {
        self.seed = (self.seed * 1309 + 13849) & 65535;
        self.seed
    }
}
