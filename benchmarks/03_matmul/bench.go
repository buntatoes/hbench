package main

import "fmt"

func runMatmul(n int) (int64, int64) {
	nn := n * n
	a := make([]float64, nn)
	b := make([]float64, nn)
	c := make([]float64, nn)

	for i := 0; i < n; i++ {
		for j := 0; j < n; j++ {
			a[i*n+j] = (float64((i*131+j*17)%1024) - 512.0) / 512.0
			b[i*n+j] = (float64((i*37+j*97)%1024) - 512.0) / 512.0
		}
	}

	for i := 0; i < n; i++ {
		ci := c[i*n : i*n+n]
		for k := 0; k < n; k++ {
			aik := a[i*n+k]
			bk := b[k*n : k*n+n]
			for j := 0; j < n; j++ {
				ci[j] += aik * bk[j]
			}
		}
	}

	trace := 0.0
	for i := 0; i < n; i++ {
		trace += c[i*n+i]
	}
	sample := 0.0
	for idx := 0; idx < nn; idx += 7 {
		sample += c[idx]
	}

	trAdj := 0.5
	if trace < 0.0 {
		trAdj = -0.5
	}
	spAdj := 0.5
	if sample < 0.0 {
		spAdj = -0.5
	}
	return int64(trace*1000000.0 + trAdj), int64(sample*1000000.0 + spAdj)
}

func main() {
	tr, sp := runMatmul(512)
	fmt.Printf("RESULT=%d:%d\n", tr, sp)
}
