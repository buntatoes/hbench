#[inline]
fn mix64(mut x: u64) -> u64 {
    x = x.wrapping_add(0x9E3779B97F4A7C15);
    x = (x ^ (x >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
    x = (x ^ (x >> 27)).wrapping_mul(0x94D049BB133111EB);
    x ^ (x >> 31)
}

struct HashMap {
    keys: Vec<u64>,
    vals: Vec<u64>,
    states: Vec<u8>,
    cap: usize,
    count: usize,
    used: usize,
}

impl HashMap {
    fn new(cap: usize) -> Self {
        Self {
            keys: vec![0u64; cap],
            vals: vec![0u64; cap],
            states: vec![0u8; cap],
            cap,
            count: 0,
            used: 0,
        }
    }

    fn rehash(&mut self, new_cap: usize) {
        let old_keys = std::mem::replace(&mut self.keys, vec![0u64; new_cap]);
        let old_vals = std::mem::replace(&mut self.vals, vec![0u64; new_cap]);
        let old_states = std::mem::replace(&mut self.states, vec![0u8; new_cap]);
        let ocap = self.cap;
        self.cap = new_cap;
        self.count = 0;
        self.used = 0;
        for i in 0..ocap {
            if old_states[i] == 1 {
                self.put(old_keys[i], old_vals[i]);
            }
        }
    }

    fn put(&mut self, key: u64, val: u64) {
        if (self.used + 1) * 10 >= self.cap * 7 {
            let next_cap = if self.count * 2 < self.cap { self.cap } else { self.cap * 2 };
            self.rehash(next_cap);
        }
        let mask = self.cap - 1;
        let mut idx = (mix64(key) as usize) & mask;
        let mut first_tomb = usize::MAX;
        loop {
            let st = self.states[idx];
            if st == 0 {
                let target = if first_tomb != usize::MAX { first_tomb } else { idx };
                if first_tomb == usize::MAX {
                    self.used += 1;
                }
                self.keys[target] = key;
                self.vals[target] = val;
                self.states[target] = 1;
                self.count += 1;
                return;
            }
            if st == 1 && self.keys[idx] == key {
                self.vals[idx] = val;
                return;
            }
            if st == 2 && first_tomb == usize::MAX {
                first_tomb = idx;
            }
            idx = (idx + 1) & mask;
        }
    }

    fn get(&self, key: u64) -> Option<u64> {
        let mask = self.cap - 1;
        let mut idx = (mix64(key) as usize) & mask;
        loop {
            let st = self.states[idx];
            if st == 0 {
                return None;
            }
            if st == 1 && self.keys[idx] == key {
                return Some(self.vals[idx]);
            }
            idx = (idx + 1) & mask;
        }
    }

    fn del(&mut self, key: u64) -> bool {
        let mask = self.cap - 1;
        let mut idx = (mix64(key) as usize) & mask;
        loop {
            let st = self.states[idx];
            if st == 0 {
                return false;
            }
            if st == 1 && self.keys[idx] == key {
                self.states[idx] = 2;
                self.count -= 1;
                return true;
            }
            idx = (idx + 1) & mask;
        }
    }
}

fn main() {
    let mut m = HashMap::new(16);
    for i in 0..1_500_000u64 {
        m.put(mix64(i + 1), i * 3 + 7);
    }
    for i in 0..500_000u64 {
        m.del(mix64(i + 1));
    }
    for i in 1_500_000..2_000_000u64 {
        m.put(mix64(i + 1), i * 3 + 7);
    }

    let mut found: u64 = 0;
    let mut vsum: u64 = 0;
    for i in 0..2_000_000u64 {
        if let Some(v) = m.get(mix64(i + 1)) {
            found += 1;
            vsum = vsum.wrapping_add(v);
        }
    }
    println!("RESULT={}:{}:{}", m.count, found, vsum);
}
