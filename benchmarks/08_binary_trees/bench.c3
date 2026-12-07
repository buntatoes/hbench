module bench;

import std::io;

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

fn int main()
{
	const int MIN_DEPTH = 4;
	const int MAX_DEPTH = 16;
	const int STRETCH_DEPTH = MAX_DEPTH + 1;

	Node* stretch = make_tree(STRETCH_DEPTH);
	long stretch_check = check_tree(stretch);
	free_tree(stretch);

	Node* long_lived = make_tree(MAX_DEPTH);

	long total_check = 0;
	for (int depth = MIN_DEPTH; depth <= MAX_DEPTH; depth += 2)
	{
		int iterations = 1 << (MAX_DEPTH - depth + MIN_DEPTH);
		long check = 0;
		for (int i = 0; i < iterations; i++)
		{
			Node* t = make_tree(depth);
			check += check_tree(t);
			free_tree(t);
		}
		total_check += check;
	}

	long long_check = check_tree(long_lived);
	free_tree(long_lived);

	io::printfn("RESULT=%d:%d:%d", stretch_check, total_check, long_check);
	return 0;
}
