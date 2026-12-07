module main

const iv = [
	u32(0x6A09E667), u32(0xBB67AE85), u32(0x3C6EF372), u32(0xA54FF53A),
	u32(0x510E527F), u32(0x9B05688C), u32(0x1F83D9AB), u32(0x5BE0CD19),
]!

const msg_perm = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]!

const flag_chunk_start = u32(1)
const flag_chunk_end = u32(2)
const flag_parent = u32(4)
const flag_root = u32(8)

@[inline]
fn rotr32(x u32, n u32) u32 {
	return (x >> n) | (x << (32 - n))
}

@[inline]
fn load_u32_le(p &u8, off u64) u32 {
	unsafe {
		return u32(p[off]) | (u32(p[off + 1]) << 8) | (u32(p[off + 2]) << 16) | (u32(p[off + 3]) << 24)
	}
}

@[inline]
fn g_fn(mut st [16]u32, a int, b int, c int, d int, mx u32, my u32) [16]u32 {
	st[a] = st[a] + st[b] + mx
	st[d] = rotr32(st[d] ^ st[a], 16)
	st[c] = st[c] + st[d]
	st[b] = rotr32(st[b] ^ st[c], 12)
	st[a] = st[a] + st[b] + my
	st[d] = rotr32(st[d] ^ st[a], 8)
	st[c] = st[c] + st[d]
	st[b] = rotr32(st[b] ^ st[c], 7)
	return st
}

@[direct_array_access]
fn blake3_compress(cv [8]u32, block_words [16]u32, counter u64, block_len u32, flags u32) [16]u32 {
	mut st := [16]u32{}
	mut m := block_words
	for i := 0; i < 8; i++ {
		st[i] = cv[i]
	}
	st[8] = iv[0]
	st[9] = iv[1]
	st[10] = iv[2]
	st[11] = iv[3]
	st[12] = u32(counter)
	st[13] = u32(counter >> 32)
	st[14] = block_len
	st[15] = flags

	for r := 0; r < 7; r++ {
		st[0] = st[0] + st[4] + m[0];   st[12] = rotr32(st[12] ^ st[0], 16); st[8]  = st[8]  + st[12]; st[4] = rotr32(st[4] ^ st[8],  12)
		st[0] = st[0] + st[4] + m[1];   st[12] = rotr32(st[12] ^ st[0], 8);  st[8]  = st[8]  + st[12]; st[4] = rotr32(st[4] ^ st[8],  7)
		st[1] = st[1] + st[5] + m[2];   st[13] = rotr32(st[13] ^ st[1], 16); st[9]  = st[9]  + st[13]; st[5] = rotr32(st[5] ^ st[9],  12)
		st[1] = st[1] + st[5] + m[3];   st[13] = rotr32(st[13] ^ st[1], 8);  st[9]  = st[9]  + st[13]; st[5] = rotr32(st[5] ^ st[9],  7)
		st[2] = st[2] + st[6] + m[4];   st[14] = rotr32(st[14] ^ st[2], 16); st[10] = st[10] + st[14]; st[6] = rotr32(st[6] ^ st[10], 12)
		st[2] = st[2] + st[6] + m[5];   st[14] = rotr32(st[14] ^ st[2], 8);  st[10] = st[10] + st[14]; st[6] = rotr32(st[6] ^ st[10], 7)
		st[3] = st[3] + st[7] + m[6];   st[15] = rotr32(st[15] ^ st[3], 16); st[11] = st[11] + st[15]; st[7] = rotr32(st[7] ^ st[11], 12)
		st[3] = st[3] + st[7] + m[7];   st[15] = rotr32(st[15] ^ st[3], 8);  st[11] = st[11] + st[15]; st[7] = rotr32(st[7] ^ st[11], 7)

		st[0] = st[0] + st[5] + m[8];   st[15] = rotr32(st[15] ^ st[0], 16); st[10] = st[10] + st[15]; st[5] = rotr32(st[5] ^ st[10], 12)
		st[0] = st[0] + st[5] + m[9];   st[15] = rotr32(st[15] ^ st[0], 8);  st[10] = st[10] + st[15]; st[5] = rotr32(st[5] ^ st[10], 7)
		st[1] = st[1] + st[6] + m[10];  st[12] = rotr32(st[12] ^ st[1], 16); st[11] = st[11] + st[12]; st[6] = rotr32(st[6] ^ st[11], 12)
		st[1] = st[1] + st[6] + m[11];  st[12] = rotr32(st[12] ^ st[1], 8);  st[11] = st[11] + st[12]; st[6] = rotr32(st[6] ^ st[11], 7)
		st[2] = st[2] + st[7] + m[12];  st[13] = rotr32(st[13] ^ st[2], 16); st[8]  = st[8]  + st[13]; st[7] = rotr32(st[7] ^ st[8],  12)
		st[2] = st[2] + st[7] + m[13];  st[13] = rotr32(st[13] ^ st[2], 8);  st[8]  = st[8]  + st[13]; st[7] = rotr32(st[7] ^ st[8],  7)
		st[3] = st[3] + st[4] + m[14];  st[14] = rotr32(st[14] ^ st[3], 16); st[9]  = st[9]  + st[14]; st[4] = rotr32(st[4] ^ st[9],  12)
		st[3] = st[3] + st[4] + m[15];  st[14] = rotr32(st[14] ^ st[3], 8);  st[9]  = st[9]  + st[14]; st[4] = rotr32(st[4] ^ st[9],  7)

		if r < 6 {
			mut tmp := [16]u32{}
			for i := 0; i < 16; i++ {
				tmp[i] = m[msg_perm[i]]
			}
			m = tmp
		}
	}

	mut out := [16]u32{}
	for i := 0; i < 8; i++ {
		out[i] = st[i] ^ st[i + 8]
		out[i + 8] = st[i + 8] ^ cv[i]
	}
	return out
}

