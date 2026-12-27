pub const Queens = struct {
    free_maxs: [16]bool = undefined,
    free_rows: [8]bool = undefined,
    free_mins: [16]bool = undefined,
    queen_rows: [8]i32 = undefined,
    count: i32 = 0,
    checksum: i32 = 0,

    pub fn init() Queens {
        return .{};
    }

    pub fn benchmark(self: *Queens) bool {
        self.count = 0;
        self.checksum = 0;
        var result = true;
        for (0..10) |_| result = result and self.queens();
        return result;
    }

    pub fn verifyResult(self: *Queens, result: bool) bool {
        return result and self.count == 1130 and self.checksum == 20884;
    }

    fn queens(self: *Queens) bool {
        self.free_rows = @splat(true);
        self.free_maxs = @splat(true);
        self.free_mins = @splat(true);
        self.queen_rows = @splat(-1);

        const result = self.placeQueen(0);
        self.checksum =
            ((self.checksum * 31 + self.queen_rows[0]) * 31 + self.queen_rows[7]) & 65535;
        return result;
    }

    fn placeQueen(self: *Queens, c: usize) bool {
        self.count += 1;
        for (0..8) |r| {
            if (self.getRowColumn(r, c)) {
                self.queen_rows[r] = @intCast(c);
                self.setRowColumn(r, c, false);

                if (c == 7) return true;
                if (self.placeQueen(c + 1)) return true;

                self.setRowColumn(r, c, true);
            }
        }
        return false;
    }

    fn getRowColumn(self: *const Queens, r: usize, c: usize) bool {
        return self.free_rows[r] and self.free_maxs[c + r] and self.free_mins[c + 7 - r];
    }

    fn setRowColumn(self: *Queens, r: usize, c: usize, v: bool) void {
        self.free_rows[r] = v;
        self.free_maxs[c + r] = v;
        self.free_mins[c + 7 - r] = v;
    }
};
