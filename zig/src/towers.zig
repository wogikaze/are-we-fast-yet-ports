const std = @import("std");
const fatal = std.process.fatal;
const mem = @import("mem.zig");

const TowersDisk = struct {
    size: i32,
    next: ?*TowersDisk = null,

    fn pileSize(self: *const TowersDisk) i32 {
        const next = self.next orelse return 1;
        return 1 + next.pileSize();
    }
};

pub const Towers = struct {
    arena: std.heap.ArenaAllocator,
    piles: [3]?*TowersDisk = undefined,
    moves_done: i32 = 0,

    pub fn init() Towers {
        return .{ .arena = mem.newArena() };
    }

    pub fn benchmark(self: *Towers) i32 {
        _ = self.arena.reset(.retain_capacity);

        self.piles = @splat(null);
        self.buildTowerAt(0, 13);
        self.moves_done = 0;
        self.moveDisks(13, 0, 1);
        return self.moves_done;
    }

    pub fn verifyResult(self: *Towers, result: i32) bool {
        const pile = self.piles[1] orelse return false;
        return result == 8191 and
            self.piles[0] == null and
            pile.pileSize() == 13 and
            self.piles[2] == null;
    }

    fn pushDisk(self: *Towers, disk: *TowersDisk, pile: usize) void {
        const top = self.piles[pile];
        if (top) |t| {
            if (disk.size >= t.size) fatal("Cannot put a big disk on a smaller one", .{});
        }
        disk.next = top;
        self.piles[pile] = disk;
    }

    fn popDiskFrom(self: *Towers, pile: usize) *TowersDisk {
        const top = self.piles[pile] orelse
            fatal("Attempting to remove a disk from an empty pile", .{});
        self.piles[pile] = top.next;
        top.next = null;
        return top;
    }

    fn moveTopDisk(self: *Towers, from_pile: usize, to_pile: usize) void {
        self.pushDisk(self.popDiskFrom(from_pile), to_pile);
        self.moves_done += 1;
    }

    fn buildTowerAt(self: *Towers, pile: usize, disks: i32) void {
        const gpa = self.arena.allocator();
        var i = disks;
        while (i > 0) : (i -= 1) self.pushDisk(mem.new(gpa, TowersDisk{ .size = i }), pile);
    }

    fn moveDisks(self: *Towers, disks: i32, from_pile: usize, to_pile: usize) void {
        if (disks == 1) {
            self.moveTopDisk(from_pile, to_pile);
        } else {
            const other_pile = 3 - from_pile - to_pile;
            self.moveDisks(disks - 1, from_pile, other_pile);
            self.moveTopDisk(from_pile, to_pile);
            self.moveDisks(disks - 1, other_pile, to_pile);
        }
    }
};
