const WIDTH: usize = 4096;
const HEIGHT: usize = 4096;
const MAX_ITER: i32 = 256;
const THREADS: usize = 16;

fn run_rows(rows: Vec<(usize, &mut [u8])>) -> (u64, u64, u64) {
    let inv_w = 2.0f64 / (WIDTH as f64);
    let inv_h = 2.0f64 / (HEIGHT as f64);
    let mut inside: u64 = 0;
    let mut total_iters: u64 = 0;
    let mut xor_hash: u64 = 0;

    for (y, row) in rows {
        let ci = (y as f64) * inv_h - 1.0;
        let mut byte_acc: u8 = 0;
        let mut rh: u64 = 14695981039346656037u64 ^ (((y as u64) + 1).wrapping_mul(0x9E3779B97F4A7C15u64));
        for x in 0..WIDTH {
            let cr = (x as f64) * inv_w - 1.5;
            let mut zr = 0.0f64;
            let mut zi = 0.0f64;
            let mut iter = 0i32;
            while iter < MAX_ITER {
                let zr2 = zr * zr;
                let zi2 = zi * zi;
                if zr2 + zi2 > 4.0 {
                    break;
                }
                zi = 2.0 * zr * zi + ci;
                zr = zr2 - zi2 + cr;
                iter += 1;
            }
            total_iters += iter as u64;
            byte_acc <<= 1;
            if iter == MAX_ITER {
                byte_acc |= 1;
                inside += 1;
            }
            if (x & 7) == 7 {
                row[x >> 3] = byte_acc;
                rh = (rh ^ (byte_acc as u64)).wrapping_mul(1099511628211u64);
                byte_acc = 0;
            }
        }
        xor_hash ^= rh;
    }

    (inside, total_iters, xor_hash)
}

fn main() {
    let row_bytes = WIDTH >> 3;
    let mut img = vec![0u8; row_bytes * HEIGHT];

    let mut buckets: Vec<Vec<(usize, &mut [u8])>> = (0..THREADS).map(|_| Vec::new()).collect();
    for (y, row) in img.chunks_exact_mut(row_bytes).enumerate() {
        buckets[y % THREADS].push((y, row));
    }

    let mut inside: u64 = 0;
    let mut iters: u64 = 0;
    let mut hash: u64 = 0;

    std::thread::scope(|s| {
        let handles: Vec<_> = buckets
            .into_iter()
            .map(|b| s.spawn(move || run_rows(b)))
            .collect();
        for h in handles {
            let (ins, it, hs) = h.join().unwrap();
            inside += ins;
            iters += it;
            hash ^= hs;
        }
    });

    println!("RESULT={}:{}:{}", inside, iters, hash);
}
