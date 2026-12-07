fn run_matmul(n: usize) -> (i64, i64) {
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

    for i in 0..n {
        let ci = &mut c[i * n..(i + 1) * n];
        for k in 0..n {
            let aik = a[i * n + k];
            let bk = &b[k * n..(k + 1) * n];
            for j in 0..n {
                ci[j] += aik * bk[j];
            }
        }
    }

    let mut trace = 0.0f64;
    for i in 0..n {
        trace += c[i * n + i];
    }
    let mut sample = 0.0f64;
    let mut idx = 0;
    while idx < nn {
        sample += c[idx];
        idx += 7;
    }

    let tr = (trace * 1_000_000.0 + if trace < 0.0 { -0.5 } else { 0.5 }) as i64;
    let sp = (sample * 1_000_000.0 + if sample < 0.0 { -0.5 } else { 0.5 }) as i64;
    (tr, sp)
}

fn main() {
    let (tr, sp) = run_matmul(512);
    println!("RESULT={}:{}", tr, sp);
}
