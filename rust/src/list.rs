use crate::benchmark::Benchmark;

struct Element {
    val: i32,
    next: Option<Box<Element>>,
}

impl Element {
    fn sum(&self) -> i32 {
        match &self.next {
            None => self.val,
            Some(next) => self.val + next.sum(),
        }
    }

    fn length(&self) -> i32 {
        match &self.next {
            None => 1,
            Some(next) => 1 + next.length(),
        }
    }
}

type ListRef<'a> = Option<&'a Element>;

pub struct List {
    tak_count: i32,
}

impl List {
    pub fn new() -> Self {
        List { tak_count: 0 }
    }

    fn make_list(length: i32) -> Option<Box<Element>> {
        if length == 0 {
            return None;
        }
        Some(Box::new(Element {
            val: length,
            next: Self::make_list(length - 1),
        }))
    }

    fn is_shorter_than(x: ListRef, y: ListRef) -> bool {
        let mut x_tail = x;
        let mut y_tail = y;

        while let Some(y) = y_tail {
            let Some(x) = x_tail else {
                return true;
            };
            x_tail = x.next.as_deref();
            y_tail = y.next.as_deref();
        }
        false
    }

    fn tak<'a>(&mut self, x: ListRef<'a>, y: ListRef<'a>, z: ListRef<'a>) -> ListRef<'a> {
        fn next<'a>(list: ListRef<'a>) -> ListRef<'a> {
            list.expect("list is empty").next.as_deref()
        }

        self.tak_count += 1;
        if Self::is_shorter_than(y, x) {
            let a = self.tak(next(x), y, z);
            let b = self.tak(next(y), z, x);
            let c = self.tak(next(z), x, y);
            return self.tak(a, b, c);
        }
        z
    }
}

impl Benchmark for List {
    type Output = i32;

    fn benchmark(&mut self) -> i32 {
        self.tak_count = 0;
        let x = Self::make_list(15);
        let y = Self::make_list(10);
        let z = Self::make_list(6);
        let result = self
            .tak(x.as_deref(), y.as_deref(), z.as_deref())
            .expect("result is empty");
        result.length() + result.sum()
    }

    fn verify_result(&self, result: i32) -> bool {
        65 == result && 2809 == self.tak_count
    }
}
