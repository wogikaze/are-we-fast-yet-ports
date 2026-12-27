const std = @import("std");
const mem = @import("mem.zig");
const Random = @import("som.zig").Random;

/// Upstream's trees are arrays whose elements are arrays or null. An empty
/// slice stands for null.
const ArrayTree = struct {
    children: []ArrayTree,
};

pub const Storage = struct {
    arena: std.heap.ArenaAllocator,
    count: i32 = 0,
    leaf_sum: i32 = 0,

    pub fn init() Storage {
        return .{ .arena = mem.newArena() };
    }

    pub fn benchmark(self: *Storage) i32 {
        _ = self.arena.reset(.retain_capacity);
        const gpa = self.arena.allocator();

        var random: Random = .{};
        self.count = 0;
        self.leaf_sum = 0;
        _ = self.buildTreeDepth(gpa, 7, &random);
        return self.leaf_sum;
    }

    pub fn verifyResult(self: *Storage, result: i32) bool {
        return result == 22420 and self.count == 5461;
    }

    fn buildTreeDepth(self: *Storage, gpa: std.mem.Allocator, depth: i32, random: *Random) ArrayTree {
        self.count += 1;
        if (depth == 1) {
            const leaf = mem.newArray(gpa, ArrayTree, @intCast(@rem(random.next(), 10) + 1));
            @memset(leaf, .{ .children = &.{} });
            self.leaf_sum += @intCast(leaf.len);
            return .{ .children = leaf };
        }

        const arr = mem.newArray(gpa, ArrayTree, 4);
        for (arr) |*child| child.* = self.buildTreeDepth(gpa, depth - 1, random);
        return .{ .children = arr };
    }
};
