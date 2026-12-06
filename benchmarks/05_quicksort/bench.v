module main

@[direct_array_access]
fn insertion_sort(mut a []u64, lo u64, hi u64) {
	unsafe {
		p := &u64(a.data)
		for i := lo + 1; i <= hi; i++ {
			key := p[i]
			mut j := i
			for j > lo && p[j - 1] > key {
				p[j] = p[j - 1]
				j--
			}
			p[j] = key
		}
	}
}

@[direct_array_access]
fn quicksort(mut a []u64, n u64) {
	if n <= 1 {
		return
	}
	mut stack_lo := [128]u64{}
	mut stack_hi := [128]u64{}
	mut sp := u64(0)
	stack_lo[sp] = 0
	stack_hi[sp] = n - 1
	sp++

	unsafe {
		p := &u64(a.data)
		for sp > 0 {
			sp--
			mut lo := stack_lo[sp]
			mut hi := stack_hi[sp]

			for hi > lo {
				if hi - lo <= 16 {
					insertion_sort(mut a, lo, hi)
					break
				}
				mid := lo + ((hi - lo) >> 1)
				if p[mid] < p[lo] {
					t := p[lo]
					p[lo] = p[mid]
					p[mid] = t
				}
				if p[hi] < p[lo] {
					t := p[lo]
					p[lo] = p[hi]
					p[hi] = t
				}
				if p[hi] < p[mid] {
					t := p[mid]
					p[mid] = p[hi]
					p[hi] = t
				}
				pivot := p[mid]

				mut i := lo
				mut j := hi
				for {
					for p[i] < pivot {
						i++
					}
					for p[j] > pivot {
						j--
					}
					if i >= j {
						break
					}
					t := p[i]
					p[i] = p[j]
					p[j] = t
					i++
					j--
				}

				if j - lo < hi - (j + 1) {
					if j + 1 < hi {
						stack_lo[sp] = j + 1
						stack_hi[sp] = hi
						sp++
					}
					hi = j
				} else {
					if lo < j {
						stack_lo[sp] = lo
						stack_hi[sp] = j
						sp++
					}
					lo = j + 1
				}
			}
		}
	}
}

fn main() {
	n := u64(2_000_000)
	mut a := []u64{len: int(n)}

	unsafe {
		p := &u64(a.data)
		mut s := u64(0x123456789ABCDEF0)
		for i := u64(0); i < n; i++ {
			s += u64(0x9E3779B97F4A7C15)
			mut z := s
			z = (z ^ (z >> 30)) * u64(0xBF58476D1CE4E5B9)
			z = (z ^ (z >> 27)) * u64(0x94D049BB133111EB)
			p[i] = z ^ (z >> 31)
		}
	}

	quicksort(mut a, n)

	mut ok := 1
	unsafe {
		p := &u64(a.data)
		for i := u64(1); i < n; i++ {
			if p[i - 1] > p[i] {
				ok = 0
				break
			}
		}
		println('RESULT=${ok}:${p[0]}:${p[n >> 1]}:${p[n - 1]}')
	}
}
