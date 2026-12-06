import core.stdc.stdio : printf;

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

int main() {
    enum int minDepth = 4;
    enum int maxDepth = 16;
    enum int stretchDepth = maxDepth + 1;

    Node stretch = makeTree(stretchDepth);
    long stretchCheck = checkTree(stretch);
    stretch = null;

    Node longLived = makeTree(maxDepth);

    long totalCheck = 0;
    for (int depth = minDepth; depth <= maxDepth; depth += 2) {
        int iterations = 1 << (maxDepth - depth + minDepth);
        long check = 0;
        for (int i = 0; i < iterations; i++) {
            Node t = makeTree(depth);
            check += checkTree(t);
        }
        totalCheck += check;
    }

    long longCheck = checkTree(longLived);
    printf("RESULT=%lld:%lld:%lld\n", stretchCheck, totalCheck, longCheck);
    return 0;
}
