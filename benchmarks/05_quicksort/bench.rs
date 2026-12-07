fn insertion_sort(a: &mut [u64], lo: usize, hi: usize) {
    for i in (lo + 1)..=hi {
        let key = a[i];
        let mut j = i;
        while j > lo && a[j - 1] > key {
            a[j] = a[j - 1];
            j -= 1;
        }
        a[j] = key;
    }
}

fn quicksort(a: &mut [u64]) {
    let n = a.len();
    if n <= 1 {
        return;
    }
    let mut stack_lo = [0usize; 128];
    let mut stack_hi = [0usize; 128];
    let mut sp = 0usize;
    stack_lo[sp] = 0;
    stack_hi[sp] = n - 1;
    sp += 1;

    while sp > 0 {
        sp -= 1;
        let mut lo = stack_lo[sp];
        let mut hi = stack_hi[sp];

        while hi > lo {
            if hi - lo <= 16 {
                insertion_sort(a, lo, hi);
                break;
            }
            let mid = lo + ((hi - lo) >> 1);
            if a[mid] < a[lo] { a.swap(lo, mid); }
            if a[hi] < a[lo]  { a.swap(lo, hi); }
            if a[hi] < a[mid] { a.swap(mid, hi); }
            let pivot = a[mid];

            let mut i = lo;
            let mut j = hi;
            loop {
                while a[i] < pivot { i += 1; }
                while a[j] > pivot { j -= 1; }
                if i >= j {
                    break;
                }
                a.swap(i, j);
                i += 1;
                j -= 1;
            }

            if j - lo < hi - (j + 1) {
                if j + 1 < hi {
                    stack_lo[sp] = j + 1;
                    stack_hi[sp] = hi;
                    sp += 1;
                }
                hi = j;
            } else {
                if lo < j {
                    stack_lo[sp] = lo;
                    stack_hi[sp] = j;
                    sp += 1;
                }
                lo = j + 1;
            }
        }
    }
}

fn main() {
    let n = 2_000_000usize;
    let mut a = vec![0u64; n];
    let mut s: u64 = 0x123456789ABCDEF0;
    for slot in a.iter_mut() {
        s = s.wrapping_add(0x9E3779B97F4A7C15);
        let mut z = s;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D049BB133111EB);
        *slot = z ^ (z >> 31);
    }

    quicksort(&mut a);

    let mut ok = 1;
    for i in 1..n {
        if a[i - 1] > a[i] {
            ok = 0;
            break;
        }
    }
    println!("RESULT={}:{}:{}:{}", ok, a[0], a[n >> 1], a[n - 1]);
}
