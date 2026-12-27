//! Port of upstream's som library: Vector, Set, Dictionary and Random.
const std = @import("std");
const Allocator = std.mem.Allocator;
const fatal = std.process.fatal;
const mem = @import("mem.zig");

const initial_size = 10;
const initial_capacity = 16;

pub fn Vector(comptime T: type) type {
    return struct {
        const Self = @This();

        /// Length 0 stands for upstream's `null` storage.
        storage: []T = &.{},
        first_idx: usize = 0,
        last_idx: usize = 0,

        pub const empty: Self = .{};

        pub fn init(gpa: Allocator, initial: usize) Self {
            return .{ .storage = if (initial == 0) &.{} else mem.newArray(gpa, T, initial) };
        }

        pub fn at(self: *const Self, idx: usize) ?T {
            if (idx >= self.last_idx) return null;
            return self.storage[idx];
        }

        pub fn atPut(self: *Self, gpa: Allocator, idx: usize, val: T) void {
            // Upstream leaves null in skipped slots. No benchmark skips any.
            if (idx > self.last_idx) fatal("Vector.atPut would leave a hole", .{});
            if (self.storage.len == 0) {
                self.storage = mem.newArray(gpa, T, @max(idx + 1, initial_size));
            } else if (idx >= self.storage.len) {
                var new_length = self.storage.len;
                while (new_length <= idx) new_length *= 2;
                self.grow(gpa, new_length);
            }
            self.storage[idx] = val;
            if (self.last_idx < idx + 1) self.last_idx = idx + 1;
        }

        pub fn append(self: *Self, gpa: Allocator, elem: T) void {
            if (self.storage.len == 0) {
                self.storage = mem.newArray(gpa, T, initial_size);
            } else if (self.last_idx >= self.storage.len) {
                self.grow(gpa, self.storage.len * 2);
            }
            self.storage[self.last_idx] = elem;
            self.last_idx += 1;
        }

        fn grow(self: *Self, gpa: Allocator, new_length: usize) void {
            const new_storage = mem.newArray(gpa, T, new_length);
            @memcpy(new_storage[0..self.last_idx], self.storage[0..self.last_idx]);
            self.storage = new_storage;
        }

        pub fn isEmpty(self: *const Self) bool {
            return self.last_idx == self.first_idx;
        }

        /// Stands in for upstream's `forEach`. Like upstream it looks at the
        /// vector again on each step.
        pub fn iterator(self: *const Self) Iterator {
            return .{ .vector = self, .index = self.first_idx };
        }

        pub const Iterator = struct {
            vector: *const Self,
            index: usize,

            pub fn next(it: *Iterator) ?T {
                if (it.index >= it.vector.last_idx) return null;
                defer it.index += 1;
                return it.vector.storage[it.index];
            }
        };

        pub fn hasSome(
            self: *const Self,
            context: anytype,
            comptime predicate: fn (@TypeOf(context), T) bool,
        ) bool {
            for (self.first_idx..self.last_idx) |i| {
                if (predicate(context, self.storage[i])) return true;
            }
            return false;
        }

        pub fn removeFirst(self: *Self) ?T {
            if (self.isEmpty()) return null;
            self.first_idx += 1;
            return self.storage[self.first_idx - 1];
        }

        pub fn removeAll(self: *Self, gpa: Allocator) void {
            self.first_idx = 0;
            self.last_idx = 0;
            if (self.storage.len != 0) {
                self.storage = mem.newArray(gpa, T, self.storage.len);
            }
        }

        pub fn size(self: *const Self) usize {
            return self.last_idx - self.first_idx;
        }
    };
}

pub fn Set(comptime T: type) type {
    return struct {
        const Self = @This();

        items: Vector(T),

        pub fn init(gpa: Allocator) Self {
            return .{ .items = .init(gpa, initial_size) };
        }

        pub fn size(self: *const Self) usize {
            return self.items.size();
        }

        pub fn iterator(self: *const Self) Vector(T).Iterator {
            return self.items.iterator();
        }

        pub fn add(self: *Self, gpa: Allocator, obj: T) void {
            if (!self.contains(obj)) self.items.append(gpa, obj);
        }

        pub fn contains(self: *const Self, obj: T) bool {
            return self.items.hasSome(obj, same);
        }

        fn same(obj: T, e: T) bool {
            return e == obj;
        }
    };
}

/// `Set` compares by identity already, as upstream's JavaScript version does.
pub const IdentitySet = Set;

