using System;
using System.Globalization;
using System.Runtime.CompilerServices;

class Program
{
    const int NUM_NODES = 200000;
    const int DEG = 6;
    const int NUM_EDGES = NUM_NODES * DEG;
    const ulong INF_DIST = 0x3fffffffffffffffUL;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static ulong SplitMix64(ref ulong state)
    {
        unchecked
        {
            ulong z = (state += 0x9e3779b97f4a7c15UL);
            z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9UL;
            z = (z ^ (z >> 27)) * 0x94d049bb133111ebUL;
            return z ^ (z >> 31);
        }
    }

    struct HeapItem
    {
        public ulong Dist;
        public uint Node;
    }

    static void HeapPush(ref HeapItem[] buf, ref int len, ulong dist, uint node)
    {
        if (len == buf.Length)
        {
            int ncap = (buf.Length == 0) ? 1024 : (buf.Length * 2);
            Array.Resize(ref buf, ncap);
        }
        int i = len++;
        HeapItem[] h = buf;
        while (i > 0)
        {
            int p = (i - 1) >> 1;
            if (h[p].Dist <= dist) break;
            h[i] = h[p];
            i = p;
        }
        h[i].Dist = dist;
        h[i].Node = node;
    }

    static HeapItem HeapPop(HeapItem[] h, ref int len)
    {
        HeapItem top = h[0];
        int n = --len;
        if (n > 0)
        {
            HeapItem last = h[n];
            int i = 0;
            for (; ; )
            {
                int l = (i << 1) + 1;
                if (l >= n) break;
                int r = l + 1;
                int c = (r < n && h[r].Dist < h[l].Dist) ? r : l;
                if (last.Dist <= h[c].Dist) break;
                h[i] = h[c];
                i = c;
            }
            h[i] = last;
        }
        return top;
    }

    static void Main()
    {
        uint[] to = new uint[NUM_EDGES];
        uint[] wt = new uint[NUM_EDGES];
        ulong[] dist = new ulong[NUM_NODES];

        ulong rng = 0x123456789abcdef0UL;
        for (uint u = 0; u < NUM_NODES; u++)
        {
            int b = (int)u * DEG;
            to[b] = (u + 1 < NUM_NODES) ? (u + 1) : 0;
            wt[b] = (uint)((SplitMix64(ref rng) % 997UL) + 1UL);
            for (int k = 1; k < DEG; k++)
            {
                ulong r1 = SplitMix64(ref rng);
                ulong r2 = SplitMix64(ref rng);
                to[b + k] = (uint)(r1 % (ulong)NUM_NODES);
                wt[b + k] = (uint)((r2 % 997UL) + 1UL);
            }
        }

        HeapItem[] heap = Array.Empty<HeapItem>();
        ulong checksum = 0;
        ulong maxDist = 0;

        unchecked
        {
            for (uint src = 0; src < 3; src++)
            {
                Array.Fill(dist, INF_DIST);
                int hlen = 0;
                dist[src] = 0;
                HeapPush(ref heap, ref hlen, 0, src);

                while (hlen > 0)
                {
                    HeapItem cur = HeapPop(heap, ref hlen);
                    if (cur.Dist > dist[cur.Node]) continue;
                    int b = (int)cur.Node * DEG;
                    for (int k = 0; k < DEG; k++)
                    {
                        uint v = to[b + k];
                        ulong nd = cur.Dist + (ulong)wt[b + k];
                        if (nd < dist[v])
                        {
                            dist[v] = nd;
                            HeapPush(ref heap, ref hlen, nd, v);
                        }
                    }
                }

                for (int i = 0; i < NUM_NODES; i++)
                {
                    checksum += dist[i];
                    if (dist[i] > maxDist) maxDist = dist[i];
                }
            }
        }

        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={checksum} {maxDist}"));
    }
}
