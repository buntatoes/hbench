module bench;

import std::io;

const uint[64] K = {
	0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
	0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
	0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
	0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
	0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
	0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
	0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
	0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

fn uint rotr32(uint x, uint n) @inline
{
	return (x >> n) | (x << (32u - n));
}

struct Sha256
{
	uint[8] h;
	char[64] buf;
	usz buf_len;
	ulong total_len;
}

fn void Sha256.init(&self)
{
	self.h[0] = 0x6a09e667u;
	self.h[1] = 0xbb67ae85u;
	self.h[2] = 0x3c6ef372u;
	self.h[3] = 0xa54ff53au;
	self.h[4] = 0x510e527fu;
	self.h[5] = 0x9b05688cu;
	self.h[6] = 0x1f83d9abu;
	self.h[7] = 0x5be0cd19u;
	self.buf_len = 0;
	self.total_len = 0;
}

fn void Sha256.compress(&self, char* blk)
{
	uint[64] w;
	for (int i = 0; i < 16; i++)
	{
		w[i] = ((uint)blk[i * 4] << 24) | ((uint)blk[i * 4 + 1] << 16) |
		       ((uint)blk[i * 4 + 2] << 8) | (uint)blk[i * 4 + 3];
	}
	for (int i = 16; i < 64; i++)
	{
		uint s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
		uint s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
		w[i] = w[i - 16] + s0 + w[i - 7] + s1;
	}

	uint a = self.h[0];
	uint b = self.h[1];
	uint c = self.h[2];
	uint d = self.h[3];
	uint e = self.h[4];
	uint f = self.h[5];
	uint g = self.h[6];
	uint h = self.h[7];

	for (int i = 0; i < 64; i++)
	{
		uint s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
		uint ch = (e & f) ^ ((~e) & g);
		uint t1 = h + s1 + ch + K[i] + w[i];
		uint s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
		uint maj = (a & b) ^ (a & c) ^ (b & c);
		uint t2 = s0 + maj;
		h = g;
		g = f;
		f = e;
		e = d + t1;
		d = c;
		c = b;
		b = a;
		a = t1 + t2;
	}

	self.h[0] += a;
	self.h[1] += b;
	self.h[2] += c;
	self.h[3] += d;
	self.h[4] += e;
	self.h[5] += f;
	self.h[6] += g;
	self.h[7] += h;
}

fn void Sha256.update(&self, char* data, usz len)
{
	self.total_len += (ulong)len;
	usz off = 0;
	if (self.buf_len > 0)
	{
		usz need = 64 - self.buf_len;
		usz take = len < need ? len : need;
		mem::copy(&self.buf[self.buf_len], data, (sz)take);
		self.buf_len += take;
		off += take;
		if (self.buf_len == 64)
		{
			self.compress(&self.buf[0]);
			self.buf_len = 0;
		}
	}
	while (off + 64 <= len)
	{
		self.compress(data + off);
		off += 64;
	}
	if (off < len)
	{
		usz rem = len - off;
		mem::copy(&self.buf[self.buf_len], data + off, (sz)rem);
		self.buf_len += rem;
	}
}

fn void Sha256.finish(&self, char* out)
{
	ulong bits = self.total_len * 8UL;
	self.buf[self.buf_len++] = 0x80;
	if (self.buf_len > 56)
	{
		while (self.buf_len < 64) self.buf[self.buf_len++] = 0;
		self.compress(&self.buf[0]);
		self.buf_len = 0;
	}
	while (self.buf_len < 56) self.buf[self.buf_len++] = 0;
	for (int i = 0; i < 8; i++)
	{
		self.buf[56 + i] = (char)((bits >> (56 - i * 8)) & 0xFF);
	}
	self.compress(&self.buf[0]);
	for (int i = 0; i < 8; i++)
	{
		out[i * 4]     = (char)(self.h[i] >> 24);
		out[i * 4 + 1] = (char)(self.h[i] >> 16);
		out[i * 4 + 2] = (char)(self.h[i] >> 8);
		out[i * 4 + 3] = (char)(self.h[i]);
	}
}

fn int main()
{
	const usz CHUNK_LEN = 1_048_576;
	char[] chunk = mem::alloc_array(char, CHUNK_LEN);
	defer free(chunk.ptr);

	for (usz i = 0; i < CHUNK_LEN; i++)
	{
		chunk[i] = (char)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
	}

	Sha256 st;
	st.init();
	for (int r = 0; r < 128; r++)
	{
		st.update(chunk.ptr, CHUNK_LEN);
	}
	char[32] digest;
	st.finish(&digest[0]);

	io::printf("RESULT=");
	for (int i = 0; i < 32; i++)
	{
		io::printf("%02x", digest[i]);
	}
	io::printfn("");
	return 0;
}
