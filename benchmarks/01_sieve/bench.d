import core.stdc.stdio : printf;
import core.stdc.stdlib : calloc, free, abort;

void runSieve(size_t limit, out ulong outCount, out ulong outXor) @nogc nothrow {
    size_t maxK = (limit - 1) >> 1;
    size_t nbytes = (maxK >> 3) + 1;
    ubyte* bits = cast(ubyte*)calloc(nbytes, 1);
    if (bits is null) abort();

    for (size_t k = 1; ; k++) {
        size_t p = (k << 1) + 1;
        if (p * p > limit) break;
        if (((bits[k >> 3] >> (k & 7)) & 1u) == 0u) {
            size_t j = (p * p - 1) >> 1;
            while (j <= maxK) {
                bits[j >> 3] |= cast(ubyte)(1u << (j & 7));
                j += p;
            }
        }
    }

    ulong count = 1;
    ulong xsum = 2;
    for (size_t k = 1; k <= maxK; k++) {
        if (((bits[k >> 3] >> (k & 7)) & 1u) == 0u) {
            count++;
            xsum ^= cast(ulong)((k << 1) + 1);
        }
    }

    free(bits);
    outCount = count;
    outXor = xsum;
}

int main() {
    ulong count = 0;
    ulong xsum = 0;
    runSieve(100_000_000, count, xsum);
    printf("RESULT=%llu:%llu\n", count, xsum);
    return 0;
}
