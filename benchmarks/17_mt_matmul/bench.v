module main

import sync

const mat_n = u64(1024)
const num_threads = 16

fn worker(r0 u64, r1 u64, ap &f64, bp &f64, cp &f64, mut wg sync.WaitGroup) {
	defer {
		wg.done()
	}
	n := mat_n
	unsafe {
		mut cp_m := cp
		for i := r0; i < r1; i++ {
			row_i := i * n
			for j := u64(0); j < n; j++ {
				cp_m[row_i + j] = 0.0
			}
			for k := u64(0); k < n; k++ {
				aik := ap[row_i + k]
				row_k := k * n
				for j := u64(0); j < n; j++ {
					cp_m[row_i + j] += aik * bp[row_k + j]
				}
			}
		}
	}
}

fn main() {
	n := mat_n
	nn := n * n
	mut a := []f64{len: int(nn)}
	mut b := []f64{len: int(nn)}
	mut c := []f64{len: int(nn)}

	unsafe {
		mut ap := &f64(a.data)
		mut bp := &f64(b.data)
		cp := &f64(c.data)
		for i := u64(0); i < n; i++ {
			for j := u64(0); j < n; j++ {
				ap[i * n + j] = (f64((i * 131 + j * 17) % 1024) - 512.0) / 512.0
				bp[i * n + j] = (f64((i * 37 + j * 97) % 1024) - 512.0) / 512.0
			}
		}

		mut wg := sync.new_waitgroup()
		wg.add(num_threads)
		rows_per := n / u64(num_threads)
		for t in 0 .. num_threads {
			r0 := u64(t) * rows_per
			spawn worker(r0, r0 + rows_per, ap, bp, cp, mut wg)
		}
		wg.wait()

		mut trace := 0.0
		for i := u64(0); i < n; i++ {
			trace += cp[i * n + i]
		}
		mut sample := 0.0
		for idx := u64(0); idx < nn; idx += 7 {
			sample += cp[idx]
		}

		tr := i64(trace * 1000000.0 + if trace < 0.0 { -0.5 } else { 0.5 })
		sp := i64(sample * 1000000.0 + if sample < 0.0 { -0.5 } else { 0.5 })
		println('RESULT=${tr}:${sp}')
	}
}
