module bench;

import std::io;

fn void run_mandelbrot(usz w, usz h, int max_iter, ulong* out_inside, ulong* out_hash)
{
	usz row_bytes = w >> 3;
	char[] img = mem::new_array(char, (sz)(row_bytes * h));
	defer free(img.ptr);

	ulong inside = 0;
	double inv_w = 2.0 / (double)w;
	double inv_h = 2.0 / (double)h;

	for (usz y = 0; y < h; y++)
	{
		double ci = (double)y * inv_h - 1.0;
		char* row = &img[y * row_bytes];
		char byte_acc = 0;
		for (usz x = 0; x < w; x++)
		{
			double cr = (double)x * inv_w - 1.5;
			double zr = 0.0;
			double zi = 0.0;
			int iter = 0;
			while (iter < max_iter)
			{
				double zr2 = zr * zr;
				double zi2 = zi * zi;
				if (zr2 + zi2 > 4.0) break;
				zi = 2.0 * zr * zi + ci;
				zr = zr2 - zi2 + cr;
				iter++;
			}
			byte_acc <<= 1;
			if (iter == max_iter)
			{
				byte_acc |= 1;
				inside++;
			}
			if ((x & 7) == 7)
			{
				row[x >> 3] = byte_acc;
				byte_acc = 0;
			}
		}
	}

	ulong hash = 14695981039346656037UL;
	usz total = row_bytes * h;
	for (usz i = 0; i < total; i++)
	{
		hash = (hash ^ (ulong)img[i]) * 1099511628211UL;
	}

	*out_inside = inside;
	*out_hash = hash;
}

fn int main()
{
	ulong inside = 0;
	ulong hash = 0;
	run_mandelbrot(2048, 2048, 256, &inside, &hash);
	io::printfn("RESULT=%d:%d", inside, hash);
	return 0;
}
