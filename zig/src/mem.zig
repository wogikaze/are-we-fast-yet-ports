//! Allocation helpers. Running out of memory ends the process, so the
//! benchmark code does not have to thread `error.OutOfMemory` through.
const std = @import("std");
const Allocator = std.mem.Allocator;

pub const backing = std.heap.smp_allocator;

pub fn newArena() std.heap.ArenaAllocator {
    return .init(backing);
}

/// Allocates one object and initializes it with `value`.
pub fn new(gpa: Allocator, value: anytype) *@TypeOf(value) {
    const ptr = gpa.create(@TypeOf(value)) catch outOfMemory();
    ptr.* = value;
    return ptr;
}

/// Allocates a fixed array with undefined elements.
pub fn newArray(gpa: Allocator, comptime T: type, size: usize) []T {
    return gpa.alloc(T, size) catch outOfMemory();
}

pub fn outOfMemory() noreturn {
    std.process.fatal("out of memory", .{});
}
