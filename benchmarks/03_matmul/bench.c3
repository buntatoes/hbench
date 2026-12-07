module bench;

import std::io;

fn void run_matmul(usz n, long* out_trace, long* out_sample)
{
	usz nn = n * n;
	double[] a = mem::alloc_array(double, (sz)nn);
	double[] b = mem::alloc_array(double, (sz)nn);
	double[] c = mem::new_array(double, (sz)nn);
	defer
	{
		free(a.ptr);
		free(b.ptr);
		free(c.ptr);
	}

	for (usz i = 0; i < n; i++)
	{
		for (usz j = 0; j < n; j++)
		{
			a[i * n + j] = ((double)((i * 131 + j * 17) % 1024) - 512.0) / 512.0;
			b[i * n + j] = ((double)((i * 37 + j * 97) % 1024) - 512.0) / 512.0;
		}
	}

	for (usz i = 0; i < n; i++)
	{
		double* ci = &c[i * n];
		for (usz k = 0; k < n; k++)
		{
			double aik = a[i * n + k];
			double* bk = &b[k * n];
			for (usz j = 0; j < n; j++)
			{
				ci[j] += aik * bk[j];
			}
		}
	}

	double trace = 0.0;
	for (usz i = 0; i < n; i++)
	{
		trace += c[i * n + i];
	}
	double sample = 0.0;
	for (usz idx = 0; idx < nn; idx += 7)
	{
		sample += c[idx];
	}

	*out_trace = (long)(trace * 1000000.0 + (trace < 0.0 ? -0.5 : 0.5));
	*out_sample = (long)(sample * 1000000.0 + (sample < 0.0 ? -0.5 : 0.5));
}

fn int main()
{
	long tr = 0;
	long sp = 0;
	run_matmul(512, &tr, &sp);
	io::printfn("RESULT=%d:%d", tr, sp);
	return 0;
}
