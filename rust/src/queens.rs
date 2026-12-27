use crate::benchmark::Benchmark;

pub struct Queens {
    free_maxs: Box<[bool]>,
    free_rows: Box<[bool]>,
    free_mins: Box<[bool]>,
    queen_rows: Box<[i32]>,
    count: i32,
    checksum: i32,
}

impl Queens {
    pub fn new() -> Self {
        Queens {
            free_maxs: Box::default(),
            free_rows: Box::default(),
            free_mins: Box::default(),
            queen_rows: Box::default(),
            count: 0,
            checksum: 0,
        }
    }

    fn queens(&mut self) -> bool {
        self.free_rows = Box::new([true; 8]);
        self.free_maxs = Box::new([true; 16]);
        self.free_mins = Box::new([true; 16]);
        self.queen_rows = Box::new([-1; 8]);

        let result = self.place_queen(0);
        self.checksum =
            ((self.checksum * 31 + self.queen_rows[0]) * 31 + self.queen_rows[7]) & 65535;
        result
    }

    fn place_queen(&mut self, c: usize) -> bool {
        self.count += 1;
        for r in 0..8 {
            if self.get_row_column(r, c) {
                self.queen_rows[r] = c as i32;
                self.set_row_column(r, c, false);

                if c == 7 {
                    return true;
                }

                if self.place_queen(c + 1) {
                    return true;
                }
                self.set_row_column(r, c, true);
            }
        }
        false
    }

    fn get_row_column(&self, r: usize, c: usize) -> bool {
        self.free_rows[r] && self.free_maxs[c + r] && self.free_mins[c + 7 - r]
    }

    fn set_row_column(&mut self, r: usize, c: usize, v: bool) {
        self.free_rows[r] = v;
        self.free_maxs[c + r] = v;
        self.free_mins[c + 7 - r] = v;
    }
}

impl Benchmark for Queens {
    type Output = bool;

    fn benchmark(&mut self) -> bool {
        self.count = 0;
        self.checksum = 0;
        let mut result = true;
        for _ in 0..10 {
            result = result && self.queens();
        }
        result
    }

    fn verify_result(&self, result: bool) -> bool {
        result && self.count == 1130 && self.checksum == 20884
    }
}
