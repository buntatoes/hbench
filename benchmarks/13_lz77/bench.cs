using System;
using System.Globalization;
using System.Runtime.CompilerServices;

class Program
{
    const int CORPUS_LEN = 16 * 1024 * 1024;
    const int HASH_SIZE = 65536;
    const int MAX_DIST = 32767;
    const int MAX_MATCH = 131;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static uint LoadU32Le(byte[] p, int off)
    {
        return (uint)p[off] | ((uint)p[off + 1] << 8) | ((uint)p[off + 2] << 16) | ((uint)p[off + 3] << 24);
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static uint Hash4(uint v)
    {
        return unchecked((v * 2654435761u) >> 16);
    }

    static int Lz77Compress(byte[] src, int n, byte[] dst)
    {
        uint[] ht = new uint[HASH_SIZE];
        Array.Fill(ht, 0xFFFFFFFFu);

        int ip = 0;
        int op = 0;
        int litStart = 0;

        while (ip + 4 <= n)
        {
            uint h = Hash4(LoadU32Le(src, ip));
            uint cand = ht[h];
            ht[h] = (uint)ip;

            int bestLen = 0;
            int bestDist = 0;
            if (cand != 0xFFFFFFFFu && ip > (int)cand && (ip - (int)cand) <= MAX_DIST)
            {
                int candIdx = (int)cand;
                int dist = ip - candIdx;
                int maxL = n - ip;
                if (maxL > MAX_MATCH) maxL = MAX_MATCH;
                int mlen = 0;
                while (mlen < maxL && src[candIdx + mlen] == src[ip + mlen])
                {
                    mlen++;
                }
                if (mlen >= 4)
                {
                    bestLen = mlen;
                    bestDist = dist;
                }
            }

            if (bestLen >= 4)
            {
                while (litStart < ip)
                {
                    int chunk = ip - litStart;
                    if (chunk > 128) chunk = 128;
                    dst[op++] = (byte)(chunk - 1);
                    Buffer.BlockCopy(src, litStart, dst, op, chunk);
                    op += chunk;
                    litStart += chunk;
                }
                dst[op++] = (byte)(128 + (bestLen - 4));
                dst[op++] = (byte)(bestDist & 0xFF);
                dst[op++] = (byte)((bestDist >> 8) & 0xFF);

                int nextIp = ip + bestLen;
                int cur = ip + 1;
                while (cur < nextIp && cur + 4 <= n)
                {
                    ht[Hash4(LoadU32Le(src, cur))] = (uint)cur;
                    cur++;
                }
                ip = nextIp;
                litStart = ip;
            }
            else
            {
                ip++;
            }
        }

        while (litStart < n)
        {
            int chunk = n - litStart;
            if (chunk > 128) chunk = 128;
            dst[op++] = (byte)(chunk - 1);
            Buffer.BlockCopy(src, litStart, dst, op, chunk);
            op += chunk;
            litStart += chunk;
        }

        return op;
    }

    static int Lz77Decompress(byte[] src, int compLen, byte[] dst)
    {
        int ip = 0;
        int op = 0;
        while (ip < compLen)
        {
            byte tag = src[ip++];
            if (tag < 128)
            {
                int len = tag + 1;
                Buffer.BlockCopy(src, ip, dst, op, len);
                ip += len;
                op += len;
            }
            else
            {
                int len = (tag - 128) + 4;
                int dist = src[ip] | (src[ip + 1] << 8);
                ip += 2;
                int matchPos = op - dist;
                for (int k = 0; k < len; k++)
                {
                    dst[op + k] = dst[matchPos + k];
                }
                op += len;
            }
        }
        return op;
    }

    static void Main()
    {
        byte[] src = new byte[CORPUS_LEN];
        byte[] comp = new byte[CORPUS_LEN + CORPUS_LEN / 32 + 64];
        byte[] dec = new byte[CORPUS_LEN];

        ReadOnlySpan<byte> phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"u8;
        int plen = phrase.Length;
        ulong rng = 0x123456789ABCDEF0UL;
        int pos = 0;

        unchecked
        {
            while (pos < CORPUS_LEN)
            {
                rng += 0x9E3779B97F4A7C15UL;
                ulong z = rng;
                z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
                z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
                z = z ^ (z >> 31);
                if ((z & 3UL) != 0)
                {
                    int take = CORPUS_LEN - pos;
                    if (take > plen) take = plen;
                    phrase.Slice(0, take).CopyTo(src.AsSpan(pos));
                    if (take > 12) src[pos + 11] = (byte)('0' + ((z >> 4) & 7UL));
                    pos += take;
                }
                else
                {
                    int run = 8 + (int)((z >> 8) & 15UL);
                    if (run > CORPUS_LEN - pos) run = CORPUS_LEN - pos;
                    for (int k = 0; k < run; k++)
                    {
                        src[pos + k] = (byte)(((z >> ((k & 7) * 8)) ^ (ulong)(pos + k)) & 0xFFUL);
                    }
                    pos += run;
                }
            }
        }

        int compLen = Lz77Compress(src, CORPUS_LEN, comp);
        int decLen = Lz77Decompress(comp, compLen, dec);
        if (decLen != CORPUS_LEN || !src.AsSpan().SequenceEqual(dec))
        {
            throw new InvalidOperationException("LZ77 round-trip verification failed");
        }

        ulong h = 14695981039346656037UL;
        unchecked
        {
            for (int i = 0; i < CORPUS_LEN; i++)
            {
                h = (h ^ (ulong)dec[i]) * 1099511628211UL;
            }
        }

        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={compLen}:{h}"));
    }
}
