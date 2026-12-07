package main

import (
	"fmt"
	"math/bits"
)

var shaK = [64]uint32{
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

type Sha256 struct {
	h        [8]uint32
	buf      [64]byte
	bufLen   int
	totalLen uint64
}

func (s *Sha256) init() {
	s.h = [8]uint32{
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	}
	s.bufLen = 0
	s.totalLen = 0
}

func (s *Sha256) compress(blk []byte) {
	_ = blk[63]
	var w [64]uint32
	for i := 0; i < 16; i++ {
		j := i * 4
		w[i] = uint32(blk[j])<<24 | uint32(blk[j+1])<<16 | uint32(blk[j+2])<<8 | uint32(blk[j+3])
	}
	for i := 16; i < 64; i++ {
		w15 := w[i-15]
		w2 := w[i-2]
		s0 := bits.RotateLeft32(w15, -7) ^ bits.RotateLeft32(w15, -18) ^ (w15 >> 3)
		s1 := bits.RotateLeft32(w2, -17) ^ bits.RotateLeft32(w2, -19) ^ (w2 >> 10)
		w[i] = w[i-16] + s0 + w[i-7] + s1
	}

	a, b, c, d := s.h[0], s.h[1], s.h[2], s.h[3]
	e, f, g, h := s.h[4], s.h[5], s.h[6], s.h[7]

	for i := 0; i < 64; i++ {
		s1 := bits.RotateLeft32(e, -6) ^ bits.RotateLeft32(e, -11) ^ bits.RotateLeft32(e, -25)
		ch := (e & f) ^ ((^e) & g)
		t1 := h + s1 + ch + shaK[i] + w[i]
		s0 := bits.RotateLeft32(a, -2) ^ bits.RotateLeft32(a, -13) ^ bits.RotateLeft32(a, -22)
		maj := (a & b) ^ (a & c) ^ (b & c)
		t2 := s0 + maj
		h = g
		g = f
		f = e
		e = d + t1
		d = c
		c = b
		b = a
		a = t1 + t2
	}

	s.h[0] += a
	s.h[1] += b
	s.h[2] += c
	s.h[3] += d
	s.h[4] += e
	s.h[5] += f
	s.h[6] += g
	s.h[7] += h
}

func (s *Sha256) update(data []byte) {
	n := len(data)
	s.totalLen += uint64(n)
	off := 0
	if s.bufLen > 0 {
		need := 64 - s.bufLen
		take := n
		if take > need {
			take = need
		}
		copy(s.buf[s.bufLen:], data[:take])
		s.bufLen += take
		off += take
		if s.bufLen == 64 {
			s.compress(s.buf[:])
			s.bufLen = 0
		}
	}
	for off+64 <= n {
		s.compress(data[off : off+64])
		off += 64
	}
	if off < n {
		rem := n - off
		copy(s.buf[s.bufLen:], data[off:])
		s.bufLen += rem
	}
}

func (s *Sha256) finish() [32]byte {
	bitLen := s.totalLen * 8
	s.buf[s.bufLen] = 0x80
	s.bufLen++
	if s.bufLen > 56 {
		for s.bufLen < 64 {
			s.buf[s.bufLen] = 0
			s.bufLen++
		}
		s.compress(s.buf[:])
		s.bufLen = 0
	}
	for s.bufLen < 56 {
		s.buf[s.bufLen] = 0
		s.bufLen++
	}
	for i := 0; i < 8; i++ {
		s.buf[56+i] = byte((bitLen >> uint(56-i*8)) & 0xFF)
	}
	s.compress(s.buf[:])
	var out [32]byte
	for i := 0; i < 8; i++ {
		out[i*4] = byte(s.h[i] >> 24)
		out[i*4+1] = byte(s.h[i] >> 16)
		out[i*4+2] = byte(s.h[i] >> 8)
		out[i*4+3] = byte(s.h[i])
	}
	return out
}

func main() {
	const chunkLen = 1048576
	chunk := make([]byte, chunkLen)
	for i := 0; i < chunkLen; i++ {
		chunk[i] = byte(((uint(i)*31 + 17) ^ (uint(i) >> 7)) & 0xFF)
	}

	var st Sha256
	st.init()
	for r := 0; r < 128; r++ {
		st.update(chunk)
	}
	digest := st.finish()
	fmt.Printf("RESULT=%x\n", digest)
}
