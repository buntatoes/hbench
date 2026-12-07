const FFT_N: usize = 262_144;
const FFT_PASSES: usize = 12;
const PI: f64 = 3.14159265358979323846;

fn fft_inplace(re: &mut [f64], im: &mut [f64], n: usize) {
    let mut j: usize = 0;
    for i in 1..n {
        let mut bit = n >> 1;
        while (j & bit) != 0 {
            j ^= bit;
            bit >>= 1;
        }
        j ^= bit;
        if i < j {
            re.swap(i, j);
            im.swap(i, j);
        }
    }

    let mut len: usize = 2;
    while len <= n {
        let half = len >> 1;
        let ang = -2.0 * PI / (len as f64);
        let wlen_r = ang.cos();
        let wlen_i = ang.sin();
        let mut i: usize = 0;
        while i < n {
            let mut wr = 1.0f64;
            let mut wi = 0.0f64;
            for k in 0..half {
                let u = i + k;
                let v = u + half;
                let vr = re[v] * wr - im[v] * wi;
                let vi = re[v] * wi + im[v] * wr;
                let ur = re[u];
                let ui = im[u];
                re[u] = ur + vr;
                im[u] = ui + vi;
                re[v] = ur - vr;
                im[v] = ui - vi;
                let nwr = wr * wlen_r - wi * wlen_i;
                let nwi = wr * wlen_i + wi * wlen_r;
                wr = nwr;
                wi = nwi;
            }
            i += len;
        }
        len <<= 1;
    }
}

fn main() {
    let mut re = vec![0.0f64; FFT_N];
    let mut im = vec![0.0f64; FFT_N];

    let mut sum_r = 0.0f64;
    let mut sum_i = 0.0f64;
    for p in 0..FFT_PASSES {
        for i in 0..FFT_N {
            let v1 = (i * 73 + p * 31 + 19) & 1023;
            let v2 = (i * 19 + p * 97 + 7) & 1023;
            re[i] = ((v1 as f64) - 512.0) / 512.0;
            im[i] = ((v2 as f64) - 512.0) / 1024.0;
        }
        fft_inplace(&mut re, &mut im, FFT_N);
        let mut i = 0;
        while i < FFT_N {
            sum_r += re[i];
            sum_i += im[i];
            i += 17;
        }
    }

    let qr = (sum_r * 100.0 + if sum_r < 0.0 { -0.5 } else { 0.5 }) as i64;
    let qi = (sum_i * 100.0 + if sum_i < 0.0 { -0.5 } else { 0.5 }) as i64;
    println!("RESULT={}:{}", qr, qi);
}
