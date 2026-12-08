using System;
using System.Globalization;
using System.Threading;

class Program
{
    const int Width = 4096;
    const int Height = 4096;
    const int MaxIter = 256;
    const int NumThreads = 16;

    struct WorkerOut
    {
        public ulong Inside;
        public ulong Iters;
        public ulong Hash;
    }

    static void RunWorker(int tid, byte[] img, WorkerOut[] outs)
    {
        int rowBytes = Width >> 3;
        double invW = 2.0 / Width;
        double invH = 2.0 / Height;
        ulong inside = 0;
        ulong totalIters = 0;
        ulong xorHash = 0;

        for (int y = tid; y < Height; y += NumThreads)
        {
            double ci = y * invH - 1.0;
            int rowOff = y * rowBytes;
            byte byteAcc = 0;
            ulong rh = 14695981039346656037UL ^ ((ulong)(y + 1) * 0x9E3779B97F4A7C15UL);
            for (int x = 0; x < Width; x++)
            {
                double cr = x * invW - 1.5;
                double zr = 0.0;
                double zi = 0.0;
                int iter = 0;
                while (iter < MaxIter)
                {
                    double zr2 = zr * zr;
                    double zi2 = zi * zi;
                    if (zr2 + zi2 > 4.0) break;
                    zi = 2.0 * zr * zi + ci;
                    zr = zr2 - zi2 + cr;
                    iter++;
                }
                totalIters += (ulong)iter;
                byteAcc <<= 1;
                if (iter == MaxIter)
                {
                    byteAcc |= 1;
                    inside++;
                }
                if ((x & 7) == 7)
                {
                    img[rowOff + (x >> 3)] = byteAcc;
                    rh = (rh ^ byteAcc) * 1099511628211UL;
                    byteAcc = 0;
                }
            }
            xorHash ^= rh;
        }

        outs[tid].Inside = inside;
        outs[tid].Iters = totalIters;
        outs[tid].Hash = xorHash;
    }

    static void Main()
    {
        int rowBytes = Width >> 3;
        byte[] img = new byte[rowBytes * Height];
        WorkerOut[] outs = new WorkerOut[NumThreads];
        Thread[] threads = new Thread[NumThreads];

        for (int t = 0; t < NumThreads; t++)
        {
            int tid = t;
            threads[t] = new Thread(() => RunWorker(tid, img, outs));
            threads[t].Start();
        }
        for (int t = 0; t < NumThreads; t++)
        {
            threads[t].Join();
        }

        ulong inside = 0;
        ulong iters = 0;
        ulong hash = 0;
        for (int t = 0; t < NumThreads; t++)
        {
            inside += outs[t].Inside;
            iters += outs[t].Iters;
            hash ^= outs[t].Hash;
        }

        Console.WriteLine(string.Create(
            CultureInfo.InvariantCulture,
            $"RESULT={inside}:{iters}:{hash}"));
    }
}
