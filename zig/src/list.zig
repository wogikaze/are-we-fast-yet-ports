const std = @import("std");
const mem = @import("mem.zig");

const Element = struct {
    val: i32,
    next: ?*Element,

    fn sum(self: *const Element) i32 {
        const next = self.next orelse return self.val;
        return self.val + next.sum();
    }

    fn length(self: *const Element) i32 {
        const next = self.next orelse return 1;
        return 1 + next.length();
    }
};

pub const List = struct {
    arena: std.heap.ArenaAllocator,
    tak_count: i32 = 0,

    pub fn init() List {
        return .{ .arena = mem.newArena() };
    }

    pub fn benchmark(self: *List) i32 {
        _ = self.arena.reset(.retain_capacity);
        const gpa = self.arena.allocator();

        self.tak_count = 0;
        const result = self.tak(makeList(gpa, 15), makeList(gpa, 10), makeList(gpa, 6)).?;
        return result.length() + result.sum();
    }

    fn makeList(gpa: std.mem.Allocator, length: i32) ?*Element {
        if (length == 0) return null;
        return mem.new(gpa, Element{ .val = length, .next = makeList(gpa, length - 1) });
    }

    fn isShorterThan(x: ?*Element, y: ?*Element) bool {
        var x_tail = x;
        var y_tail = y;
        while (y_tail) |yt| {
            const xt = x_tail orelse return true;
            x_tail = xt.next;
            y_tail = yt.next;
        }
        return false;
    }

    fn tak(self: *List, x: ?*Element, y: ?*Element, z: ?*Element) ?*Element {
        self.tak_count += 1;
        if (isShorterThan(y, x)) {
            return self.tak(
                self.tak(x.?.next, y, z),
                self.tak(y.?.next, z, x),
                self.tak(z.?.next, x, y),
            );
        }
        return z;
    }

    pub fn verifyResult(self: *List, result: i32) bool {
        return result == 65 and self.tak_count == 2809;
    }
};
