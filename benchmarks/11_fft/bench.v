module main

import math

const fft_n = u64(262144)
const fft_passes = u64(12)
const pi_val = 3.14159265358979323846

@[direct_array_access]
fn fft_inplace(mut re []f64, mut im []f64, n u64) {
	unsafe {
		rp := &f64(re.data)
		ip := &f64(im.data)
		mut j := u64(0)
		for i := u64(1); i < n; i++ {
			mut bit := n >> 1
			for (j & bit) != 0 {
				j ^= bit
				bit >>= 1
			}
			j ^= bit
			if i < j {
				tr := rp[i]
				rp[i] = rp[j]
				rp[j] = tr
				ti := ip[i]
				ip[i] = ip[j]
				ip[j] = ti
			}
		}

		mut length := u64(2)
		for length <= n {
			half := length >> 1
			ang := -2.0 * pi_val / f64(length)
			wlen_r := math.cos(ang)
			wlen_i := math.sin(ang)
			mut i := u64(0)
			for i < n {
				mut wr := 1.0
				mut wi := 0.0
				for k := u64(0); k < half; k++ {
					u := i + k
					v := u + half
					vr := rp[v] * wr - ip[v] * wi
					vi := rp[v] * wi + ip[v] * wr
					ur := rp[u]
					ui := ip[u]
					rp[u] = ur + vr
					ip[u] = ui + vi
					rp[v] = ur - vr
					ip[v] = ui - vi
					nwr := wr * wlen_r - wi * wlen_i
					nwi := wr * wlen_i + wi * wlen_r
					wr = nwr
					wi = nwi
				}
				i += length
			}
			length <<= 1
		}
	}
}

fn main() {
	mut re := []f64{len: int(fft_n)}
	mut im := []f64{len: int(fft_n)}
	mut sum_r := 0.0
	mut sum_i := 0.0

	unsafe {
		rp := &f64(re.data)
		ip := &f64(im.data)
		for p := u64(0); p < fft_passes; p++ {
			for i := u64(0); i < fft_n; i++ {
				v1 := (i * 73 + p * 31 + 19) & 1023
				v2 := (i * 19 + p * 97 + 7) & 1023
				rp[i] = (f64(v1) - 512.0) / 512.0
				ip[i] = (f64(v2) - 512.0) / 1024.0
			}
			fft_inplace(mut re, mut im, fft_n)
			mut i := u64(0)
			for i < fft_n {
				sum_r += rp[i]
				sum_i += ip[i]
				i += 17
			}
		}
	}

	ar := if sum_r < 0.0 { -0.5 } else { 0.5 }
	ai := if sum_i < 0.0 { -0.5 } else { 0.5 }
	qr := i64(sum_r * 100.0 + ar)
	qi := i64(sum_i * 100.0 + ai)
	println('RESULT=${qr}:${qi}')
}