@[direct_array_access]
fn hash_chunk_1024(chunk &u8, base_off u64, chunk_counter u64) [8]u32 {
	mut cv := iv
	mut words := [16]u32{}
	for b := 0; b < 16; b++ {
		bp := base_off + u64(b) * 64
		for i := 0; i < 16; i++ {
			words[i] = load_u32_le(chunk, bp + u64(i) * 4)
		}
		mut fl := u32(0)
		if b == 0 {
			fl |= flag_chunk_start
		}
		if b == 15 {
			fl |= flag_chunk_end
		}
		out := blake3_compress(cv, words, chunk_counter, 64, fl)
		for i := 0; i < 8; i++ {
			cv[i] = out[i]
		}
	}
	return cv
}

fn main() {
	buf_len := u64(1048576)
	mut buf_arr := []u8{len: int(buf_len)}
	unsafe {
		buf := &u8(buf_arr.data)
		for i := u64(0); i < buf_len; i++ {
			buf[i] = u8(((i * 31 + 17) ^ (i >> 7)) & 0xFF)
		}

		mut cv_stack := [54][8]u32{}
		mut stack_len := 0
		mut chunk_counter := u64(0)

		for rep := 0; rep < 128; rep++ {
			mut off := u64(0)
			for off < buf_len {
				mut new_cv := hash_chunk_1024(buf, off, chunk_counter)
				chunk_counter++
				mut total_chunks := chunk_counter
				for (total_chunks & 1) == 0 {
					mut words := [16]u32{}
					stack_len--
					for i := 0; i < 8; i++ {
						words[i] = cv_stack[stack_len][i]
						words[8 + i] = new_cv[i]
					}
					mut fl := flag_parent
					if total_chunks == 131072 && stack_len == 0 {
						fl |= flag_root
					}
					out := blake3_compress(iv, words, 0, 64, fl)
					for i := 0; i < 8; i++ {
						new_cv[i] = out[i]
					}
					total_chunks >>= 1
				}
				cv_stack[stack_len] = new_cv
				stack_len++
				off += 1024
			}
		}

		hex := '0123456789abcdef'
		mut out_chars := []u8{len: 64}
		for i := 0; i < 8; i++ {
			w := cv_stack[0][i]
			for b := 0; b < 4; b++ {
				bv := (w >> u32(b * 8)) & 0xFF
				idx := (i * 4 + b) * 2
				out_chars[idx] = hex[bv >> 4]
				out_chars[idx + 1] = hex[bv & 0xF]
			}
		}
		println('RESULT=${out_chars.bytestr()}')
	}
}
