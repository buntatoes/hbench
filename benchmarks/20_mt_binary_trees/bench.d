import core.stdc.stdio : printf;
import core.thread : Thread;

enum int MIN_DEPTH = 4;
enum int MAX_DEPTH = 16;
enum int ROUNDS    = 2;
enum int THREADS   = 16;

final class Node {
    Node left;
    Node right;

    this(Node l, Node r) nothrow {
        left = l;
        right = r;
    }
}

Node makeTree(int depth) nothrow {
    if (depth > 0) {
        return new Node(makeTree(depth - 1), makeTree(depth - 1));
    }
    return new Node(null, null);
}

long checkTree(const Node n) nothrow {
    if (n.left is null) return 1;
    return 1 + checkTree(n.left) + checkTree(n.right);
}

final class Worker : Thread {
    long sum;

    this() {
        super(&run);
    }

    private void run() {
        long s = 0;
        for (int r = 0; r < ROUNDS; r++) {
            for (int depth = MIN_DEPTH; depth <= MAX_DEPTH; depth += 2) {
                int iters = (1 << (MAX_DEPTH - depth + MIN_DEPTH)) / THREADS;
                for (int i = 0; i < iters; i++) {
                    Node t = makeTree(depth);
                    s += checkTree(t);
                }
            }
        }
        sum = s;
    }
}

int main() {
    enum int stretchDepth = MAX_DEPTH + 1;
    Node stretch = makeTree(stretchDepth);
    long stretchCheck = checkTree(stretch);
    stretch = null;

    Node longLived = makeTree(MAX_DEPTH);

    Worker[THREADS] workers;
    foreach (t; 0 .. THREADS) {
        workers[t] = new Worker();
        workers[t].start();
    }

    long totalCheck = 0;
    foreach (t; 0 .. THREADS) {
        workers[t].join();
        totalCheck += workers[t].sum;
    }

    long longCheck = checkTree(longLived);
    printf("RESULT=%lld:%lld:%lld\n", stretchCheck, totalCheck, longCheck);
    return 0;
}