/// Hash map with chained buckets. Keys are pointers to a `K` with a
/// `customHash` method and are compared by identity.
pub fn Dictionary(comptime K: type, comptime V: type) type {
    return struct {
        const Self = @This();

        const Entry = struct {
            hash: u32,
            key: *const K,
            value: V,
            next: ?*Entry,

            fn match(self: *const Entry, hash: u32, key: *const K) bool {
                return self.hash == hash and self.key == key;
            }
        };

        buckets: []?*Entry,
        size_: usize = 0,

        pub fn init(gpa: Allocator) Self {
            return .{ .buckets = newBuckets(gpa, initial_capacity) };
        }

        fn newBuckets(gpa: Allocator, length: usize) []?*Entry {
            const buckets = mem.newArray(gpa, ?*Entry, length);
            @memset(buckets, null);
            return buckets;
        }

        fn hashFn(key: *const K) u32 {
            const hash = key.customHash();
            return hash ^ (hash >> 16);
        }

        pub fn size(self: *const Self) usize {
            return self.size_;
        }

        pub fn isEmpty(self: *const Self) bool {
            return self.size_ == 0;
        }

        fn getBucketIdx(self: *const Self, hash: u32) usize {
            return (self.buckets.len - 1) & hash;
        }

        fn getBucket(self: *const Self, hash: u32) ?*Entry {
            return self.buckets[self.getBucketIdx(hash)];
        }

        pub fn at(self: *const Self, key: *const K) ?V {
            const hash = hashFn(key);
            var e = self.getBucket(hash);
            while (e) |entry| : (e = entry.next) {
                if (entry.match(hash, key)) return entry.value;
            }
            return null;
        }

        pub fn atPut(self: *Self, gpa: Allocator, key: *const K, value: V) void {
            const hash = hashFn(key);
            const i = self.getBucketIdx(hash);

            if (self.buckets[i]) |current| {
                self.insertBucketEntry(gpa, key, value, hash, current);
            } else {
                self.buckets[i] = newEntry(gpa, key, value, hash);
                self.size_ += 1;
            }

            if (self.size_ > self.buckets.len) self.resize(gpa);
        }

        fn newEntry(gpa: Allocator, key: *const K, value: V, hash: u32) *Entry {
            return mem.new(gpa, Entry{ .hash = hash, .key = key, .value = value, .next = null });
        }

        fn insertBucketEntry(
            self: *Self,
            gpa: Allocator,
            key: *const K,
            value: V,
            hash: u32,
            head: *Entry,
        ) void {
            var current = head;
            while (true) {
                if (current.match(hash, key)) {
                    current.value = value;
                    return;
                }
                current = current.next orelse {
                    self.size_ += 1;
                    current.next = newEntry(gpa, key, value, hash);
                    return;
                };
            }
        }

        fn resize(self: *Self, gpa: Allocator) void {
            const old_storage = self.buckets;
            self.buckets = newBuckets(gpa, old_storage.len * 2);
            self.transferEntries(old_storage);
        }

        fn transferEntries(self: *Self, old_storage: []?*Entry) void {
            for (0..old_storage.len) |i| {
                if (old_storage[i]) |current| {
                    old_storage[i] = null;
                    if (current.next == null) {
                        self.buckets[current.hash & (self.buckets.len - 1)] = current;
                    } else {
                        self.splitBucket(old_storage, i, current);
                    }
                }
            }
        }

        fn splitBucket(self: *Self, old_storage: []?*Entry, i: usize, head: *Entry) void {
            var lo_head: ?*Entry = null;
            var lo_tail: ?*Entry = null;
            var hi_head: ?*Entry = null;
            var hi_tail: ?*Entry = null;
            var current: ?*Entry = head;

            while (current) |entry| : (current = entry.next) {
                if (entry.hash & old_storage.len == 0) {
                    if (lo_tail) |tail| tail.next = entry else lo_head = entry;
                    lo_tail = entry;
                } else {
                    if (hi_tail) |tail| tail.next = entry else hi_head = entry;
                    hi_tail = entry;
                }
            }

            if (lo_tail) |tail| {
                tail.next = null;
                self.buckets[i] = lo_head;
            }
            if (hi_tail) |tail| {
                tail.next = null;
                self.buckets[i + old_storage.len] = hi_head;
            }
        }

        pub fn removeAll(self: *Self, gpa: Allocator) void {
            self.buckets = newBuckets(gpa, self.buckets.len);
            self.size_ = 0;
        }
    };
}

/// `Dictionary` compares by identity already, as upstream's JavaScript version does.
pub const IdentityDictionary = Dictionary;

pub const Random = struct {
    seed: i32 = 74755,

    pub fn next(self: *Random) i32 {
        self.seed = (self.seed * 1309 + 13849) & 65535;
        return self.seed;
    }
};
