import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;

void insertionSort(ulong* a, size_t lo, size_t hi) @nogc nothrow {
    for (size_t i = lo + 1; i <= hi; i++) {
        ulong key = a[i];
        size_t j = i;
        while (j > lo && a[j - 1] > key) {
            a[j] = a[j - 1];
            j--;
        }
        a[j] = key;
    }
}

void quicksort(ulong* a, size_t n) @nogc nothrow {
    if (n <= 1) return;
    size_t[128] stackLo;
    size_t[128] stackHi;
    size_t sp = 0;
    stackLo[sp] = 0;
    stackHi[sp] = n - 1;
    sp++;

    while (sp > 0) {
        sp--;
        size_t lo = stackLo[sp];
        size_t hi = stackHi[sp];

        while (hi > lo) {
            if (hi - lo <= 16) {
                insertionSort(a, lo, hi);
                break;
            }
            size_t mid = lo + ((hi - lo) >> 1);
            if (a[mid] < a[lo]) { ulong t = a[lo]; a[lo] = a[mid]; a[mid] = t; }
            if (a[hi] < a[lo])  { ulong t = a[lo]; a[lo] = a[hi];  a[hi] = t;  }
            if (a[hi] < a[mid]) { ulong t = a[mid]; a[mid] = a[hi]; a[hi] = t; }
            ulong pivot = a[mid];

            size_t i = lo;
            size_t j = hi;
            for (;;) {
                while (a[i] < pivot) i++;
                while (a[j] > pivot) j--;
                if (i >= j) break;
                ulong t = a[i];
                a[i] = a[j];
                a[j] = t;
                i++;
                j--;
            }

            if (j - lo < hi - (j + 1)) {
                if (j + 1 < hi) {
                    stackLo[sp] = j + 1;
                    stackHi[sp] = hi;
                    sp++;
                }
                hi = j;
            } else {
                if (lo < j) {
                    stackLo[sp] = lo;
                    stackHi[sp] = j;
                    sp++;
                }
                lo = j + 1;
            }
        }
    }
}

int main() {
    enum size_t n = 2_000_000;
    ulong* a = cast(ulong*)malloc(n * ulong.sizeof);
    if (a is null) abort();

    ulong s = 0x123456789ABCDEF0UL;
    for (size_t i = 0; i < n; i++) {
        s += 0x9E3779B97F4A7C15UL;
        ulong z = s;
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
        a[i] = z ^ (z >> 31);
    }

    quicksort(a, n);

    int ok = 1;
    for (size_t i = 1; i < n; i++) {
        if (a[i - 1] > a[i]) {
            ok = 0;
            break;
        }
    }

    printf("RESULT=%d:%llu:%llu:%llu\n", ok, a[0], a[n >> 1], a[n - 1]);
    free(a);
    return 0;
}
