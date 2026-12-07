fn run_mandelbrot(w: usize, h: usize, max_iter: i32) -> (u64, u64) {
    let row_bytes = w >> 3;
    let mut img = vec![0u8; row_bytes * h];
    let mut inside: u64 = 0;
    let inv_w = 2.0 / (w as f64);
    let inv_h = 2.0 / (h as f64);

    for y in 0..h {
        let ci = (y as f64) * inv_h - 1.0;
        let row = &mut img[y * row_bytes..(y + 1) * row_bytes];
        let mut byte_acc: u8 = 0;
        for x in 0..w {
            let cr = (x as f64) * inv_w - 1.5;
            let mut zr = 0.0f64;
            let mut zi = 0.0f64;
            let mut iter = 0i32;
            while iter < max_iter {
                let zr2 = zr * zr;
                let zi2 = zi * zi;
                if zr2 + zi2 > 4.0 {
                    break;
                }
                zi = 2.0 * zr * zi + ci;
                zr = zr2 - zi2 + cr;
                iter += 1;
            }
            byte_acc <<= 1;
            if iter == max_iter {
                byte_acc |= 1;
                inside += 1;
            }
            if (x & 7) == 7 {
                row[x >> 3] = byte_acc;
                byte_acc = 0;
            }
        }
    }

    let mut hash: u64 = 14695981039346656037;
    for &b in &img {
        hash = (hash ^ (b as u64)).wrapping_mul(1099511628211);
    }
    (inside, hash)
}

fn main() {
    let (inside, hash) = run_mandelbrot(2048, 2048, 256);
    println!("RESULT={}:{}", inside, hash);
}
