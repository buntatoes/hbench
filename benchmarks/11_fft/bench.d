import core.stdc.math : cos, sin;
import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;

enum size_t FFT_N = 262_144;
enum size_t FFT_PASSES = 12;
enum double PI = 3.14159265358979323846;

void fftInplace(double* re, double* im, size_t n) @nogc nothrow {
    size_t j = 0;
    for (size_t i = 1; i < n; i++) {
        size_t bit = n >> 1;
        while ((j & bit) != 0) {
            j ^= bit;
            bit >>= 1;
        }
        j ^= bit;
        if (i < j) {
            double tr = re[i]; re[i] = re[j]; re[j] = tr;
            double ti = im[i]; im[i] = im[j]; im[j] = ti;
        }
    }

    for (size_t len = 2; len <= n; len <<= 1) {
        size_t half = len >> 1;
        double ang = -2.0 * PI / cast(double)len;
        double wlen_r = cos(ang);
        double wlen_i = sin(ang);
        for (size_t i = 0; i < n; i += len) {
            double wr = 1.0;
            double wi = 0.0;
            for (size_t k = 0; k < half; k++) {
                size_t u = i + k;
                size_t v = u + half;
                double vr = re[v] * wr - im[v] * wi;
                double vi = re[v] * wi + im[v] * wr;
                double ur = re[u];
                double ui = im[u];
                re[u] = ur + vr;
                im[u] = ui + vi;
                re[v] = ur - vr;
                im[v] = ui - vi;
                double nwr = wr * wlen_r - wi * wlen_i;
                double nwi = wr * wlen_i + wi * wlen_r;
                wr = nwr;
                wi = nwi;
            }
        }
    }
}

void main() {
    auto re = cast(double*)malloc(FFT_N * double.sizeof);
    auto im = cast(double*)malloc(FFT_N * double.sizeof);
    if (re is null || im is null) abort();

    double sum_r = 0.0;
    double sum_i = 0.0;
    for (size_t p = 0; p < FFT_PASSES; p++) {
        for (size_t i = 0; i < FFT_N; i++) {
            size_t v1 = (i * 73 + p * 31 + 19) & 1023;
            size_t v2 = (i * 19 + p * 97 + 7) & 1023;
            re[i] = (cast(double)v1 - 512.0) / 512.0;
            im[i] = (cast(double)v2 - 512.0) / 1024.0;
        }
        fftInplace(re, im, FFT_N);
        for (size_t i = 0; i < FFT_N; i += 17) {
            sum_r += re[i];
            sum_i += im[i];
        }
    }

    long qr = cast(long)(sum_r * 100.0 + (sum_r < 0.0 ? -0.5 : 0.5));
    long qi = cast(long)(sum_i * 100.0 + (sum_i < 0.0 ? -0.5 : 0.5));
    printf("RESULT=%lld:%lld\n", qr, qi);
    free(re);
    free(im);
}
