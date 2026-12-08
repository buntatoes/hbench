const MAT_N: usize = 1024;
const THREADS: usize = 16;

fn matmul_block(r0: usize, r1: usize, a: &[f64], b: &[f64], c_block: &mut [f64]) {
    let n = MAT_N;
    for i in r0..r1 {
        let local_i = i - r0;
        let ci = &mut c_block[local_i * n..(local_i + 1) * n];
        let ai = &a[i * n..(i + 1) * n];
        for k in 0..n {
            let aik = ai[k];
            let bk = &b[k * n..(k + 1) * n];
            for j in 0..n {
                ci[j] += aik * bk[j];
            }
        }
    }
}

fn main() {
    let n = MAT_N;
    let nn = n * n;
    let mut a = vec![0.0f64; nn];
    let mut b = vec![0.0f64; nn];
    let mut c = vec![0.0f64; nn];

    for i in 0..n {
        for j in 0..n {
            a[i * n + j] = (((i * 131 + j * 17) % 1024) as f64 - 512.0) / 512.0;
            b[i * n + j] = (((i * 37 + j * 97) % 1024) as f64 - 512.0) / 512.0;
        }
    }

    let rows_per = n / THREADS;
    let a_ref = &a;
    let b_ref = &b;
    std::thread::scope(|s| {
        let handles: Vec<_> = c
            .chunks_exact_mut(rows_per * n)
            .enumerate()
            .map(|(t, c_block)| {
                let r0 = t * rows_per;
                let r1 = r0 + rows_per;
                s.spawn(move || matmul_block(r0, r1, a_ref, b_ref, c_block))
            })
            .collect();
        for h in handles {
            h.join().unwrap();
        }
    });

    let mut trace = 0.0f64;
    for i in 0..n {
        trace += c[i * n + i];
    }
    let mut sample = 0.0f64;
    let mut idx = 0usize;
    while idx < nn {
        sample += c[idx];
        idx += 7;
    }

    let tr = (trace * 1_000_000.0 + if trace < 0.0 { -0.5 } else { 0.5 }) as i64;
    let sp = (sample * 1_000_000.0 + if sample < 0.0 { -0.5 } else { 0.5 }) as i64;
    println!("RESULT={}:{}", tr, sp);
}
