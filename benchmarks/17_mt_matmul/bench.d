import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;
import core.thread : Thread;

enum size_t MAT_N = 1024;
enum size_t THREADS = 16;

final class Worker : Thread {
    size_t r0, r1;
    const(double)* a;
    const(double)* b;
    double* c;

    this(size_t r0, size_t r1, const(double)* a, const(double)* b, double* c) {
        this.r0 = r0;
        this.r1 = r1;
        this.a = a;
        this.b = b;
        this.c = c;
        super(&run);
    }

    private void run() {
        immutable size_t n = MAT_N;
        for (size_t i = r0; i < r1; i++) {
            double* ci = c + i * n;
            for (size_t j = 0; j < n; j++) {
                ci[j] = 0.0;
            }
            const(double)* ai = a + i * n;
            for (size_t k = 0; k < n; k++) {
                double aik = ai[k];
                const(double)* bk = b + k * n;
                for (size_t j = 0; j < n; j++) {
                    ci[j] += aik * bk[j];
                }
            }
        }
    }
}

void main() {
    size_t n = MAT_N;
    size_t nn = n * n;
    double* a = cast(double*)malloc(nn * double.sizeof);
    double* b = cast(double*)malloc(nn * double.sizeof);
    double* c = cast(double*)malloc(nn * double.sizeof);
    if (a is null || b is null || c is null) abort();
    scope(exit) {
        free(a);
        free(b);
        free(c);
    }

    for (size_t i = 0; i < n; i++) {
        for (size_t j = 0; j < n; j++) {
            a[i * n + j] = (cast(double)((i * 131 + j * 17) % 1024) - 512.0) / 512.0;
            b[i * n + j] = (cast(double)((i * 37 + j * 97) % 1024) - 512.0) / 512.0;
        }
    }

    Worker[THREADS] workers;
    size_t rows_per = n / THREADS;
    foreach (t; 0 .. THREADS) {
        size_t r0 = t * rows_per;
        workers[t] = new Worker(r0, r0 + rows_per, a, b, c);
        workers[t].start();
    }
    foreach (t; 0 .. THREADS) {
        workers[t].join();
    }

    double trace = 0.0;
    for (size_t i = 0; i < n; i++) {
        trace += c[i * n + i];
    }
    double sample = 0.0;
    for (size_t idx = 0; idx < nn; idx += 7) {
        sample += c[idx];
    }

    long tr = cast(long)(trace * 1_000_000.0 + (trace < 0.0 ? -0.5 : 0.5));
    long sp = cast(long)(sample * 1_000_000.0 + (sample < 0.0 ? -0.5 : 0.5));
    printf("RESULT=%lld:%lld\n", tr, sp);
}
