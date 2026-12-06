import core.stdc.stdio : printf;
import core.stdc.stdlib : calloc, free, abort;

void runMandelbrot(size_t w, size_t h, int maxIter, out ulong outInside, out ulong outHash) @nogc nothrow {
    size_t rowBytes = w >> 3;
    ubyte* img = cast(ubyte*)calloc(rowBytes * h, 1);
    if (img is null) abort();

    ulong inside = 0;
    double invW = 2.0 / cast(double)w;
    double invH = 2.0 / cast(double)h;

    for (size_t y = 0; y < h; y++) {
        double ci = cast(double)y * invH - 1.0;
        ubyte* row = img + y * rowBytes;
        ubyte byteAcc = 0;
        for (size_t x = 0; x < w; x++) {
            double cr = cast(double)x * invW - 1.5;
            double zr = 0.0, zi = 0.0;
            int iter = 0;
            while (iter < maxIter) {
                double zr2 = zr * zr;
                double zi2 = zi * zi;
                if (zr2 + zi2 > 4.0) break;
                zi = 2.0 * zr * zi + ci;
                zr = zr2 - zi2 + cr;
                iter++;
            }
            byteAcc <<= 1;
            if (iter == maxIter) {
                byteAcc |= 1u;
                inside++;
            }
            if ((x & 7u) == 7u) {
                row[x >> 3] = byteAcc;
                byteAcc = 0;
            }
        }
    }

    ulong hash = 14695981039346656037UL;
    size_t total = rowBytes * h;
    for (size_t i = 0; i < total; i++) {
        hash = (hash ^ cast(ulong)img[i]) * 1099511628211UL;
    }

    free(img);
    outInside = inside;
    outHash = hash;
}

int main() {
    ulong inside = 0, hash = 0;
    runMandelbrot(2048, 2048, 256, inside, hash);
    printf("RESULT=%llu:%llu\n", inside, hash);
    return 0;
}
