module bench;

import std::io;
import std::math;

const usz FFT_N = 262_144;
const usz FFT_PASSES = 12;
const double PI = 3.14159265358979323846;

fn void fft_inplace(double* re, double* im, usz n)
{
	usz j = 0;
	for (usz i = 1; i < n; i++)
	{
		usz bit = n >> 1;
		while ((j & bit) != 0)
		{
			j ^= bit;
			bit >>= 1;
		}
		j ^= bit;
		if (i < j)
		{
			double tr = re[i];
			re[i] = re[j];
			re[j] = tr;
			double ti = im[i];
			im[i] = im[j];
			im[j] = ti;
		}
	}

	for (usz len = 2; len <= n; len <<= 1)
	{
		usz half = len >> 1;
		double ang = -2.0 * PI / (double)len;
		double wlen_r = math::cos(ang);
		double wlen_i = math::sin(ang);
		for (usz i = 0; i < n; i += len)
		{
			double wr = 1.0;
			double wi = 0.0;
			for (usz k = 0; k < half; k++)
			{
				usz u = i + k;
				usz v = u + half;
				double vr = re[v] * wr - im[v] * wi;
				double vi = re[v] * wi + im[v] * wr;
				double ur = re[u];
				double ui = im[u];
				re[u] = ur + vr;
				im[u] = ui + vi;
				re[v] = ur - vr;
				im[v] = ui - vi;
				double nwr = wr * wlen_r - wi * wlen_i;
				double nwi = wr * wlen_i + wi * wlen_r;
				wr = nwr;
				wi = nwi;
			}
		}
	}
}

fn int main()
{
	double[] re = mem::alloc_array(double, FFT_N);
	double[] im = mem::alloc_array(double, FFT_N);
	defer
	{
		free(re.ptr);
		free(im.ptr);
	}

	double sum_r = 0.0;
	double sum_i = 0.0;
	for (usz p = 0; p < FFT_PASSES; p++)
	{
		for (usz i = 0; i < FFT_N; i++)
		{
			usz v1 = (i * 73 + p * 31 + 19) & 1023;
			usz v2 = (i * 19 + p * 97 + 7) & 1023;
			re[i] = ((double)v1 - 512.0) / 512.0;
			im[i] = ((double)v2 - 512.0) / 1024.0;
		}
		fft_inplace(re.ptr, im.ptr, FFT_N);
		for (usz i = 0; i < FFT_N; i += 17)
		{
			sum_r += re[i];
			sum_i += im[i];
		}
	}

	long qr = (long)(sum_r * 100.0 + (sum_r < 0.0 ? -0.5 : 0.5));
	long qi = (long)(sum_i * 100.0 + (sum_i < 0.0 ? -0.5 : 0.5));
	io::printfn("RESULT=%d:%d", qr, qi);
	return 0;
}
