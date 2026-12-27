pub const Permute = struct {
    count: i32 = 0,
    checksum: i32 = 0,
    v: [7]i32 = undefined,

    pub fn init() Permute {
        return .{};
    }

    pub fn benchmark(self: *Permute) i32 {
        self.count = 0;
        self.checksum = 0;
        self.v = .{ 0, 1, 2, 3, 4, 5, 6 };
        self.permute(7);
        return self.checksum;
    }

    pub fn verifyResult(self: *Permute, result: i32) bool {
        return result == 720 and self.count == 8660;
    }

    fn permute(self: *Permute, n: usize) void {
        self.count += 1;
        if (n != 1) {
            self.permute(n - 1);
            var i = n - 1;
            while (i > 0) {
                i -= 1;
                self.swap(n - 1, i);
                self.permute(n - 1);
                self.swap(n - 1, i);
            }
        } else {
            self.checksum = (self.checksum * 31 + self.v[0]) & 65535;
        }
    }

    fn swap(self: *Permute, i: usize, j: usize) void {
        const tmp = self.v[i];
        self.v[i] = self.v[j];
        self.v[j] = tmp;
    }
};
