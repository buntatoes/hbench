using System;
using System.Globalization;

class Program
{
    sealed class Node
    {
        public Node Left;
        public Node Right;
    }

    static Node MakeTree(int depth)
    {
        var n = new Node();
        if (depth > 0)
        {
            n.Left = MakeTree(depth - 1);
            n.Right = MakeTree(depth - 1);
        }
        return n;
    }

    static long CheckTree(Node n)
    {
        if (n.Left == null) return 1;
        return 1 + CheckTree(n.Left) + CheckTree(n.Right);
    }

    static void Main()
    {
        const int minDepth = 4;
        const int maxDepth = 16;
        const int stretchDepth = maxDepth + 1;

        Node stretch = MakeTree(stretchDepth);
        long stretchCheck = CheckTree(stretch);
        stretch = null;

        Node longLived = MakeTree(maxDepth);

        long totalCheck = 0;
        for (int depth = minDepth; depth <= maxDepth; depth += 2)
        {
            int iterations = 1 << (maxDepth - depth + minDepth);
            long check = 0;
            for (int i = 0; i < iterations; i++)
            {
                Node t = MakeTree(depth);
                check += CheckTree(t);
            }
            totalCheck += check;
        }

        long longCheck = CheckTree(longLived);
        GC.KeepAlive(longLived);

        Console.WriteLine(string.Create(
            CultureInfo.InvariantCulture,
            $"RESULT={stretchCheck}:{totalCheck}:{longCheck}"));
    }
}
