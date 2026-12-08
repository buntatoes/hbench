module bench;

import std::io;
import std::thread;

const uint[8] IV = {
	0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
	0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u
};

const char[16] MSG_PERM = { 2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8 };

const uint FLAG_CHUNK_START = 1u;
const uint FLAG_CHUNK_END   = 2u;
const uint FLAG_PARENT      = 4u;
const uint FLAG_ROOT        = 8u;

const int THREADS = 16;
const usz CHUNK_BYTES = 4_194_304;
const int NUM_TASKS = 64;

fn uint rotr32(uint x, uint n) @inline
{
	return (x >> n) | (x << (32u - n));
}

fn uint load_u32_le(char* p) @inline
{
	return (uint)p[0] | ((uint)p[1] << 8) | ((uint)p[2] << 16) | ((uint)p[3] << 24);
}

fn void g_fn(uint* st, int a, int b, int c, int d, uint mx, uint my) @inline
{
	st[a] = st[a] + st[b] + mx;
	st[d] = rotr32(st[d] ^ st[a], 16);
	st[c] = st[c] + st[d];
	st[b] = rotr32(st[b] ^ st[c], 12);
	st[a] = st[a] + st[b] + my;
	st[d] = rotr32(st[d] ^ st[a], 8);
	st[c] = st[c] + st[d];
	st[b] = rotr32(st[b] ^ st[c], 7);
}

fn void blake3_compress(
	uint* cv,
	uint* block_words,
	ulong counter,
	uint block_len,
	uint flags,
	uint* out
)
{
	uint[16] st;
	uint[16] m;
	for (int i = 0; i < 8; i++) st[i] = cv[i];
	st[8] = IV[0];
	st[9] = IV[1];
	st[10] = IV[2];
	st[11] = IV[3];
	st[12] = (uint)counter;
	st[13] = (uint)(counter >> 32);
	st[14] = block_len;
	st[15] = flags;
	for (int i = 0; i < 16; i++) m[i] = block_words[i];

	for (int r = 0; r < 7; r++)
	{
		g_fn(&st[0], 0, 4, 8,  12, m[0],  m[1]);
		g_fn(&st[0], 1, 5, 9,  13, m[2],  m[3]);
		g_fn(&st[0], 2, 6, 10, 14, m[4],  m[5]);
		g_fn(&st[0], 3, 7, 11, 15, m[6],  m[7]);
		g_fn(&st[0], 0, 5, 10, 15, m[8],  m[9]);
		g_fn(&st[0], 1, 6, 11, 12, m[10], m[11]);
		g_fn(&st[0], 2, 7, 8,  13, m[12], m[13]);
		g_fn(&st[0], 3, 4, 9,  14, m[14], m[15]);
		if (r < 6)
		{
			uint[16] tmp;
			for (int i = 0; i < 16; i++) tmp[i] = m[MSG_PERM[i]];
			for (int i = 0; i < 16; i++) m[i] = tmp[i];
		}
	}

	for (int i = 0; i < 8; i++)
	{
		out[i] = st[i] ^ st[i + 8];
		out[i + 8] = st[i + 8] ^ cv[i];
	}
}

fn void hash_chunk_1024(char* chunk, ulong chunk_counter, uint* out_cv)
{
	uint[8] cv;
	uint[16] words;
	uint[16] out;
	for (int i = 0; i < 8; i++) cv[i] = IV[i];
	for (int b = 0; b < 16; b++)
	{
		char* bp = chunk + (usz)b * 64;
		for (int i = 0; i < 16; i++) words[i] = load_u32_le(bp + (usz)i * 4);
		uint fl = 0;
		if (b == 0) fl |= FLAG_CHUNK_START;
		if (b == 15) fl |= FLAG_CHUNK_END;
		blake3_compress(&cv[0], &words[0], chunk_counter, 64u, fl, &out[0]);
		for (int i = 0; i < 8; i++) cv[i] = out[i];
	}
	for (int i = 0; i < 8; i++) out_cv[i] = cv[i];
}

struct WorkerArgs
{
	int tid;
	char* buf;
	char* digests;
}

fn int worker(void* arg)
{
	WorkerArgs* w = (WorkerArgs*)arg;
	uint[8] iv_copy = IV;
	for (int task_id = w.tid; task_id < NUM_TASKS; task_id += THREADS)
	{
		uint[8][32] cv_stack;
		int stack_len = 0;
		ulong local_chunks = 0;
		ulong base_counter = (ulong)task_id * 4096UL;

		for (usz off = 0; off < CHUNK_BYTES; off += 1024)
		{
			uint[8] new_cv;
			hash_chunk_1024(w.buf + off, base_counter + local_chunks, &new_cv[0]);
			local_chunks++;
			ulong total_chunks = local_chunks;
			while ((total_chunks & 1UL) == 0)
			{
				uint[16] words;
				uint[16] out;
				stack_len--;
				for (int i = 0; i < 8; i++) words[i] = cv_stack[stack_len][i];
				for (int i = 0; i < 8; i++) words[8 + i] = new_cv[i];
				uint fl = FLAG_PARENT;
				if (total_chunks == 4096UL && stack_len == 0) fl |= FLAG_ROOT;
				blake3_compress(&iv_copy[0], &words[0], 0, 64u, fl, &out[0]);
				for (int i = 0; i < 8; i++) new_cv[i] = out[i];
				total_chunks >>= 1;
			}
			for (int i = 0; i < 8; i++) cv_stack[stack_len][i] = new_cv[i];
			stack_len++;
		}

		char* dst = w.digests + (usz)task_id * 32;
		for (int i = 0; i < 8; i++)
		{
			uint word = cv_stack[0][i];
			dst[i * 4 + 0] = (char)(word & 0xFF);
			dst[i * 4 + 1] = (char)((word >> 8) & 0xFF);
			dst[i * 4 + 2] = (char)((word >> 16) & 0xFF);
			dst[i * 4 + 3] = (char)((word >> 24) & 0xFF);
		}
	}
	return 0;
}

fn int main()
{
	char[] buf = mem::alloc_array(char, (sz)CHUNK_BYTES);
	defer free(buf.ptr);
	for (usz i = 0; i < CHUNK_BYTES; i++)
	{
		buf[i] = (char)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
	}

	char[NUM_TASKS * 32] digests;
	Thread[THREADS] th;
	WorkerArgs[THREADS] args;
	for (int t = 0; t < THREADS; t++)
	{
		args[t].tid = t;
		args[t].buf = buf.ptr;
		args[t].digests = &digests[0];
		th[t].create(&worker, &args[t])!!;
	}
	for (int t = 0; t < THREADS; t++)
	{
		th[t].join()!!;
	}

	char[32] xor_d;
	ulong fnv = 14695981039346656037UL;
	for (int t = 0; t < NUM_TASKS; t++)
	{
		for (int k = 0; k < 32; k++)
		{
			char b = digests[t * 32 + k];
			xor_d[k] ^= b;
			fnv = (fnv ^ (ulong)b) * 1099511628211UL;
		}
	}

	io::printf("RESULT=");
	for (int k = 0; k < 32; k++) io::printf("%02x", xor_d[k]);
	io::printfn(":%d", fnv);
	return 0;
}
