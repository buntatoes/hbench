module main

const k_table = [
	u32(0x428a2f98), 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]!

@[inline]
fn rotr32(x u32, n u32) u32 {
	return (x >> n) | (x << (u32(32) - n))
}

struct Sha256 {
mut:
	h         [8]u32
	buf       [64]u8
	buf_len   u64
	total_len u64
}

fn new_sha256() Sha256 {
	mut s := Sha256{}
	s.h[0] = 0x6a09e667
	s.h[1] = 0xbb67ae85
	s.h[2] = 0x3c6ef372
	s.h[3] = 0xa54ff53a
	s.h[4] = 0x510e527f
	s.h[5] = 0x9b05688c
	s.h[6] = 0x1f83d9ab
	s.h[7] = 0x5be0cd19
	return s
}

@[direct_array_access]
fn (mut s Sha256) compress(blk &u8) {
	mut w := [64]u32{}
	unsafe {
		for i := 0; i < 16; i++ {
			w[i] = (u32(blk[i * 4]) << 24) | (u32(blk[i * 4 + 1]) << 16) |
				(u32(blk[i * 4 + 2]) << 8) | u32(blk[i * 4 + 3])
		}
	}
	for i := 16; i < 64; i++ {
		s0 := rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3)
		s1 := rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10)
		w[i] = w[i - 16] + s0 + w[i - 7] + s1
	}

	mut a := s.h[0]
	mut b := s.h[1]
	mut c := s.h[2]
	mut d := s.h[3]
	mut e := s.h[4]
	mut f := s.h[5]
	mut g := s.h[6]
	mut hh := s.h[7]

	for i := 0; i < 64; i++ {
		s1 := rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
		ch := (e & f) ^ ((~e) & g)
		t1 := hh + s1 + ch + k_table[i] + w[i]
		s0 := rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
		maj := (a & b) ^ (a & c) ^ (b & c)
		t2 := s0 + maj
		hh = g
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
	s.h[7] += hh
}

@[direct_array_access]
fn (mut s Sha256) update(data []u8) {
	len := u64(data.len)
	s.total_len += u64(len)
	mut off := u64(0)
	unsafe {
		dp := &u8(data.data)
		if s.buf_len > 0 {
			need := u64(64) - s.buf_len
			take := if len < need { len } else { need }
			for j := u64(0); j < take; j++ {
				s.buf[s.buf_len + j] = dp[j]
			}
			s.buf_len += take
			off += take
			if s.buf_len == 64 {
				s.compress(&s.buf[0])
				s.buf_len = 0
			}
		}
		for off + 64 <= len {
			s.compress(dp + off)
			off += 64
		}
		for off < len {
			s.buf[s.buf_len] = dp[off]
			s.buf_len++
			off++
		}
	}
}

fn (mut s Sha256) finish() [32]u8 {
	bits := s.total_len * 8
	s.buf[s.buf_len] = 0x80
	s.buf_len++
	if s.buf_len > 56 {
		for s.buf_len < 64 {
			s.buf[s.buf_len] = 0
			s.buf_len++
		}
		s.compress(&s.buf[0])
		s.buf_len = 0
	}
	for s.buf_len < 56 {
		s.buf[s.buf_len] = 0
		s.buf_len++
	}
	for i := 0; i < 8; i++ {
		s.buf[56 + i] = u8((bits >> u64(56 - i * 8)) & 0xFF)
	}
	s.compress(&s.buf[0])

	mut out := [32]u8{}
	for i := 0; i < 8; i++ {
		out[i * 4] = u8(s.h[i] >> 24)
		out[i * 4 + 1] = u8(s.h[i] >> 16)
		out[i * 4 + 2] = u8(s.h[i] >> 8)
		out[i * 4 + 3] = u8(s.h[i])
	}
	return out
}

fn main() {
	chunk_len := 1048576
	mut chunk := []u8{len: chunk_len}
	unsafe {
		cp := &u8(chunk.data)
		for i := u64(0); i < u64(chunk_len); i++ {
			cp[i] = u8(((i * 31 + 17) ^ (i >> 7)) & 0xFF)
		}
	}

	mut st := new_sha256()
	for _ in 0 .. 128 {
		st.update(chunk)
	}
	digest := st.finish()

	hex_chars := '0123456789abcdef'
	mut out := []u8{len: 64}
	for i := 0; i < 32; i++ {
		out[i * 2] = hex_chars[digest[i] >> 4]
		out[i * 2 + 1] = hex_chars[digest[i] & 0x0F]
	}
	println('RESULT=${out.bytestr()}')
}
