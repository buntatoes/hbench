import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;
import core.thread : Thread;

enum size_t WIDTH = 4096;
enum size_t HEIGHT = 4096;
enum int MAX_ITER = 256;
enum size_t THREADS = 16;

final class Worker : Thread {
    int tid;
    ubyte* img;
    ulong inside;
    ulong iters;
    ulong hash;

    this(int tid, ubyte* img) {
        this.tid = tid;
        this.img = img;
        super(&run);
    }

    private void run() {
        immutable size_t row_bytes = WIDTH >> 3;
        immutable double inv_w = 2.0 / cast(double)WIDTH;
        immutable double inv_h = 2.0 / cast(double)HEIGHT;
        ulong local_inside = 0;
        ulong total_iters = 0;
        ulong xor_hash = 0;

        for (size_t y = cast(size_t)tid; y < HEIGHT; y += THREADS) {
            double ci = cast(double)y * inv_h - 1.0;
            ubyte* row = img + y * row_bytes;
            ubyte byte_acc = 0;
            ulong rh = 14695981039346656037UL ^ (cast(ulong)(y + 1) * 0x9E3779B97F4A7C15UL);
            for (size_t x = 0; x < WIDTH; x++) {
                double cr = cast(double)x * inv_w - 1.5;
                double zr = 0.0;
                double zi = 0.0;
                int iter = 0;
                while (iter < MAX_ITER) {
                    double zr2 = zr * zr;
                    double zi2 = zi * zi;
                    if (zr2 + zi2 > 4.0) break;
                    zi = 2.0 * zr * zi + ci;
                    zr = zr2 - zi2 + cr;
                    iter++;
                }
                total_iters += cast(ulong)iter;
                byte_acc <<= 1;
                if (iter == MAX_ITER) {
                    byte_acc |= 1;
                    local_inside++;
                }
                if ((x & 7) == 7) {
                    row[x >> 3] = byte_acc;
                    rh = (rh ^ cast(ulong)byte_acc) * 1099511628211UL;
                    byte_acc = 0;
                }
            }
            xor_hash ^= rh;
        }

        inside = local_inside;
        iters = total_iters;
        hash = xor_hash;
    }
}

void main() {
    size_t total = (WIDTH >> 3) * HEIGHT;
    ubyte* img = cast(ubyte*)malloc(total);
    if (img is null) abort();
    scope(exit) free(img);

    Worker[THREADS] workers;
    foreach (i; 0 .. THREADS) {
        workers[i] = new Worker(cast(int)i, img);
        workers[i].start();
    }

    ulong inside = 0;
    ulong iters = 0;
    ulong hash = 0;
    foreach (i; 0 .. THREADS) {
        workers[i].join();
        inside += workers[i].inside;
        iters += workers[i].iters;
        hash ^= workers[i].hash;
    }

    printf("RESULT=%llu:%llu:%llu\n", inside, iters, hash);
}
