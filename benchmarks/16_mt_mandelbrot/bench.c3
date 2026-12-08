module bench;

import std::io;
import std::thread;

const usz WIDTH = 4096;
const usz HEIGHT = 4096;
const int MAX_ITER = 256;
const int THREADS = 16;

struct WorkerArgs
{
	int tid;
	char* img;
	ulong inside;
	ulong iters;
	ulong hash;
}

fn int worker(void* arg)
{
	WorkerArgs* w = (WorkerArgs*)arg;
	usz row_bytes = WIDTH >> 3;
	double inv_w = 2.0 / (double)WIDTH;
	double inv_h = 2.0 / (double)HEIGHT;
	ulong inside = 0;
	ulong total_iters = 0;
	ulong xor_hash = 0;

	for (usz y = (usz)w.tid; y < HEIGHT; y += (usz)THREADS)
	{
		double ci = (double)y * inv_h - 1.0;
		char* row = w.img + y * row_bytes;
		char byte_acc = 0;
		ulong rh = 14695981039346656037UL ^ ((ulong)(y + 1) * 0x9E3779B97F4A7C15UL);
		for (usz x = 0; x < WIDTH; x++)
		{
			double cr = (double)x * inv_w - 1.5;
			double zr = 0.0;
			double zi = 0.0;
			int iter = 0;
			while (iter < MAX_ITER)
			{
				double zr2 = zr * zr;
				double zi2 = zi * zi;
				if (zr2 + zi2 > 4.0) break;
				zi = 2.0 * zr * zi + ci;
				zr = zr2 - zi2 + cr;
				iter++;
			}
			total_iters += (ulong)iter;
			byte_acc <<= 1;
			if (iter == MAX_ITER)
			{
				byte_acc |= 1;
				inside++;
			}
			if ((x & 7) == 7)
			{
				row[x >> 3] = byte_acc;
				rh = (rh ^ (ulong)byte_acc) * 1099511628211UL;
				byte_acc = 0;
			}
		}
		xor_hash ^= rh;
	}

	w.inside = inside;
	w.iters = total_iters;
	w.hash = xor_hash;
	return 0;
}

fn int main()
{
	usz total = (WIDTH >> 3) * HEIGHT;
	char[] img = mem::new_array(char, (sz)total);
	defer free(img.ptr);

	Thread[THREADS] th;
	WorkerArgs[THREADS] args;
	for (int i = 0; i < THREADS; i++)
	{
		args[i].tid = i;
		args[i].img = img.ptr;
		th[i].create(&worker, &args[i])!!;
	}

	ulong inside = 0;
	ulong iters = 0;
	ulong hash = 0;
	for (int i = 0; i < THREADS; i++)
	{
		th[i].join()!!;
		inside += args[i].inside;
		iters += args[i].iters;
		hash ^= args[i].hash;
	}

	io::printfn("RESULT=%d:%d:%d", inside, iters, hash);
	return 0;
}
