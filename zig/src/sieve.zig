pub const Sieve = struct {
    pub fn init() Sieve {
        return .{};
    }

    pub fn benchmark(_: *Sieve) i32 {
        var flags: [5000]bool = @splat(true);
        return sieve(&flags, 5000);
    }

    fn sieve(flags: []bool, size: usize) i32 {
        var prime_count: i32 = 0;

        var i: usize = 2;
        while (i <= size) : (i += 1) {
            if (flags[i - 1]) {
                prime_count += 1;
                var k = i + i;
                while (k <= size) : (k += i) flags[k - 1] = false;
            }
        }
        return prime_count;
    }

    pub fn verifyResult(_: *Sieve, result: i32) bool {
        return result == 669;
    }
};
