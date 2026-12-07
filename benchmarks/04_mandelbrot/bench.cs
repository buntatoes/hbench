using System;
using System.Globalization;

class Program
{
    static void RunMandelbrot(int w, int h, int maxIter, out ulong outInside, out ulong outHash)
    {
        int rowBytes = w >> 3;
        byte[] img = new byte[rowBytes * h];

        ulong inside = 0;
        double invW = 2.0 / (double)w;
        double invH = 2.0 / (double)h;

        for (int y = 0; y < h; y++)
        {
            double ci = (double)y * invH - 1.0;
            int rowOff = y * rowBytes;
            byte byteAcc = 0;
            for (int x = 0; x < w; x++)
            {
                double cr = (double)x * invW - 1.5;
                double zr = 0.0, zi = 0.0;
                int iter = 0;
                while (iter < maxIter)
                {
                    double zr2 = zr * zr;
                    double zi2 = zi * zi;
                    if (zr2 + zi2 > 4.0) break;
                    zi = 2.0 * zr * zi + ci;
                    zr = zr2 - zi2 + cr;
                    iter++;
                }
                byteAcc = (byte)(byteAcc << 1);
                if (iter == maxIter)
                {
                    byteAcc |= 1;
                    inside++;
                }
                if ((x & 7) == 7)
                {
                    img[rowOff + (x >> 3)] = byteAcc;
                    byteAcc = 0;
                }
            }
        }

        ulong hash = 14695981039346656037UL;
        int total = rowBytes * h;
        unchecked
        {
            for (int i = 0; i < total; i++)
            {
                hash = (hash ^ (ulong)img[i]) * 1099511628211UL;
            }
        }

        outInside = inside;
        outHash = hash;
    }

    static void Main()
    {
        RunMandelbrot(2048, 2048, 256, out ulong inside, out ulong hash);
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={inside}:{hash}"));
    }
}
