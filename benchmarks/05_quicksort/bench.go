package main

import "fmt"

func insertionSort(a []uint64, lo, hi int) {
	for i := lo + 1; i <= hi; i++ {
		key := a[i]
		j := i
		for j > lo && a[j-1] > key {
			a[j] = a[j-1]
			j--
		}
		a[j] = key
	}
}

func quicksort(a []uint64) {
	n := len(a)
	if n <= 1 {
		return
	}
	var stackLo [128]int
	var stackHi [128]int
	sp := 0
	stackLo[sp] = 0
	stackHi[sp] = n - 1
	sp++

	for sp > 0 {
		sp--
		lo := stackLo[sp]
		hi := stackHi[sp]

		for hi > lo {
			if hi-lo <= 16 {
				insertionSort(a, lo, hi)
				break
			}
			mid := lo + ((hi - lo) >> 1)
			if a[mid] < a[lo] {
				a[lo], a[mid] = a[mid], a[lo]
			}
			if a[hi] < a[lo] {
				a[lo], a[hi] = a[hi], a[lo]
			}
			if a[hi] < a[mid] {
				a[mid], a[hi] = a[hi], a[mid]
			}
			pivot := a[mid]

			i := lo
			j := hi
			for {
				for a[i] < pivot {
					i++
				}
				for a[j] > pivot {
					j--
				}
				if i >= j {
					break
				}
				a[i], a[j] = a[j], a[i]
				i++
				j--
			}

			if j-lo < hi-(j+1) {
				if j+1 < hi {
					stackLo[sp] = j + 1
					stackHi[sp] = hi
					sp++
				}
				hi = j
			} else {
				if lo < j {
					stackLo[sp] = lo
					stackHi[sp] = j
					sp++
				}
				lo = j + 1
			}
		}
	}
}

func main() {
	const n = 2000000
	a := make([]uint64, n)

	var s uint64 = 0x123456789ABCDEF0
	for i := 0; i < n; i++ {
		s += 0x9E3779B97F4A7C15
		z := s
		z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9
		z = (z ^ (z >> 27)) * 0x94D049BB133111EB
		a[i] = z ^ (z >> 31)
	}

	quicksort(a)

	ok := 1
	for i := 1; i < n; i++ {
		if a[i-1] > a[i] {
			ok = 0
			break
		}
	}

	fmt.Printf("RESULT=%d:%d:%d:%d\n", ok, a[0], a[n>>1], a[n-1])
}
