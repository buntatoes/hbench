package main

import "fmt"

func runMandelbrot(w, h, maxIter int) (uint64, uint64) {
	rowBytes := w >> 3
	img := make([]byte, rowBytes*h)

	var inside uint64
	invW := 2.0 / float64(w)
	invH := 2.0 / float64(h)

	for y := 0; y < h; y++ {
		ci := float64(y)*invH - 1.0
		row := img[y*rowBytes : (y+1)*rowBytes]
		var byteAcc byte
		for x := 0; x < w; x++ {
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
			byteAcc <<= 1
			if iter == maxIter {
				byteAcc |= 1
				inside++
			}
			if (x & 7) == 7 {
				row[x>>3] = byteAcc
				byteAcc = 0
			}
		}
	}

	var hash uint64 = 14695981039346656037
	for _, b := range img {
		hash = (hash ^ uint64(b)) * 1099511628211
	}

	return inside, hash
}

func main() {
	inside, hash := runMandelbrot(2048, 2048, 256)
	fmt.Printf("RESULT=%d:%d\n", inside, hash)
}
