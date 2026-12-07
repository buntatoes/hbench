using System;
using System.Numerics;
using System.Runtime.CompilerServices;
using System.Text;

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

    static void Main()
    {
        const int bufLen = 1048576; // 1 MiB = 1024 chunks of 1024 bytes
        byte[] buf = new byte[bufLen];
        unchecked
        {
            for (int i = 0; i < bufLen; i++)
            {
                buf[i] = (byte)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
            }
        }

        uint[] cvStack = new uint[54 * 8];
        int stackLen = 0;
        ulong chunkCounter = 0;

        Span<uint> newCv = stackalloc uint[8];
        Span<uint> words = stackalloc uint[16];
        Span<uint> outWords = stackalloc uint[16];

        for (int rep = 0; rep < 128; rep++)
        {
            for (int off = 0; off < bufLen; off += 1024)
            {
                HashChunk1024(buf.AsSpan(off, 1024), chunkCounter, newCv);
                chunkCounter++;
                ulong totalChunks = chunkCounter;
                while ((totalChunks & 1UL) == 0)
                {
                    stackLen--;
                    int stackOff = stackLen * 8;
                    for (int i = 0; i < 8; i++) words[i] = cvStack[stackOff + i];
                    for (int i = 0; i < 8; i++) words[8 + i] = newCv[i];
                    uint fl = FLAG_PARENT;
                    if (totalChunks == 131072UL && stackLen == 0) fl |= FLAG_ROOT;
                    Blake3Compress(IV, words, 0, 64u, fl, outWords);
                    for (int i = 0; i < 8; i++) newCv[i] = outWords[i];
                    totalChunks >>= 1;
                }
                int pushOff = stackLen * 8;
                for (int i = 0; i < 8; i++) cvStack[pushOff + i] = newCv[i];
                stackLen++;
            }
        }

        Span<byte> digest = stackalloc byte[32];
        for (int i = 0; i < 8; i++)
        {
            uint w = cvStack[i];
            digest[i * 4 + 0] = (byte)(w & 0xFFu);
            digest[i * 4 + 1] = (byte)((w >> 8) & 0xFFu);
            digest[i * 4 + 2] = (byte)((w >> 16) & 0xFFu);
            digest[i * 4 + 3] = (byte)((w >> 24) & 0xFFu);
        }

        var sb = new StringBuilder(7 + 64);
        sb.Append("RESULT=");
        for (int i = 0; i < 32; i++) sb.Append(digest[i].ToString("x2"));
        Console.WriteLine(sb.ToString());
    }
}
