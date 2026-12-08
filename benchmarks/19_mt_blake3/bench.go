package main

import (
	"encoding/hex"
	"fmt"
	"math/bits"
	"sync"
)

var iv = [8]uint32{
	0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
	0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
}

var msgPerm = [16]int{2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8}

const (
	flagChunkStart uint32 = 1
	flagChunkEnd   uint32 = 2
	flagParent     uint32 = 4
	flagRoot       uint32 = 8

	numThreads = 16
	chunkBytes = 4 * 1024 * 1024
	numTasks   = 64
)

func loadU32LE(p []byte) uint32 {
	return uint32(p[0]) | (uint32(p[1]) << 8) | (uint32(p[2]) << 16) | (uint32(p[3]) << 24)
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
	m := *blockWords
	copy(st[:8], cv[:])
	st[8] = iv[0]
	st[9] = iv[1]
	st[10] = iv[2]
	st[11] = iv[3]
	st[12] = uint32(counter)
	st[13] = uint32(counter >> 32)
	st[14] = blockLen
	st[15] = flags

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
	cv := iv
	var words [16]uint32
	var out [16]uint32
	for b := 0; b < 16; b++ {
		bp := chunk[b*64 : (b+1)*64]
		for i := 0; i < 16; i++ {
			words[i] = loadU32LE(bp[i*4:])
		}
		var fl uint32
		if b == 0 {
			fl |= flagChunkStart
		}
		if b == 15 {
			fl |= flagChunkEnd
		}
		blake3Compress(&cv, &words, chunkCounter, 64, fl, &out)
		copy(cv[:], out[:8])
	}
	*outCV = cv
}

func main() {
	buf := make([]byte, chunkBytes)
	for i := 0; i < chunkBytes; i++ {
		buf[i] = byte(((i*31 + 17) ^ (i >> 7)) & 0xFF)
	}

	digests := make([]byte, numTasks*32)
	var wg sync.WaitGroup
	wg.Add(numThreads)

	for t := 0; t < numThreads; t++ {
		go func(tid int) {
			defer wg.Done()
			var cvStack [32][8]uint32
			var newCV [8]uint32
			var words [16]uint32
			var out [16]uint32

			for taskID := tid; taskID < numTasks; taskID += numThreads {
				stackLen := 0
				var localChunks uint64
				baseCounter := uint64(taskID) * 4096

				for off := 0; off < chunkBytes; off += 1024 {
					hashChunk1024(buf[off:off+1024], baseCounter+localChunks, &newCV)
					localChunks++
					totalChunks := localChunks
					for (totalChunks & 1) == 0 {
						stackLen--
						copy(words[:8], cvStack[stackLen][:])
						copy(words[8:], newCV[:])
						fl := flagParent
						if totalChunks == 4096 && stackLen == 0 {
							fl |= flagRoot
						}
						blake3Compress(&iv, &words, 0, 64, fl, &out)
						copy(newCV[:], out[:8])
						totalChunks >>= 1
					}
					cvStack[stackLen] = newCV
					stackLen++
				}

				dst := digests[taskID*32 : (taskID+1)*32]
				for i := 0; i < 8; i++ {
					w := cvStack[0][i]
					dst[i*4+0] = byte(w & 0xFF)
					dst[i*4+1] = byte((w >> 8) & 0xFF)
					dst[i*4+2] = byte((w >> 16) & 0xFF)
					dst[i*4+3] = byte((w >> 24) & 0xFF)
				}
			}
		}(t)
	}
	wg.Wait()

	var xorD [32]byte
	var fnv uint64 = 14695981039346656037
	for t := 0; t < numTasks; t++ {
		for k := 0; k < 32; k++ {
			b := digests[t*32+k]
			xorD[k] ^= b
			fnv = (fnv ^ uint64(b)) * 1099511628211
		}
	}

	fmt.Printf("RESULT=%s:%d\n", hex.EncodeToString(xorD[:]), fnv)
}
