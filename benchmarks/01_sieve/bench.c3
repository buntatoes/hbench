module bench;

import std::io;

fn void run_sieve(usz limit, ulong* out_count, ulong* out_xor)
{
	usz max_k = (limit - 1) >> 1;
	usz nbytes = (max_k >> 3) + 1;
	char[] bits = mem::new_array(char, (sz)nbytes);
	defer free(bits.ptr);

	for (usz k = 1; ; k++)
	{
		usz p = (k << 1) + 1;
		if (p * p > limit) break;
		if (((bits[k >> 3] >> (k & 7)) & 1) == 0)
		{
			usz j = (p * p - 1) >> 1;
			while (j <= max_k)
			{
				bits[j >> 3] |= (char)(1u << (j & 7));
				j += p;
			}
		}
	}

	ulong count = 1;
	ulong xsum = 2;
	for (usz k = 1; k <= max_k; k++)
	{
		if (((bits[k >> 3] >> (k & 7)) & 1) == 0)
		{
			count++;
			xsum ^= (ulong)((k << 1) + 1);
		}
	}

	*out_count = count;
	*out_xor = xsum;
}

fn int main()
{
	ulong count = 0;
	ulong xsum = 0;
	run_sieve(100_000_000, &count, &xsum);
	io::printfn("RESULT=%d:%d", count, xsum);
	return 0;
}
