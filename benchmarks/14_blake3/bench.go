package main

import (
	"fmt"
	"math/bits"
)

var blake3IV = [8]uint32{
	0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
	0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
}

var msgPerm = [16]int{2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8}

const (
	flagChunkStart = 1
	flagChunkEnd   = 2
	flagParent     = 4
	flagRoot       = 8
)

func loadU32LE(b []byte, off int) uint32 {
	return uint32(b[off]) | uint32(b[off+1])<<8 | uint32(b[off+2])<<16 | uint32(b[off+3])<<24
}

func gFn(st *[16]uint32, a, b, c, d int, mx, my uint32) {
	st[a] = st[a] + st[b] + mx
	st[d] = bits.RotateLeft32(st[d]^st[a], -16)
	st[c] = st[c] + st[d]
	st[b] = bits.RotateLeft32(st[b]^st[c], -12)
	st[a] = st[a] + st[b] + my
	st[d] = bits.RotateLeft32(st[d]^st[a], -8)
	st[c] = st[c] + st[d]
	st[b] = bits.RotateLeft32(st[b]^st[c], -7)
}

func blake3Compress(cv *[8]uint32, blockWords *[16]uint32, counter uint64, blockLen, flags uint32, out *[16]uint32) {
	var st [16]uint32
	for i := 0; i < 8; i++ {
		st[i] = cv[i]
	}
	st[8] = blake3IV[0]
	st[9] = blake3IV[1]
	st[10] = blake3IV[2]
	st[11] = blake3IV[3]
	st[12] = uint32(counter)
	st[13] = uint32(counter >> 32)
	st[14] = blockLen
	st[15] = flags

	m := *blockWords

	for r := 0; r < 7; r++ {
		gFn(&st, 0, 4, 8, 12, m[0], m[1])
		gFn(&st, 1, 5, 9, 13, m[2], m[3])
		gFn(&st, 2, 6, 10, 14, m[4], m[5])
		gFn(&st, 3, 7, 11, 15, m[6], m[7])
		gFn(&st, 0, 5, 10, 15, m[8], m[9])
		gFn(&st, 1, 6, 11, 12, m[10], m[11])
		gFn(&st, 2, 7, 8, 13, m[12], m[13])
		gFn(&st, 3, 4, 9, 14, m[14], m[15])
		if r < 6 {
			var tmp [16]uint32
			for i := 0; i < 16; i++ {
				tmp[i] = m[msgPerm[i]]
			}
			m = tmp
		}
	}

	for i := 0; i < 8; i++ {
		out[i] = st[i] ^ st[i+8]
		out[i+8] = st[i+8] ^ cv[i]
	}
}

func hashChunk1024(chunk []byte, chunkCounter uint64, outCV *[8]uint32) {
	cv := blake3IV
	var words [16]uint32
	var out [16]uint32
	for b := 0; b < 16; b++ {
		bp := chunk[b*64 : b*64+64]
		for i := 0; i < 16; i++ {
			words[i] = loadU32LE(bp, i*4)
		}
		var fl uint32
		if b == 0 {
			fl |= flagChunkStart
		}
		if b == 15 {
			fl |= flagChunkEnd
		}
		blake3Compress(&cv, &words, chunkCounter, 64, fl, &out)
		for i := 0; i < 8; i++ {
			cv[i] = out[i]
		}
	}
	*outCV = cv
}

func main() {
	const bufLen = 1048576
	buf := make([]byte, bufLen)
	for i := 0; i < bufLen; i++ {
		buf[i] = byte(((uint(i)*31 + 17) ^ (uint(i) >> 7)) & 0xFF)
	}

	var cvStack [54][8]uint32
	stackLen := 0
	var chunkCounter uint64

	for rep := 0; rep < 128; rep++ {
		for off := 0; off < bufLen; off += 1024 {
			var newCV [8]uint32
			hashChunk1024(buf[off:off+1024], chunkCounter, &newCV)
			chunkCounter++
			totalChunks := chunkCounter
			for (totalChunks & 1) == 0 {
				var words [16]uint32
				var out [16]uint32
				stackLen--
				for i := 0; i < 8; i++ {
					words[i] = cvStack[stackLen][i]
				}
				for i := 0; i < 8; i++ {
					words[8+i] = newCV[i]
				}
				var fl uint32 = flagParent
				if totalChunks == 131072 && stackLen == 0 {
					fl |= flagRoot
				}
				blake3Compress(&blake3IV, &words, 0, 64, fl, &out)
				for i := 0; i < 8; i++ {
					newCV[i] = out[i]
				}
				totalChunks >>= 1
			}
			cvStack[stackLen] = newCV
			stackLen++
		}
	}

	var digest [32]byte
	for i := 0; i < 8; i++ {
		w := cvStack[0][i]
		digest[i*4+0] = byte(w & 0xFF)
		digest[i*4+1] = byte((w >> 8) & 0xFF)
		digest[i*4+2] = byte((w >> 16) & 0xFF)
		digest[i*4+3] = byte((w >> 24) & 0xFF)
	}

	fmt.Printf("RESULT=%x\n", digest)
}
