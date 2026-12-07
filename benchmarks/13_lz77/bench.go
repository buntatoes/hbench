package main

import (
	"bytes"
	"fmt"
	"os"
)

const (
	corpusLen = 16 * 1024 * 1024
	hashSize  = 65536
	maxDist   = 32767
	maxMatch  = 131
)

func loadU32LE(b []byte, off int) uint32 {
	return uint32(b[off]) | uint32(b[off+1])<<8 | uint32(b[off+2])<<16 | uint32(b[off+3])<<24
}

func hash4(v uint32) uint32 {
	return (v * 2654435761) >> 16
}

func lz77Compress(src, dst []byte) int {
	n := len(src)
	ht := make([]uint32, hashSize)
	for i := range ht {
		ht[i] = 0xFFFFFFFF
	}

	ip := 0
	op := 0
	litStart := 0

	for ip+4 <= n {
		h := hash4(loadU32LE(src, ip))
		cand := ht[h]
		ht[h] = uint32(ip)

		bestLen := 0
		bestDist := 0
		if cand != 0xFFFFFFFF && ip > int(cand) && (ip-int(cand)) <= maxDist {
			cPos := int(cand)
			dist := ip - cPos
			maxL := n - ip
			if maxL > maxMatch {
				maxL = maxMatch
			}
			mlen := 0
			for mlen < maxL && src[cPos+mlen] == src[ip+mlen] {
				mlen++
			}
			if mlen >= 4 {
				bestLen = mlen
				bestDist = dist
			}
		}

		if bestLen >= 4 {
			for litStart < ip {
				chunk := ip - litStart
				if chunk > 128 {
					chunk = 128
				}
				dst[op] = byte(chunk - 1)
				op++
				copy(dst[op:op+chunk], src[litStart:litStart+chunk])
				op += chunk
				litStart += chunk
			}
			dst[op] = byte(128 + (bestLen - 4))
			dst[op+1] = byte(bestDist & 0xFF)
			dst[op+2] = byte((bestDist >> 8) & 0xFF)
			op += 3

			nextIP := ip + bestLen
			for cur := ip + 1; cur < nextIP && cur+4 <= n; cur++ {
				ht[hash4(loadU32LE(src, cur))] = uint32(cur)
			}
			ip = nextIP
			litStart = ip
		} else {
			ip++
		}
	}

	for litStart < n {
		chunk := n - litStart
		if chunk > 128 {
			chunk = 128
		}
		dst[op] = byte(chunk - 1)
		op++
		copy(dst[op:op+chunk], src[litStart:litStart+chunk])
		op += chunk
		litStart += chunk
	}

	return op
}

func lz77Decompress(src, dst []byte) int {
	compLen := len(src)
	ip := 0
	op := 0
	for ip < compLen {
		tag := src[ip]
		ip++
		if tag < 128 {
			length := int(tag) + 1
			copy(dst[op:op+length], src[ip:ip+length])
			ip += length
			op += length
		} else {
			length := int(tag-128) + 4
			dist := int(src[ip]) | (int(src[ip+1]) << 8)
			ip += 2
			matchPos := op - dist
			for k := 0; k < length; k++ {
				dst[op+k] = dst[matchPos+k]
			}
			op += length
		}
	}
	return op
}

func main() {
	src := make([]byte, corpusLen)
	comp := make([]byte, corpusLen+corpusLen/32+64)
	dec := make([]byte, corpusLen)

	const phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
	plen := len(phrase)
	var rng uint64 = 0x123456789ABCDEF0
	pos := 0
	for pos < corpusLen {
		rng += 0x9E3779B97F4A7C15
		z := rng
		z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9
		z = (z ^ (z >> 27)) * 0x94D049BB133111EB
		z = z ^ (z >> 31)
		if (z & 3) != 0 {
			take := corpusLen - pos
			if take > plen {
				take = plen
			}
			copy(src[pos:pos+take], phrase[:take])
			if take > 12 {
				src[pos+11] = byte('0' + ((z >> 4) & 7))
			}
			pos += take
		} else {
			run := 8 + int((z>>8)&15)
			if run > corpusLen-pos {
				run = corpusLen - pos
			}
			for k := 0; k < run; k++ {
				src[pos+k] = byte(((z >> uint((k&7)*8)) ^ uint64(pos+k)) & 0xFF)
			}
			pos += run
		}
	}

	compLen := lz77Compress(src, comp)
	decLen := lz77Decompress(comp[:compLen], dec)
	if decLen != corpusLen || !bytes.Equal(src, dec) {
		os.Exit(1)
	}

	var h uint64 = 14695981039346656037
	for _, b := range dec {
		h = (h ^ uint64(b)) * 1099511628211
	}

	fmt.Printf("RESULT=%d:%d\n", compLen, h)
}
