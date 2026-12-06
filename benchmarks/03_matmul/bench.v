module main

fn run_matmul(n u64) (i64, i64) {
	nn := n * n
	mut a := []f64{len: int(nn)}
	mut b := []f64{len: int(nn)}
	mut c := []f64{len: int(nn)}

	unsafe {
		ap := &f64(a.data)
		bp := &f64(b.data)
		cp := &f64(c.data)

		for i := u64(0); i < n; i++ {
			for j := u64(0); j < n; j++ {
				ap[i * n + j] = (f64((i * 131 + j * 17) % 1024) - 512.0) / 512.0
				bp[i * n + j] = (f64((i * 37 + j * 97) % 1024) - 512.0) / 512.0
			}
		}

		for i := u64(0); i < n; i++ {
			row_i := i * n
			for k := u64(0); k < n; k++ {
				aik := ap[row_i + k]
				row_k := k * n
				for j := u64(0); j < n; j++ {
					cp[row_i + j] += aik * bp[row_k + j]
				}
			}
		}

		mut trace := 0.0
		for i := u64(0); i < n; i++ {
			trace += cp[i * n + i]
		}
		mut sample := 0.0
		for idx := u64(0); idx < nn; idx += 7 {
			sample += cp[idx]
		}

		tr := i64(trace * 1_000_000.0 + if trace < 0.0 { -0.5 } else { 0.5 })
		sp := i64(sample * 1_000_000.0 + if sample < 0.0 { -0.5 } else { 0.5 })
		return tr, sp
	}
}

fn main() {
	tr, sp := run_matmul(512)
	println('RESULT=${tr}:${sp}')
}
