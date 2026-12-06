import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, calloc, free, abort;

void runMatmul(size_t n, out long outTrace, out long outSample) @nogc nothrow {
    size_t nn = n * n;
    double* a = cast(double*)malloc(nn * double.sizeof);
    double* b = cast(double*)malloc(nn * double.sizeof);
    double* c = cast(double*)calloc(nn, double.sizeof);
    if (a is null || b is null || c is null) abort();

    for (size_t i = 0; i < n; i++) {
        for (size_t j = 0; j < n; j++) {
            a[i * n + j] = (cast(double)((i * 131 + j * 17) % 1024) - 512.0) / 512.0;
            b[i * n + j] = (cast(double)((i * 37 + j * 97) % 1024) - 512.0) / 512.0;
        }
    }

    for (size_t i = 0; i < n; i++) {
        double* ci = c + i * n;
        for (size_t k = 0; k < n; k++) {
            double aik = a[i * n + k];
            const(double)* bk = b + k * n;
            for (size_t j = 0; j < n; j++) {
                ci[j] += aik * bk[j];
            }
        }
    }

    double trace = 0.0;
    for (size_t i = 0; i < n; i++) {
        trace += c[i * n + i];
    }
    double sample = 0.0;
    for (size_t idx = 0; idx < nn; idx += 7) {
        sample += c[idx];
    }

    free(a);
    free(b);
    free(c);

    outTrace = cast(long)(trace * 1_000_000.0 + (trace < 0.0 ? -0.5 : 0.5));
    outSample = cast(long)(sample * 1_000_000.0 + (sample < 0.0 ? -0.5 : 0.5));
}

int main() {
    long tr = 0, sp = 0;
    runMatmul(512, tr, sp);
    printf("RESULT=%lld:%lld\n", tr, sp);
    return 0;
}
