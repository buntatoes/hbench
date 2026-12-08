module main

import sync

const b3_iv = [
	u32(0x6A09E667), u32(0xBB67AE85), u32(0x3C6EF372), u32(0xA54FF53A),
	u32(0x510E527F), u32(0x9B05688C), u32(0x1F83D9AB), u32(0x5BE0CD19),
]!

const msg_perm = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]!

const flag_chunk_start = u32(1)
const flag_chunk_end = u32(2)
const flag_parent = u32(4)
const flag_root = u32(8)

const num_threads = 16
const chunk_bytes = u64(4194304)
const num_tasks = 64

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

@[direct_array_access]
fn blake3_compress(cv [8]u32, block_words [16]u32, counter u64, block_len u32, flags u32) [16]u32 {
	mut st := [16]u32{}
	mut m := block_words
	for i := 0; i < 8; i++ {
		st[i] = cv[i]
	}
	st[8] = b3_iv[0]
	st[9] = b3_iv[1]
	st[10] = b3_iv[2]
	st[11] = b3_iv[3]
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
	mut cv := b3_iv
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

@[direct_array_access]
fn worker(tid int, bp &u8, dp &u8, mut wg sync.WaitGroup) {
	defer {
		wg.done()
	}
	mut cv_stack := [32][8]u32{}
	unsafe {
		mut dp_m := dp
		for task_id := tid; task_id < num_tasks; task_id += num_threads {
			mut stack_len := 0
			mut local_chunks := u64(0)
			base_counter := u64(task_id) * 4096

			for off := u64(0); off < chunk_bytes; off += 1024 {
				mut new_cv := hash_chunk_1024(bp, off, base_counter + local_chunks)
				local_chunks++
				mut total_chunks := local_chunks
				for (total_chunks & 1) == 0 {
					mut words := [16]u32{}
					stack_len--
					for i := 0; i < 8; i++ {
						words[i] = cv_stack[stack_len][i]
						words[8 + i] = new_cv[i]
					}
					mut fl := flag_parent
					if total_chunks == 4096 && stack_len == 0 {
						fl |= flag_root
					}
					out := blake3_compress(b3_iv, words, 0, 64, fl)
					for i := 0; i < 8; i++ {
						new_cv[i] = out[i]
					}
					total_chunks >>= 1
				}
				cv_stack[stack_len] = new_cv
				stack_len++
			}

			dst_off := u64(task_id) * 32
			for i := 0; i < 8; i++ {
				w := cv_stack[0][i]
				dp_m[dst_off + u64(i * 4 + 0)] = u8(w & 0xFF)
				dp_m[dst_off + u64(i * 4 + 1)] = u8((w >> 8) & 0xFF)
				dp_m[dst_off + u64(i * 4 + 2)] = u8((w >> 16) & 0xFF)
				dp_m[dst_off + u64(i * 4 + 3)] = u8((w >> 24) & 0xFF)
			}
		}
	}
}

fn main() {
	mut buf := []u8{len: int(chunk_bytes)}
	mut digests := []u8{len: num_tasks * 32}

	unsafe {
		mut bp := &u8(buf.data)
		for i := u64(0); i < chunk_bytes; i++ {
			bp[i] = u8(((i * 31 + 17) ^ (i >> 7)) & 0xFF)
		}

		mut wg := sync.new_waitgroup()
		wg.add(num_threads)
		dp := &u8(digests.data)
		for t in 0 .. num_threads {
			spawn worker(t, bp, dp, mut wg)
		}
		wg.wait()
	}

	mut xor_d := [32]u8{}
	mut fnv := u64(14695981039346656037)
	for t := 0; t < num_tasks; t++ {
		for k := 0; k < 32; k++ {
			b := digests[t * 32 + k]
			xor_d[k] ^= b
			fnv = (fnv ^ u64(b)) * u64(1099511628211)
		}
	}

	hex_chars := '0123456789abcdef'
	mut out_chars := []u8{len: 64}
	for k := 0; k < 32; k++ {
		b := xor_d[k]
		out_chars[k * 2] = hex_chars[b >> 4]
		out_chars[k * 2 + 1] = hex_chars[b & 0xF]
	}
	println('RESULT=${out_chars.bytestr()}:${fnv}')
}
