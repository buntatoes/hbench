module bench;

import std::io;
import std::thread;

const int MIN_DEPTH = 4;
const int MAX_DEPTH = 16;
const int ROUNDS    = 2;
const int THREADS   = 16;

struct Node
{
	Node* left;
	Node* right;
}

fn Node* make_tree(int depth)
{
	Node* n = mem::alloc(Node);
	if (depth > 0)
	{
		n.left = make_tree(depth - 1);
		n.right = make_tree(depth - 1);
	}
	else
	{
		n.left = null;
		n.right = null;
	}
	return n;
}

fn long check_tree(Node* n)
{
	if (!n.left) return 1;
	return 1 + check_tree(n.left) + check_tree(n.right);
}

fn void free_tree(Node* n)
{
	if (!n) return;
	if (n.left)
	{
		free_tree(n.left);
		free_tree(n.right);
	}
	free(n);
}

struct WorkerArgs
{
	long sum;
}

fn int worker(void* arg)
{
	WorkerArgs* w = (WorkerArgs*)arg;
	long sum = 0;
	for (int r = 0; r < ROUNDS; r++)
	{
		for (int depth = MIN_DEPTH; depth <= MAX_DEPTH; depth += 2)
		{
			int iters = (1 << (MAX_DEPTH - depth + MIN_DEPTH)) / THREADS;
			for (int i = 0; i < iters; i++)
			{
				Node* t = make_tree(depth);
				sum += check_tree(t);
				free_tree(t);
			}
		}
	}
	w.sum = sum;
	return 0;
}

fn int main()
{
	const int STRETCH_DEPTH = MAX_DEPTH + 1;
	Node* stretch = make_tree(STRETCH_DEPTH);
	long stretch_check = check_tree(stretch);
	free_tree(stretch);

	Node* long_lived = make_tree(MAX_DEPTH);

	Thread[THREADS] th;
	WorkerArgs[THREADS] args;
	for (int t = 0; t < THREADS; t++)
	{
		args[t].sum = 0;
		th[t].create(&worker, &args[t])!!;
	}

	long total_check = 0;
	for (int t = 0; t < THREADS; t++)
	{
		th[t].join()!!;
		total_check += args[t].sum;
	}

	long long_check = check_tree(long_lived);
	free_tree(long_lived);

	io::printfn("RESULT=%d:%d:%d", stretch_check, total_check, long_check);
	return 0;
}
