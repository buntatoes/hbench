using System;
using System.Globalization;

class Program
{
    static void RunMatmul(int n, out long outTrace, out long outSample)
    {
        int nn = n * n;
        double[] a = new double[nn];
        double[] b = new double[nn];
        double[] c = new double[nn];

        for (int i = 0; i < n; i++)
        {
            for (int j = 0; j < n; j++)
            {
                a[i * n + j] = ((double)((i * 131 + j * 17) % 1024) - 512.0) / 512.0;
                b[i * n + j] = ((double)((i * 37 + j * 97) % 1024) - 512.0) / 512.0;
            }
        }

        for (int i = 0; i < n; i++)
        {
            Span<double> ci = c.AsSpan(i * n, n);
            int aiOff = i * n;
            for (int k = 0; k < n; k++)
            {
                double aik = a[aiOff + k];
                ReadOnlySpan<double> bk = b.AsSpan(k * n, n);
                for (int j = 0; j < n; j++)
                {
                    ci[j] += aik * bk[j];
                }
            }
        }

        double trace = 0.0;
        for (int i = 0; i < n; i++)
        {
            trace += c[i * n + i];
        }
        double sample = 0.0;
        for (int idx = 0; idx < nn; idx += 7)
        {
            sample += c[idx];
        }

        outTrace = (long)(trace * 1000000.0 + (trace < 0.0 ? -0.5 : 0.5));
        outSample = (long)(sample * 1000000.0 + (sample < 0.0 ? -0.5 : 0.5));
    }

    static void Main()
    {
        RunMatmul(512, out long tr, out long sp);
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={tr}:{sp}"));
    }
}
