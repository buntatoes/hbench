package main

import (
	"fmt"
	"sync"
)

const (
	minDepth   = 4
	maxDepth   = 16
	rounds     = 2
	numThreads = 16
)

type Node struct {
	left  *Node
	right *Node
}

func makeTree(depth int) *Node {
	if depth > 0 {
		return &Node{
			left:  makeTree(depth - 1),
			right: makeTree(depth - 1),
		}
	}
	return &Node{}
}

func checkTree(n *Node) int64 {
	if n.left == nil {
		return 1
	}
	return 1 + checkTree(n.left) + checkTree(n.right)
}

func main() {
	const stretchDepth = maxDepth + 1
	stretch := makeTree(stretchDepth)
	stretchCheck := checkTree(stretch)
	stretch = nil

	longLived := makeTree(maxDepth)

	res := make([]int64, numThreads)
	var wg sync.WaitGroup
	wg.Add(numThreads)

	for t := 0; t < numThreads; t++ {
		go func(tid int) {
			defer wg.Done()
			var sum int64
			for r := 0; r < rounds; r++ {
				for depth := minDepth; depth <= maxDepth; depth += 2 {
					iters := (1 << uint(maxDepth-depth+minDepth)) / numThreads
					for i := 0; i < iters; i++ {
						tr := makeTree(depth)
						sum += checkTree(tr)
					}
				}
			}
			res[tid] = sum
		}(t)
	}
	wg.Wait()

	var totalCheck int64
	for _, v := range res {
		totalCheck += v
	}

	longCheck := checkTree(longLived)
	fmt.Printf("RESULT=%d:%d:%d\n", stretchCheck, totalCheck, longCheck)
}
