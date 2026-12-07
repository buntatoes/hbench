module main

const corpus_len = u64(16 * 1024 * 1024)
const hash_size = u64(65536)
const max_dist = u64(32767)
const max_match = u64(131)

@[inline]
fn load_u32_le(p &u8, off u64) u32 {
	unsafe {
		return u32(p[off]) | (u32(p[off + 1]) << 8) | (u32(p[off + 2]) << 16) | (u32(p[off + 3]) << 24)
	}
}

@[inline]
fn hash4(v u32) u64 {
	return u64((v * u32(2654435761)) >> 16)
}

@[direct_array_access]
fn lz77_compress(src &u8, n u64, dst &u8) u64 {
	mut ht_arr := []u32{len: int(hash_size), init: u32(0xFFFFFFFF)}
	unsafe {
		ht := &u32(ht_arr.data)
		mut ip := u64(0)
		mut op := u64(0)
		mut lit_start := u64(0)

		for ip + 4 <= n {
			h := hash4(load_u32_le(src, ip))
			cand := ht[h]
			ht[h] = u32(ip)

			mut best_len := u64(0)
			mut best_dist := u64(0)
			if cand != u32(0xFFFFFFFF) && ip > u64(cand) && (ip - u64(cand)) <= max_dist {
				dist := ip - u64(cand)
				mut max_l := n - ip
				if max_l > max_match {
					max_l = max_match
				}
				mut mlen := u64(0)
				cpos := u64(cand)
				for mlen < max_l && src[cpos + mlen] == src[ip + mlen] {
					mlen++
				}
				if mlen >= 4 {
					best_len = mlen
					best_dist = dist
				}
			}

			if best_len >= 4 {
				for lit_start < ip {
					mut chunk := ip - lit_start
					if chunk > 128 {
						chunk = 128
					}
					dst[op] = u8(chunk - 1)
					op++
					vmemcpy(dst + op, src + lit_start, int(chunk))
					op += chunk
					lit_start += chunk
				}
				dst[op] = u8(128 + (best_len - 4))
				dst[op + 1] = u8(best_dist & 0xFF)
				dst[op + 2] = u8((best_dist >> 8) & 0xFF)
				op += 3

				next_ip := ip + best_len
				mut cur := ip + 1
				for cur < next_ip && cur + 4 <= n {
					ht[hash4(load_u32_le(src, cur))] = u32(cur)
					cur++
				}
				ip = next_ip
				lit_start = ip
			} else {
				ip++
			}
		}

		for lit_start < n {
			mut chunk := n - lit_start
			if chunk > 128 {
				chunk = 128
			}
			dst[op] = u8(chunk - 1)
			op++
			vmemcpy(dst + op, src + lit_start, int(chunk))
			op += chunk
			lit_start += chunk
		}
		return op
	}
}

@[direct_array_access]
fn lz77_decompress(src &u8, comp_len u64, dst &u8) u64 {
	unsafe {
		mut ip := u64(0)
		mut op := u64(0)
		for ip < comp_len {
			tag := src[ip]
			ip++
			if tag < 128 {
				length := u64(tag) + 1
				vmemcpy(dst + op, src + ip, int(length))
				ip += length
				op += length
			} else {
				length := u64(tag - 128) + 4
				dist := u64(src[ip]) | (u64(src[ip + 1]) << 8)
				ip += 2
				match_pos := op - dist
				for k := u64(0); k < length; k++ {
					dst[op + k] = dst[match_pos + k]
				}
				op += length
			}
		}
		return op
	}
}

fn main() {
	mut src_arr := []u8{len: int(corpus_len)}
	mut comp_arr := []u8{len: int(corpus_len + corpus_len / 32 + 64)}
	mut dec_arr := []u8{len: int(corpus_len)}
	phrase := 'GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n'
	plen := u64(phrase.len)

	unsafe {
		src := &u8(src_arr.data)
		comp := &u8(comp_arr.data)
		dec := &u8(dec_arr.data)
		mut rng := u64(0x123456789ABCDEF0)
		mut pos := u64(0)
		for pos < corpus_len {
			rng += u64(0x9E3779B97F4A7C15)
			mut z := rng
			z = (z ^ (z >> 30)) * u64(0xBF58476D1CE4E5B9)
			z = (z ^ (z >> 27)) * u64(0x94D049BB133111EB)
			z = z ^ (z >> 31)
			if (z & 3) != 0 {
				mut take := corpus_len - pos
				if take > plen {
					take = plen
				}
				vmemcpy(src + pos, phrase.str, int(take))
				if take > 12 {
					src[pos + 11] = u8(`0` + ((z >> 4) & 7))
				}
				pos += take
			} else {
				mut run := u64(8) + u64((z >> 8) & 15)
				if run > corpus_len - pos {
					run = corpus_len - pos
				}
				for k := u64(0); k < run; k++ {
					src[pos + k] = u8(((z >> ((k & 7) * 8)) ^ u64(pos + k)) & 0xFF)
				}
				pos += run
			}
		}

		comp_len := lz77_compress(src, corpus_len, comp)
		dec_len := lz77_decompress(comp, comp_len, dec)
		if dec_len != corpus_len {
			panic('size mismatch')
		}
		for i := u64(0); i < corpus_len; i++ {
			if src[i] != dec[i] {
				panic('data mismatch')
			}
		}

		mut h := u64(14695981039346656037)
		for i := u64(0); i < corpus_len; i++ {
			h = (h ^ u64(dec[i])) * u64(1099511628211)
		}
		println('RESULT=${comp_len}:${h}')
	}
}
