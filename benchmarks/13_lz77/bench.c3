module bench;

import std::io;

const usz CORPUS_LEN = 16 * 1024 * 1024;
const usz HASH_SIZE = 65536;
const usz MAX_DIST = 32767;
const usz MAX_MATCH = 131;

fn uint load_u32_le(char* p) @inline
{
	return (uint)p[0] | ((uint)p[1] << 8) | ((uint)p[2] << 16) | ((uint)p[3] << 24);
}

fn uint hash4(uint v) @inline
{
	return (v * 2654435761u) >> 16;
}

fn usz lz77_compress(char* src, usz n, char* dst)
{
	uint[] ht = mem::alloc_array(uint, HASH_SIZE);
	defer free(ht.ptr);
	for (usz i = 0; i < HASH_SIZE; i++) ht[i] = 0xFFFFFFFFu;

	usz ip = 0;
	usz op = 0;
	usz lit_start = 0;

	while (ip + 4 <= n)
	{
		uint h = hash4(load_u32_le(src + ip));
		uint cand = ht[h];
		ht[h] = (uint)ip;

		usz best_len = 0;
		usz best_dist = 0;
		if (cand != 0xFFFFFFFFu && ip > (usz)cand && (ip - (usz)cand) <= MAX_DIST)
		{
			usz dist = ip - (usz)cand;
			usz max_l = n - ip;
			if (max_l > MAX_MATCH) max_l = MAX_MATCH;
			usz mlen = 0;
			while (mlen < max_l && src[cand + mlen] == src[ip + mlen])
			{
				mlen++;
			}
			if (mlen >= 4)
			{
				best_len = mlen;
				best_dist = dist;
			}
		}

		if (best_len >= 4)
		{
			while (lit_start < ip)
			{
				usz chunk = ip - lit_start;
				if (chunk > 128) chunk = 128;
				dst[op++] = (char)(chunk - 1);
				mem::copy(dst + op, src + lit_start, (sz)chunk);
				op += chunk;
				lit_start += chunk;
			}
			dst[op++] = (char)(128 + (best_len - 4));
			dst[op++] = (char)(best_dist & 0xFF);
			dst[op++] = (char)((best_dist >> 8) & 0xFF);

			usz next_ip = ip + best_len;
			usz cur = ip + 1;
			while (cur < next_ip && cur + 4 <= n)
			{
				ht[hash4(load_u32_le(src + cur))] = (uint)cur;
				cur++;
			}
			ip = next_ip;
			lit_start = ip;
		}
		else
		{
			ip++;
		}
	}

	while (lit_start < n)
	{
		usz chunk = n - lit_start;
		if (chunk > 128) chunk = 128;
		dst[op++] = (char)(chunk - 1);
		mem::copy(dst + op, src + lit_start, (sz)chunk);
		op += chunk;
		lit_start += chunk;
	}

	return op;
}

fn usz lz77_decompress(char* src, usz comp_len, char* dst)
{
	usz ip = 0;
	usz op = 0;
	while (ip < comp_len)
	{
		char tag = src[ip++];
		if (tag < 128)
		{
			usz len = (usz)tag + 1;
			mem::copy(dst + op, src + ip, (sz)len);
			ip += len;
			op += len;
		}
		else
		{
			usz len = (usz)(tag - 128) + 4;
			usz dist = (usz)src[ip] | ((usz)src[ip + 1] << 8);
			ip += 2;
			usz match_pos = op - dist;
			for (usz k = 0; k < len; k++)
			{
				dst[op + k] = dst[match_pos + k];
			}
			op += len;
		}
	}
	return op;
}

fn int main()
{
	char[] src = mem::alloc_array(char, CORPUS_LEN);
	char[] comp = mem::alloc_array(char, CORPUS_LEN + CORPUS_LEN / 32 + 64);
	char[] dec = mem::alloc_array(char, CORPUS_LEN);
	defer
	{
		free(src.ptr);
		free(comp.ptr);
		free(dec.ptr);
	}

	String phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n";
	usz plen = phrase.len;
	ulong rng = 0x123456789ABCDEF0UL;
	usz pos = 0;
	while (pos < CORPUS_LEN)
	{
		rng += 0x9E3779B97F4A7C15UL;
		ulong z = rng;
		z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
		z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
		z = z ^ (z >> 31);
		if ((z & 3) != 0)
		{
			usz take = CORPUS_LEN - pos;
			if (take > plen) take = plen;
			mem::copy(src.ptr + pos, phrase.ptr, (sz)take);
			if (take > 12) src[pos + 11] = (char)('0' + ((z >> 4) & 7));
			pos += take;
		}
		else
		{
			usz run = 8 + (usz)((z >> 8) & 15);
			if (run > CORPUS_LEN - pos) run = CORPUS_LEN - pos;
			for (usz k = 0; k < run; k++)
			{
				src[pos + k] = (char)(((z >> ((k & 7) * 8)) ^ (pos + k)) & 0xFF);
			}
			pos += run;
		}
	}

	usz comp_len = lz77_compress(src.ptr, CORPUS_LEN, comp.ptr);
	usz dec_len = lz77_decompress(comp.ptr, comp_len, dec.ptr);
	if (dec_len != CORPUS_LEN) return 1;
	for (usz i = 0; i < CORPUS_LEN; i++)
	{
		if (src[i] != dec[i]) return 1;
	}

	ulong h = 14695981039346656037UL;
	for (usz i = 0; i < CORPUS_LEN; i++)
	{
		h = (h ^ (ulong)dec[i]) * 1099511628211UL;
	}

	io::printfn("RESULT=%d:%d", comp_len, h);
	return 0;
}
