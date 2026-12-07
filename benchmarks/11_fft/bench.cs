using System;
using System.Globalization;

class Program
{
    const int FFT_N = 262144;
    const int FFT_PASSES = 12;
    const double PI = 3.14159265358979323846;

    static void FftInplace(double[] re, double[] im, int n)
    {
        int j = 0;
        for (int i = 1; i < n; i++)
        {
            int bit = n >> 1;
            while ((j & bit) != 0)
            {
                j ^= bit;
                bit >>= 1;
            }
            j ^= bit;
            if (i < j)
            {
                double tr = re[i]; re[i] = re[j]; re[j] = tr;
                double ti = im[i]; im[i] = im[j]; im[j] = ti;
            }
        }

        for (int len = 2; len <= n; len <<= 1)
        {
            int half = len >> 1;
            double ang = -2.0 * PI / (double)len;
            double wlenR = Math.Cos(ang);
            double wlenI = Math.Sin(ang);
            for (int i = 0; i < n; i += len)
            {
                double wr = 1.0;
                double wi = 0.0;
                for (int k = 0; k < half; k++)
                {
                    int u = i + k;
                    int v = u + half;
                    double vr = re[v] * wr - im[v] * wi;
                    double vi = re[v] * wi + im[v] * wr;
                    double ur = re[u];
                    double ui = im[u];
                    re[u] = ur + vr;
                    im[u] = ui + vi;
                    re[v] = ur - vr;
                    im[v] = ui - vi;
                    double nwr = wr * wlenR - wi * wlenI;
                    double nwi = wr * wlenI + wi * wlenR;
                    wr = nwr;
                    wi = nwi;
                }
            }
        }
    }

    static void Main()
    {
        double[] re = new double[FFT_N];
        double[] im = new double[FFT_N];

        double sumR = 0.0;
        double sumI = 0.0;
        for (int p = 0; p < FFT_PASSES; p++)
        {
            for (int i = 0; i < FFT_N; i++)
            {
                int v1 = (i * 73 + p * 31 + 19) & 1023;
                int v2 = (i * 19 + p * 97 + 7) & 1023;
                re[i] = ((double)v1 - 512.0) / 512.0;
                im[i] = ((double)v2 - 512.0) / 1024.0;
            }
            FftInplace(re, im, FFT_N);
            for (int i = 0; i < FFT_N; i += 17)
            {
                sumR += re[i];
                sumI += im[i];
            }
        }

        long qr = (long)(sumR * 100.0 + (sumR < 0.0 ? -0.5 : 0.5));
        long qi = (long)(sumI * 100.0 + (sumI < 0.0 ? -0.5 : 0.5));
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={qr}:{qi}"));
    }
}
