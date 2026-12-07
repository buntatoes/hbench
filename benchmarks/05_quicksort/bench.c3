module bench;

import std::io;

fn void insertion_sort(ulong* a, usz lo, usz hi)
{
	for (usz i = lo + 1; i <= hi; i++)
	{
		ulong key = a[i];
		usz j = i;
		while (j > lo && a[j - 1] > key)
		{
			a[j] = a[j - 1];
			j--;
		}
		a[j] = key;
	}
}

fn void quicksort(ulong* a, usz n)
{
	if (n <= 1) return;
	usz[128] stack_lo;
	usz[128] stack_hi;
	usz sp = 0;
	stack_lo[sp] = 0;
	stack_hi[sp] = n - 1;
	sp++;

	while (sp > 0)
	{
		sp--;
		usz lo = stack_lo[sp];
		usz hi = stack_hi[sp];

		while (hi > lo)
		{
			if (hi - lo <= 16)
			{
				insertion_sort(a, lo, hi);
				break;
			}
			usz mid = lo + ((hi - lo) >> 1);
			if (a[mid] < a[lo]) { ulong t = a[lo]; a[lo] = a[mid]; a[mid] = t; }
			if (a[hi] < a[lo])  { ulong t = a[lo]; a[lo] = a[hi];  a[hi] = t;  }
			if (a[hi] < a[mid]) { ulong t = a[mid]; a[mid] = a[hi]; a[hi] = t; }
			ulong pivot = a[mid];

			usz i = lo;
			usz j = hi;
			while (true)
			{
				while (a[i] < pivot) i++;
				while (a[j] > pivot) j--;
				if (i >= j) break;
				ulong t = a[i];
				a[i] = a[j];
				a[j] = t;
				i++;
				j--;
			}

			if (j - lo < hi - (j + 1))
			{
				if (j + 1 < hi)
				{
					stack_lo[sp] = j + 1;
					stack_hi[sp] = hi;
					sp++;
				}
				hi = j;
			}
			else
			{
				if (lo < j)
				{
					stack_lo[sp] = lo;
					stack_hi[sp] = j;
					sp++;
				}
				lo = j + 1;
			}
		}
	}
}

fn int main()
{
	const usz N = 2_000_000;
	ulong[] a = mem::alloc_array(ulong, N);
	defer free(a.ptr);

	ulong s = 0x123456789ABCDEF0UL;
	for (usz i = 0; i < N; i++)
	{
		s += 0x9E3779B97F4A7C15UL;
		ulong z = s;
		z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
		z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
		a[i] = z ^ (z >> 31);
	}

	quicksort(a.ptr, N);

	int ok = 1;
	for (usz i = 1; i < N; i++)
	{
		if (a[i - 1] > a[i])
		{
			ok = 0;
			break;
		}
	}

	io::printfn("RESULT=%d:%d:%d:%d", ok, a[0], a[N >> 1], a[N - 1]);
	return 0;
}
