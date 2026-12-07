using System;
using System.Globalization;

class Program
{
    static void RunSieve(int limit, out ulong outCount, out ulong outXor)
    {
        int maxK = (limit - 1) >> 1;
        int nbytes = (maxK >> 3) + 1;
        byte[] bits = new byte[nbytes];

        for (int k = 1; ; k++)
        {
            int p = (k << 1) + 1;
            if ((long)p * p > limit) break;
            if (((bits[k >> 3] >> (k & 7)) & 1) == 0)
            {
                int j = (p * p - 1) >> 1;
                while (j <= maxK)
                {
                    bits[j >> 3] |= (byte)(1 << (j & 7));
                    j += p;
                }
            }
        }

        ulong count = 1;
        ulong xsum = 2;
        for (int k = 1; k <= maxK; k++)
        {
            if (((bits[k >> 3] >> (k & 7)) & 1) == 0)
            {
                count++;
                xsum ^= (ulong)((k << 1) + 1);
            }
        }

        outCount = count;
        outXor = xsum;
    }

    static void Main()
    {
        RunSieve(100000000, out ulong count, out ulong xsum);
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={count}:{xsum}"));
    }
}
