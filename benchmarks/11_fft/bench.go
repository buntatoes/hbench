package main

import (
	"fmt"
	"math"
)

const (
	fftN      = 262144
	fftPasses = 12
	pi        = 3.14159265358979323846
)

func fftInplace(re, im []float64) {
	n := len(re)
	j := 0
	for i := 1; i < n; i++ {
		bit := n >> 1
		for (j & bit) != 0 {
			j ^= bit
			bit >>= 1
		}
		j ^= bit
		if i < j {
			re[i], re[j] = re[j], re[i]
			im[i], im[j] = im[j], im[i]
		}
	}

	for length := 2; length <= n; length <<= 1 {
		half := length >> 1
		ang := -2.0 * pi / float64(length)
		wlenR := math.Cos(ang)
		wlenI := math.Sin(ang)
		for i := 0; i < n; i += length {
			wr := 1.0
			wi := 0.0
			for k := 0; k < half; k++ {
				u := i + k
				v := u + half
				vr := re[v]*wr - im[v]*wi
				vi := re[v]*wi + im[v]*wr
				ur := re[u]
				ui := im[u]
				re[u] = ur + vr
				im[u] = ui + vi
				re[v] = ur - vr
				im[v] = ui - vi
				nwr := wr*wlenR - wi*wlenI
				nwi := wr*wlenI + wi*wlenR
				wr = nwr
				wi = nwi
			}
		}
	}
}

func main() {
	re := make([]float64, fftN)
	im := make([]float64, fftN)

	sumR := 0.0
	sumI := 0.0
	for p := 0; p < fftPasses; p++ {
		for i := 0; i < fftN; i++ {
			v1 := (i*73 + p*31 + 19) & 1023
			v2 := (i*19 + p*97 + 7) & 1023
			re[i] = (float64(v1) - 512.0) / 512.0
			im[i] = (float64(v2) - 512.0) / 1024.0
		}
		fftInplace(re, im)
		for i := 0; i < fftN; i += 17 {
			sumR += re[i]
			sumI += im[i]
		}
	}

	adjR := 0.5
	if sumR < 0.0 {
		adjR = -0.5
	}
	adjI := 0.5
	if sumI < 0.0 {
		adjI = -0.5
	}
	qr := int64(sumR*100.0 + adjR)
	qi := int64(sumI*100.0 + adjI)
	fmt.Printf("RESULT=%d:%d\n", qr, qi)
}
