using System;
using System.Globalization;

class Program
{
    static void InsertionSort(ulong[] a, int lo, int hi)
    {
        for (int i = lo + 1; i <= hi; i++)
        {
            ulong key = a[i];
            int j = i;
            while (j > lo && a[j - 1] > key)
            {
                a[j] = a[j - 1];
                j--;
            }
            a[j] = key;
        }
    }

    static void Quicksort(ulong[] a, int n)
    {
        if (n <= 1) return;
        Span<int> stackLo = stackalloc int[128];
        Span<int> stackHi = stackalloc int[128];
        int sp = 0;
        stackLo[sp] = 0;
        stackHi[sp] = n - 1;
        sp++;

        while (sp > 0)
        {
            sp--;
            int lo = stackLo[sp];
            int hi = stackHi[sp];

            while (hi > lo)
            {
                if (hi - lo <= 16)
                {
                    InsertionSort(a, lo, hi);
                    break;
                }
                int mid = lo + ((hi - lo) >> 1);
                if (a[mid] < a[lo]) { ulong t = a[lo]; a[lo] = a[mid]; a[mid] = t; }
                if (a[hi] < a[lo])  { ulong t = a[lo]; a[lo] = a[hi];  a[hi] = t;  }
                if (a[hi] < a[mid]) { ulong t = a[mid]; a[mid] = a[hi]; a[hi] = t; }
                ulong pivot = a[mid];

                int i = lo;
                int j = hi;
                for (; ; )
                {
                    while (a[i] < pivot) i++;
                    while (a[j] > pivot) j--;
                    if (i >= j) break;
                    ulong t = a[i];
                    a[i] = a[j];
                    a[j] = t;
                    i++;
                    j--;
                }

                if (j - lo < hi - (j + 1))
                {
                    if (j + 1 < hi)
                    {
                        stackLo[sp] = j + 1;
                        stackHi[sp] = hi;
                        sp++;
                    }
                    hi = j;
                }
                else
                {
                    if (lo < j)
                    {
                        stackLo[sp] = lo;
                        stackHi[sp] = j;
                        sp++;
                    }
                    lo = j + 1;
                }
            }
        }
    }

    static void Main()
    {
        const int n = 2000000;
        ulong[] a = new ulong[n];

        unchecked
        {
            ulong s = 0x123456789ABCDEF0UL;
            for (int i = 0; i < n; i++)
            {
                s += 0x9E3779B97F4A7C15UL;
                ulong z = s;
                z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
                z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
                a[i] = z ^ (z >> 31);
            }
        }

        Quicksort(a, n);

        int ok = 1;
        for (int i = 1; i < n; i++)
        {
            if (a[i - 1] > a[i])
            {
                ok = 0;
                break;
            }
        }

        Console.WriteLine(string.Create(
            CultureInfo.InvariantCulture,
            $"RESULT={ok}:{a[0]}:{a[n >> 1]}:{a[n - 1]}"));
    }
}
