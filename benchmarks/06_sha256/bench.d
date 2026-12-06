import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;
import core.stdc.string : memcpy;

immutable uint[64] K = [
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
];

pragma(inline, true)
uint rotr32(uint x, uint n) @nogc nothrow {
    return (x >> n) | (x << (32u - n));
}

struct Sha256 {
    uint[8] h;
    ubyte[64] buf;
    size_t bufLen;
    ulong totalLen;

    void initState() @nogc nothrow {
        h[0] = 0x6a09e667u; h[1] = 0xbb67ae85u; h[2] = 0x3c6ef372u; h[3] = 0xa54ff53au;
        h[4] = 0x510e527fu; h[5] = 0x9b05688cu; h[6] = 0x1f83d9abu; h[7] = 0x5be0cd19u;
        bufLen = 0;
        totalLen = 0;
    }

    void compress(const(ubyte)* blk) @nogc nothrow {
        uint[64] w = void;
        for (int i = 0; i < 16; i++) {
            w[i] = (cast(uint)blk[i * 4] << 24) | (cast(uint)blk[i * 4 + 1] << 16) |
                   (cast(uint)blk[i * 4 + 2] << 8) | cast(uint)blk[i * 4 + 3];
        }
        for (int i = 16; i < 64; i++) {
            uint s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
            uint s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16] + s0 + w[i - 7] + s1;
        }

        uint a = h[0], b = h[1], c = h[2], d = h[3];
        uint e = h[4], f = h[5], g = h[6], hh = h[7];

        for (int i = 0; i < 64; i++) {
            uint s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
            uint ch = (e & f) ^ ((~e) & g);
            uint t1 = hh + s1 + ch + K[i] + w[i];
            uint s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
            uint maj = (a & b) ^ (a & c) ^ (b & c);
            uint t2 = s0 + maj;
            hh = g; g = f; f = e; e = d + t1;
            d = c; c = b; b = a; a = t1 + t2;
        }

        h[0] += a; h[1] += b; h[2] += c; h[3] += d;
        h[4] += e; h[5] += f; h[6] += g; h[7] += hh;
    }

    void update(const(ubyte)* data, size_t len) @nogc nothrow {
        totalLen += cast(ulong)len;
        size_t off = 0;
        if (bufLen > 0) {
            size_t need = 64 - bufLen;
            size_t take = len < need ? len : need;
            memcpy(buf.ptr + bufLen, data, take);
            bufLen += take;
            off += take;
            if (bufLen == 64) {
                compress(buf.ptr);
                bufLen = 0;
            }
        }
        while (off + 64 <= len) {
            compress(data + off);
            off += 64;
        }
        if (off < len) {
            size_t rem = len - off;
            memcpy(buf.ptr + bufLen, data + off, rem);
            bufLen += rem;
        }
    }

    void finish(ubyte* outDigest) @nogc nothrow {
        ulong bits = totalLen * 8UL;
        buf[bufLen++] = 0x80u;
        if (bufLen > 56) {
            while (bufLen < 64) buf[bufLen++] = 0;
            compress(buf.ptr);
            bufLen = 0;
        }
        while (bufLen < 56) buf[bufLen++] = 0;
        for (int i = 0; i < 8; i++) {
            buf[56 + i] = cast(ubyte)((bits >> (56 - i * 8)) & 0xFFu);
        }
        compress(buf.ptr);
        for (int i = 0; i < 8; i++) {
            outDigest[i * 4]     = cast(ubyte)(h[i] >> 24);
            outDigest[i * 4 + 1] = cast(ubyte)(h[i] >> 16);
            outDigest[i * 4 + 2] = cast(ubyte)(h[i] >> 8);
            outDigest[i * 4 + 3] = cast(ubyte)(h[i]);
        }
    }
}

int main() {
    enum size_t chunkLen = 1048576;
    ubyte* chunk = cast(ubyte*)malloc(chunkLen);
    if (chunk is null) abort();
    for (size_t i = 0; i < chunkLen; i++) {
        chunk[i] = cast(ubyte)(((i * 31u + 17u) ^ (i >> 7)) & 0xFFu);
    }

    Sha256 st;
    st.initState();
    for (int r = 0; r < 128; r++) {
        st.update(chunk, chunkLen);
    }
    ubyte[32] digest;
    st.finish(digest.ptr);
    free(chunk);

    printf("RESULT=");
    for (int i = 0; i < 32; i++) {
        printf("%02x", digest[i]);
    }
    printf("\n");
    return 0;
}
