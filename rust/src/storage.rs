use crate::benchmark::Benchmark;
use crate::som::Random;

/// A fixed-size array whose slots are empty or hold another such array.
struct ArrayTree {
    slots: Box<[Option<ArrayTree>]>,
}

impl ArrayTree {
    fn new(length: usize) -> Self {
        ArrayTree {
            slots: (0..length).map(|_| None).collect(),
        }
    }
}

pub struct Storage {
    count: i32,
    leaf_sum: i32,
}

impl Storage {
    pub fn new() -> Self {
        Storage {
            count: 0,
            leaf_sum: 0,
        }
    }

    fn build_tree_depth(&mut self, depth: i32, random: &mut Random) -> ArrayTree {
        self.count += 1;
        if depth == 1 {
            let leaf = ArrayTree::new((random.next() % 10 + 1) as usize);
            self.leaf_sum += leaf.slots.len() as i32;
            return leaf;
        }
        let mut arr = ArrayTree::new(4);
        for slot in &mut arr.slots {
            *slot = Some(self.build_tree_depth(depth - 1, random));
        }
        arr
    }
}

impl Benchmark for Storage {
    type Output = i32;

    fn benchmark(&mut self) -> i32 {
        let mut random = Random::new();
        self.count = 0;
        self.leaf_sum = 0;
        self.build_tree_depth(7, &mut random);
        self.leaf_sum
    }

    fn verify_result(&self, result: i32) -> bool {
        result == 22420 && self.count == 5461
    }
}
