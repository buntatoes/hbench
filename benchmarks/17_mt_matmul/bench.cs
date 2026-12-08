using System;
using System.Globalization;
using System.Threading;

class Program
{
    const int MatN = 1024;
    const int NumThreads = 16;

    static void Worker(int r0, int r1, double[] a, double[] b, double[] c)
    {
        const int n = MatN;
        for (int i = r0; i < r1; i++)
        {
            int rowI = i * n;
            for (int k = 0; k < n; k++)
            {
                double aik = a[rowI + k];
                int rowK = k * n;
                for (int j = 0; j < n; j++)
                {
                    c[rowI + j] += aik * b[rowK + j];
                }
            }
        }
    }

    static void Main()
    {
        const int n = MatN;
        const int nn = n * n;
        double[] a = new double[nn];
        double[] b = new double[nn];
        double[] c = new double[nn];

        for (int i = 0; i < n; i++)
        {
            for (int j = 0; j < n; j++)
            {
                a[i * n + j] = (((i * 131 + j * 17) % 1024) - 512.0) / 512.0;
                b[i * n + j] = (((i * 37 + j * 97) % 1024) - 512.0) / 512.0;
            }
        }

        Thread[] threads = new Thread[NumThreads];
        int rowsPer = n / NumThreads;
        for (int t = 0; t < NumThreads; t++)
        {
            int r0 = t * rowsPer;
            int r1 = r0 + rowsPer;
            threads[t] = new Thread(() => Worker(r0, r1, a, b, c));
            threads[t].Start();
        }
        for (int t = 0; t < NumThreads; t++)
        {
            threads[t].Join();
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

        long tr = (long)(trace * 1000000.0 + (trace < 0.0 ? -0.5 : 0.5));
        long sp = (long)(sample * 1000000.0 + (sample < 0.0 ? -0.5 : 0.5));
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={tr}:{sp}"));
    }
}
