module main

fn run_sieve(limit u64) (u64, u64) {
	max_k := (limit - 1) >> 1
	nbytes := (max_k >> 3) + 1
	mut bits := []u8{len: int(nbytes)}

	unsafe {
		bp := &u8(bits.data)
		mut k := u64(1)
		for {
			p := (k << 1) + 1
			if p * p > limit {
				break
			}
			if ((bp[k >> 3] >> (k & 7)) & 1) == 0 {
				mut j := (p * p - 1) >> 1
				for j <= max_k {
					bp[j >> 3] |= u8(1 << (j & 7))
					j += p
				}
			}
			k++
		}

		mut count := u64(1)
		mut xsum := u64(2)
		for idx := u64(1); idx <= max_k; idx++ {
			if ((bp[idx >> 3] >> (idx & 7)) & 1) == 0 {
				count++
				xsum ^= u64((idx << 1) + 1)
			}
		}
		return count, xsum
	}
}

fn main() {
	count, xsum := run_sieve(100_000_000)
	println('RESULT=${count}:${xsum}')
}
