import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;
import core.thread : Thread;

immutable uint[8] IV = [
    0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
    0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u
];

immutable ubyte[16] MSG_PERM = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];

enum uint FLAG_CHUNK_START = 1u;
enum uint FLAG_CHUNK_END   = 2u;
enum uint FLAG_PARENT      = 4u;
enum uint FLAG_ROOT        = 8u;

enum int THREADS = 16;
enum size_t CHUNK_BYTES = 4 * 1024 * 1024;
enum int NUM_TASKS = 64;

pragma(inline, true)
uint rotr32(uint x, uint n) @nogc nothrow {
    return (x >> n) | (x << (32u - n));
}

pragma(inline, true)
uint loadU32Le(const(ubyte)* p) @nogc nothrow {
    return cast(uint)p[0] | (cast(uint)p[1] << 8) | (cast(uint)p[2] << 16) | (cast(uint)p[3] << 24);
}

pragma(inline, true)
void gFn(uint* st, int a, int b, int c, int d, uint mx, uint my) @nogc nothrow {
    st[a] = st[a] + st[b] + mx;
    st[d] = rotr32(st[d] ^ st[a], 16);
    st[c] = st[c] + st[d];
    st[b] = rotr32(st[b] ^ st[c], 12);
    st[a] = st[a] + st[b] + my;
    st[d] = rotr32(st[d] ^ st[a], 8);
    st[c] = st[c] + st[d];
    st[b] = rotr32(st[b] ^ st[c], 7);
}

void blake3Compress(
    const(uint)* cv,
    const(uint)* block_words,
    ulong counter,
    uint block_len,
    uint flags,
    uint* out_words
) @nogc nothrow {
    uint[16] st;
    uint[16] m;
    foreach (i; 0 .. 8) st[i] = cv[i];
    st[8] = IV[0]; st[9] = IV[1]; st[10] = IV[2]; st[11] = IV[3];
    st[12] = cast(uint)counter;
    st[13] = cast(uint)(counter >> 32);
    st[14] = block_len;
    st[15] = flags;
    foreach (i; 0 .. 16) m[i] = block_words[i];

    foreach (r; 0 .. 7) {
        gFn(st.ptr, 0, 4, 8,  12, m[0],  m[1]);
        gFn(st.ptr, 1, 5, 9,  13, m[2],  m[3]);
        gFn(st.ptr, 2, 6, 10, 14, m[4],  m[5]);
        gFn(st.ptr, 3, 7, 11, 15, m[6],  m[7]);
        gFn(st.ptr, 0, 5, 10, 15, m[8],  m[9]);
        gFn(st.ptr, 1, 6, 11, 12, m[10], m[11]);
        gFn(st.ptr, 2, 7, 8,  13, m[12], m[13]);
        gFn(st.ptr, 3, 4, 9,  14, m[14], m[15]);
        if (r < 6) {
            uint[16] tmp;
            foreach (i; 0 .. 16) tmp[i] = m[MSG_PERM[i]];
            foreach (i; 0 .. 16) m[i] = tmp[i];
        }
    }

    foreach (i; 0 .. 8) {
        out_words[i] = st[i] ^ st[i + 8];
        out_words[i + 8] = st[i + 8] ^ cv[i];
    }
}

void hashChunk1024(const(ubyte)* chunk, ulong chunk_counter, uint* out_cv) @nogc nothrow {
    uint[8] cv;
    uint[16] words;
    uint[16] out_words;
    foreach (i; 0 .. 8) cv[i] = IV[i];
    foreach (b; 0 .. 16) {
        const(ubyte)* bp = chunk + cast(size_t)b * 64;
        foreach (i; 0 .. 16) words[i] = loadU32Le(bp + cast(size_t)i * 4);
        uint fl = 0;
        if (b == 0) fl |= FLAG_CHUNK_START;
        if (b == 15) fl |= FLAG_CHUNK_END;
        blake3Compress(cv.ptr, words.ptr, chunk_counter, 64u, fl, out_words.ptr);
        foreach (i; 0 .. 8) cv[i] = out_words[i];
    }
    foreach (i; 0 .. 8) out_cv[i] = cv[i];
}

final class Worker : Thread {
    int tid;
    const(ubyte)* buf;
    ubyte* digests;

    this(int tid, const(ubyte)* buf, ubyte* digests) {
        this.tid = tid;
        this.buf = buf;
        this.digests = digests;
        super(&run);
    }

    private void run() {
        for (int task_id = tid; task_id < NUM_TASKS; task_id += THREADS) {
            uint[8][32] cv_stack;
            int stack_len = 0;
            ulong local_chunks = 0;
            ulong base_counter = cast(ulong)task_id * 4096UL;

            for (size_t off = 0; off < CHUNK_BYTES; off += 1024) {
                uint[8] new_cv;
                hashChunk1024(buf + off, base_counter + local_chunks, new_cv.ptr);
                local_chunks++;
                ulong total_chunks = local_chunks;
                while ((total_chunks & 1UL) == 0) {
                    uint[16] words;
                    uint[16] out_words;
                    stack_len--;
                    foreach (i; 0 .. 8) words[i] = cv_stack[stack_len][i];
                    foreach (i; 0 .. 8) words[8 + i] = new_cv[i];
                    uint fl = FLAG_PARENT;
                    if (total_chunks == 4096UL && stack_len == 0) fl |= FLAG_ROOT;
                    blake3Compress(IV.ptr, words.ptr, 0, 64u, fl, out_words.ptr);
                    foreach (i; 0 .. 8) new_cv[i] = out_words[i];
                    total_chunks >>= 1;
                }
                foreach (i; 0 .. 8) cv_stack[stack_len][i] = new_cv[i];
                stack_len++;
            }

            ubyte* dst = digests + cast(size_t)task_id * 32;
            foreach (i; 0 .. 8) {
                uint word = cv_stack[0][i];
                dst[i * 4 + 0] = cast(ubyte)(word & 0xFFu);
                dst[i * 4 + 1] = cast(ubyte)((word >> 8) & 0xFFu);
                dst[i * 4 + 2] = cast(ubyte)((word >> 16) & 0xFFu);
                dst[i * 4 + 3] = cast(ubyte)((word >> 24) & 0xFFu);
            }
        }
    }
}

void main() {
    ubyte* buf = cast(ubyte*)malloc(CHUNK_BYTES);
    if (buf is null) abort();
    scope(exit) free(buf);

    for (size_t i = 0; i < CHUNK_BYTES; i++) {
        buf[i] = cast(ubyte)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
    }

    ubyte[NUM_TASKS * 32] digests;
    Worker[THREADS] workers;
    foreach (t; 0 .. THREADS) {
        workers[t] = new Worker(cast(int)t, buf, digests.ptr);
        workers[t].start();
    }
    foreach (t; 0 .. THREADS) {
        workers[t].join();
    }

    ubyte[32] xor_d = 0;
    ulong fnv = 14695981039346656037UL;
    for (int t = 0; t < NUM_TASKS; t++) {
        for (int k = 0; k < 32; k++) {
            ubyte b = digests[t * 32 + k];
            xor_d[k] ^= b;
            fnv = (fnv ^ cast(ulong)b) * 1099511628211UL;
        }
    }

    printf("RESULT=");
    foreach (k; 0 .. 32) printf("%02x", xor_d[k]);
    printf(":%llu\n", fnv);
}
