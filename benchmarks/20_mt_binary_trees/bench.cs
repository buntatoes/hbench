using System;
using System.Globalization;
using System.Threading;

class Program
{
    const int MinDepth = 4;
    const int MaxDepth = 16;
    const int Rounds = 2;
    const int NumThreads = 16;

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

    static void RunWorker(int tid, long[] res)
    {
        long sum = 0;
        for (int r = 0; r < Rounds; r++)
        {
            for (int depth = MinDepth; depth <= MaxDepth; depth += 2)
            {
                int iters = (1 << (MaxDepth - depth + MinDepth)) / NumThreads;
                for (int i = 0; i < iters; i++)
                {
                    Node t = MakeTree(depth);
                    sum += CheckTree(t);
                }
            }
        }
        res[tid] = sum;
    }

    static void Main()
    {
        const int stretchDepth = MaxDepth + 1;
        Node stretch = MakeTree(stretchDepth);
        long stretchCheck = CheckTree(stretch);
        stretch = null;

        Node longLived = MakeTree(MaxDepth);

        long[] res = new long[NumThreads];
        Thread[] threads = new Thread[NumThreads];
        for (int t = 0; t < NumThreads; t++)
        {
            int tid = t;
            threads[t] = new Thread(() => RunWorker(tid, res));
            threads[t].Start();
        }
        for (int t = 0; t < NumThreads; t++)
        {
            threads[t].Join();
        }

        long totalCheck = 0;
        for (int t = 0; t < NumThreads; t++)
        {
            totalCheck += res[t];
        }

        long longCheck = CheckTree(longLived);
        GC.KeepAlive(longLived);

        Console.WriteLine(string.Create(
            CultureInfo.InvariantCulture,
            $"RESULT={stretchCheck}:{totalCheck}:{longCheck}"));
    }
}
