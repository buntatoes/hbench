package main

import (
	"fmt"
	"sync"
)

const (
	matN       = 1024
	numThreads = 16
)

func main() {
	n := matN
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

	var wg sync.WaitGroup
	wg.Add(numThreads)
	rowsPer := n / numThreads
	for t := 0; t < numThreads; t++ {
		r0 := t * rowsPer
		r1 := r0 + rowsPer
		go func(startRow, endRow int) {
			defer wg.Done()
			for i := startRow; i < endRow; i++ {
				ci := c[i*n : (i+1)*n]
				ai := a[i*n : (i+1)*n]
				for k := 0; k < n; k++ {
					aik := ai[k]
					bk := b[k*n : (k+1)*n]
					for j := 0; j < n; j++ {
						ci[j] += aik * bk[j]
					}
				}
			}
		}(r0, r1)
	}
	wg.Wait()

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
	fmt.Printf("RESULT=%d:%d\n", int64(trace*1000000.0+trAdj), int64(sample*1000000.0+spAdj))
}
