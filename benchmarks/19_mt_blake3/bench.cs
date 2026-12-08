using System;
using System.Globalization;
using System.Numerics;
using System.Runtime.CompilerServices;
using System.Text;
using System.Threading;

class Program
{
    static readonly uint[] IV =
    {
        0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
        0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u
    };

    static readonly byte[] MSG_PERM = { 2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8 };

    const uint FLAG_CHUNK_START = 1u;
    const uint FLAG_CHUNK_END   = 2u;
    const uint FLAG_PARENT      = 4u;
    const uint FLAG_ROOT        = 8u;

    const int NumThreads = 16;
    const int ChunkBytes = 4 * 1024 * 1024;
    const int NumTasks   = 64;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static uint Rotr32(uint x, int n) => BitOperations.RotateRight(x, n);

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static uint LoadU32Le(ReadOnlySpan<byte> p, int off)
    {
        return (uint)p[off] | ((uint)p[off + 1] << 8) | ((uint)p[off + 2] << 16) | ((uint)p[off + 3] << 24);
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static void G(Span<uint> st, int a, int b, int c, int d, uint mx, uint my)
    {
        unchecked
        {
            st[a] = st[a] + st[b] + mx;
            st[d] = Rotr32(st[d] ^ st[a], 16);
            st[c] = st[c] + st[d];
            st[b] = Rotr32(st[b] ^ st[c], 12);
            st[a] = st[a] + st[b] + my;
            st[d] = Rotr32(st[d] ^ st[a], 8);
            st[c] = st[c] + st[d];
            st[b] = Rotr32(st[b] ^ st[c], 7);
        }
    }

    static void Blake3Compress(
        ReadOnlySpan<uint> cv,
        ReadOnlySpan<uint> blockWords,
        ulong counter,
        uint blockLen,
        uint flags,
        Span<uint> outWords)
    {
        Span<uint> st = stackalloc uint[16];
        Span<uint> m = stackalloc uint[16];
        Span<uint> tmp = stackalloc uint[16];

        for (int i = 0; i < 8; i++) st[i] = cv[i];
        st[8] = IV[0]; st[9] = IV[1]; st[10] = IV[2]; st[11] = IV[3];
        st[12] = (uint)counter;
        st[13] = (uint)(counter >> 32);
        st[14] = blockLen;
        st[15] = flags;
        for (int i = 0; i < 16; i++) m[i] = blockWords[i];

        byte[] perm = MSG_PERM;
        for (int r = 0; r < 7; r++)
        {
            G(st, 0, 4, 8,  12, m[0],  m[1]);
            G(st, 1, 5, 9,  13, m[2],  m[3]);
            G(st, 2, 6, 10, 14, m[4],  m[5]);
            G(st, 3, 7, 11, 15, m[6],  m[7]);
            G(st, 0, 5, 10, 15, m[8],  m[9]);
            G(st, 1, 6, 11, 12, m[10], m[11]);
            G(st, 2, 7, 8,  13, m[12], m[13]);
            G(st, 3, 4, 9,  14, m[14], m[15]);
            if (r < 6)
            {
                for (int i = 0; i < 16; i++) tmp[i] = m[perm[i]];
                for (int i = 0; i < 16; i++) m[i] = tmp[i];
            }
        }

        for (int i = 0; i < 8; i++)
        {
            outWords[i] = st[i] ^ st[i + 8];
            outWords[i + 8] = st[i + 8] ^ cv[i];
        }
    }

    static void HashChunk1024(ReadOnlySpan<byte> chunk, ulong chunkCounter, Span<uint> outCv)
    {
        Span<uint> cv = stackalloc uint[8];
        Span<uint> words = stackalloc uint[16];
        Span<uint> outWords = stackalloc uint[16];
        for (int i = 0; i < 8; i++) cv[i] = IV[i];
        for (int b = 0; b < 16; b++)
        {
            ReadOnlySpan<byte> bp = chunk.Slice(b * 64, 64);
            for (int i = 0; i < 16; i++) words[i] = LoadU32Le(bp, i * 4);
            uint fl = 0;
            if (b == 0) fl |= FLAG_CHUNK_START;
            if (b == 15) fl |= FLAG_CHUNK_END;
            Blake3Compress(cv, words, chunkCounter, 64u, fl, outWords);
            for (int i = 0; i < 8; i++) cv[i] = outWords[i];
        }
        for (int i = 0; i < 8; i++) outCv[i] = cv[i];
    }

    static void RunWorker(int tid, byte[] buf, byte[] digests)
    {
        uint[] cvStack = new uint[32 * 8];
        Span<uint> newCv = stackalloc uint[8];
        Span<uint> words = stackalloc uint[16];
        Span<uint> outWords = stackalloc uint[16];

        for (int taskId = tid; taskId < NumTasks; taskId += NumThreads)
        {
            int stackLen = 0;
            ulong localChunks = 0;
            ulong baseCounter = (ulong)taskId * 4096UL;

            for (int off = 0; off < ChunkBytes; off += 1024)
            {
                HashChunk1024(buf.AsSpan(off, 1024), baseCounter + localChunks, newCv);
                localChunks++;
                ulong totalChunks = localChunks;
                while ((totalChunks & 1UL) == 0)
                {
                    stackLen--;
                    int stackOff = stackLen * 8;
                    for (int i = 0; i < 8; i++) words[i] = cvStack[stackOff + i];
                    for (int i = 0; i < 8; i++) words[8 + i] = newCv[i];
                    uint fl = FLAG_PARENT;
                    if (totalChunks == 4096UL && stackLen == 0) fl |= FLAG_ROOT;
                    Blake3Compress(IV, words, 0, 64u, fl, outWords);
                    for (int i = 0; i < 8; i++) newCv[i] = outWords[i];
                    totalChunks >>= 1;
                }
                int pushOff = stackLen * 8;
                for (int i = 0; i < 8; i++) cvStack[pushOff + i] = newCv[i];
                stackLen++;
            }

            int dstOff = taskId * 32;
            for (int i = 0; i < 8; i++)
            {
                uint w = cvStack[i];
                digests[dstOff + i * 4 + 0] = (byte)(w & 0xFFu);
                digests[dstOff + i * 4 + 1] = (byte)((w >> 8) & 0xFFu);
                digests[dstOff + i * 4 + 2] = (byte)((w >> 16) & 0xFFu);
                digests[dstOff + i * 4 + 3] = (byte)((w >> 24) & 0xFFu);
            }
        }
    }

    static void Main()
    {
        byte[] buf = new byte[ChunkBytes];
        unchecked
        {
            for (int i = 0; i < ChunkBytes; i++)
            {
                buf[i] = (byte)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
            }
        }

        byte[] digests = new byte[NumTasks * 32];
        Thread[] threads = new Thread[NumThreads];
        for (int t = 0; t < NumThreads; t++)
        {
            int tid = t;
            threads[t] = new Thread(() => RunWorker(tid, buf, digests));
            threads[t].Start();
        }
        for (int t = 0; t < NumThreads; t++)
        {
            threads[t].Join();
        }

        byte[] xorD = new byte[32];
        ulong fnv = 14695981039346656037UL;
        for (int t = 0; t < NumTasks; t++)
        {
            for (int k = 0; k < 32; k++)
            {
                byte b = digests[t * 32 + k];
                xorD[k] ^= b;
                fnv = unchecked((fnv ^ b) * 1099511628211UL);
            }
        }

        var sb = new StringBuilder(7 + 64 + 1 + 20);
        sb.Append("RESULT=");
        for (int k = 0; k < 32; k++) sb.Append(xorD[k].ToString("x2"));
        sb.Append(':');
        sb.Append(fnv.ToString(CultureInfo.InvariantCulture));
        Console.WriteLine(sb.ToString());
    }
}
