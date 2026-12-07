package main

import "fmt"

func runSieve(limit int) (uint64, uint64) {
	maxK := (limit - 1) >> 1
	nbytes := (maxK >> 3) + 1
	bits := make([]byte, nbytes)

	for k := 1; ; k++ {
		p := (k << 1) + 1
		if p*p > limit {
			break
		}
		if (bits[k>>3]>>uint(k&7))&1 == 0 {
			for j := (p*p - 1) >> 1; j <= maxK; j += p {
				bits[j>>3] |= byte(1 << uint(j&7))
			}
		}
	}

	var count uint64 = 1
	var xsum uint64 = 2
	for k := 1; k <= maxK; k++ {
		if (bits[k>>3]>>uint(k&7))&1 == 0 {
			count++
			xsum ^= uint64((k << 1) + 1)
		}
	}

	return count, xsum
}

func main() {
	count, xsum := runSieve(100000000)
	fmt.Printf("RESULT=%d:%d\n", count, xsum)
}
