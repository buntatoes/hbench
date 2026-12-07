import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;
import core.stdc.string : memcpy, memcmp;

enum size_t CORPUS_LEN = 16 * 1024 * 1024;
enum size_t HASH_SIZE = 65_536;
enum size_t MAX_DIST = 32_767;
enum size_t MAX_MATCH = 131;

uint loadU32Le(const(ubyte)* p) @nogc nothrow {
    return cast(uint)p[0] | (cast(uint)p[1] << 8) | (cast(uint)p[2] << 16) | (cast(uint)p[3] << 24);
}

uint hash4(uint v) @nogc nothrow {
    return (v * 2_654_435_761u) >> 16;
}

size_t lz77Compress(const(ubyte)* src, size_t n, ubyte* dst) @nogc nothrow {
    auto ht = cast(uint*)malloc(HASH_SIZE * uint.sizeof);
    if (ht is null) abort();
    for (size_t i = 0; i < HASH_SIZE; i++) ht[i] = 0xFFFF_FFFFu;

    size_t ip = 0;
    size_t op = 0;
    size_t lit_start = 0;

    while (ip + 4 <= n) {
        uint h = hash4(loadU32Le(src + ip));
        uint cand = ht[h];
        ht[h] = cast(uint)ip;

        size_t best_len = 0;
        size_t best_dist = 0;
        if (cand != 0xFFFF_FFFFu && ip > cast(size_t)cand && (ip - cast(size_t)cand) <= MAX_DIST) {
            size_t dist = ip - cast(size_t)cand;
            size_t max_l = n - ip;
            if (max_l > MAX_MATCH) max_l = MAX_MATCH;
            size_t mlen = 0;
            while (mlen < max_l && src[cand + mlen] == src[ip + mlen]) {
                mlen++;
            }
            if (mlen >= 4) {
                best_len = mlen;
                best_dist = dist;
            }
        }

        if (best_len >= 4) {
            while (lit_start < ip) {
                size_t chunk = ip - lit_start;
                if (chunk > 128) chunk = 128;
                dst[op++] = cast(ubyte)(chunk - 1);
                memcpy(dst + op, src + lit_start, chunk);
                op += chunk;
                lit_start += chunk;
            }
            dst[op++] = cast(ubyte)(128 + (best_len - 4));
            dst[op++] = cast(ubyte)(best_dist & 0xFF);
            dst[op++] = cast(ubyte)((best_dist >> 8) & 0xFF);

            size_t next_ip = ip + best_len;
            size_t cur = ip + 1;
            while (cur < next_ip && cur + 4 <= n) {
                ht[hash4(loadU32Le(src + cur))] = cast(uint)cur;
                cur++;
            }
            ip = next_ip;
            lit_start = ip;
        } else {
            ip++;
        }
    }

    while (lit_start < n) {
        size_t chunk = n - lit_start;
        if (chunk > 128) chunk = 128;
        dst[op++] = cast(ubyte)(chunk - 1);
        memcpy(dst + op, src + lit_start, chunk);
        op += chunk;
        lit_start += chunk;
    }

    free(ht);
    return op;
}

size_t lz77Decompress(const(ubyte)* src, size_t comp_len, ubyte* dst) @nogc nothrow {
    size_t ip = 0;
    size_t op = 0;
    while (ip < comp_len) {
        ubyte tag = src[ip++];
        if (tag < 128) {
            size_t len = cast(size_t)tag + 1;
            memcpy(dst + op, src + ip, len);
            ip += len;
            op += len;
        } else {
            size_t len = cast(size_t)(tag - 128) + 4;
            size_t dist = cast(size_t)src[ip] | (cast(size_t)src[ip + 1] << 8);
            ip += 2;
            size_t match_pos = op - dist;
            for (size_t k = 0; k < len; k++) {
                dst[op + k] = dst[match_pos + k];
            }
            op += len;
        }
    }
    return op;
}

void main() {
    auto src = cast(ubyte*)malloc(CORPUS_LEN);
    auto comp = cast(ubyte*)malloc(CORPUS_LEN + CORPUS_LEN / 32 + 64);
    auto dec = cast(ubyte*)malloc(CORPUS_LEN);
    if (src is null || comp is null || dec is null) abort();

    immutable string phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n";
    enum size_t plen = phrase.length;
    ulong rng = 0x123456789ABCDEF0UL;
    size_t pos = 0;
    while (pos < CORPUS_LEN) {
        rng += 0x9E3779B97F4A7C15UL;
        ulong z = rng;
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
        z = z ^ (z >> 31);
        if ((z & 3) != 0) {
            size_t take = CORPUS_LEN - pos;
            if (take > plen) take = plen;
            memcpy(src + pos, phrase.ptr, take);
            if (take > 12) src[pos + 11] = cast(ubyte)('0' + ((z >> 4) & 7));
            pos += take;
        } else {
            size_t run = 8 + cast(size_t)((z >> 8) & 15);
            if (run > CORPUS_LEN - pos) run = CORPUS_LEN - pos;
            for (size_t k = 0; k < run; k++) {
                src[pos + k] = cast(ubyte)(((z >> ((k & 7) * 8)) ^ (pos + k)) & 0xFF);
            }
            pos += run;
        }
    }

    size_t comp_len = lz77Compress(src, CORPUS_LEN, comp);
    size_t dec_len = lz77Decompress(comp, comp_len, dec);
    if (dec_len != CORPUS_LEN || memcmp(src, dec, CORPUS_LEN) != 0) abort();

    ulong h = 14695981039346656037UL;
    for (size_t i = 0; i < CORPUS_LEN; i++) {
        h = (h ^ cast(ulong)dec[i]) * 1099511628211UL;
    }

    printf("RESULT=%zu:%llu\n", comp_len, h);
    free(src);
    free(comp);
    free(dec);
}
