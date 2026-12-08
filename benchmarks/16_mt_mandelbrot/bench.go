package main

import (
	"fmt"
	"sync"
)

const (
	width      = 4096
	height     = 4096
	maxIter    = 256
	numThreads = 16
)

type workerOut struct {
	inside uint64
	iters  uint64
	hash   uint64
}

func main() {
	rowBytes := width >> 3
	img := make([]byte, rowBytes*height)
	outs := make([]workerOut, numThreads)

	var wg sync.WaitGroup
	wg.Add(numThreads)
	invW := 2.0 / float64(width)
	invH := 2.0 / float64(height)

	for t := 0; t < numThreads; t++ {
		go func(tid int) {
			defer wg.Done()
			var inside, totalIters, xorHash uint64
			for y := tid; y < height; y += numThreads {
				ci := float64(y)*invH - 1.0
				rowOff := y * rowBytes
				var byteAcc byte
				rh := uint64(14695981039346656037) ^ (uint64(y+1) * 0x9E3779B97F4A7C15)
				for x := 0; x < width; x++ {
					cr := float64(x)*invW - 1.5
					zr, zi := 0.0, 0.0
					iter := 0
					for iter < maxIter {
						zr2 := zr * zr
						zi2 := zi * zi
						if zr2+zi2 > 4.0 {
							break
						}
						zi = 2.0*zr*zi + ci
						zr = zr2 - zi2 + cr
						iter++
					}
					totalIters += uint64(iter)
					byteAcc <<= 1
					if iter == maxIter {
						byteAcc |= 1
						inside++
					}
					if (x & 7) == 7 {
						img[rowOff+(x>>3)] = byteAcc
						rh = (rh ^ uint64(byteAcc)) * 1099511628211
						byteAcc = 0
					}
				}
				xorHash ^= rh
			}
			outs[tid] = workerOut{inside: inside, iters: totalIters, hash: xorHash}
		}(t)
	}
	wg.Wait()

	var inside, iters, hash uint64
	for i := 0; i < numThreads; i++ {
		inside += outs[i].inside
		iters += outs[i].iters
		hash ^= outs[i].hash
	}
	fmt.Printf("RESULT=%d:%d:%d\n", inside, iters, hash)
}
