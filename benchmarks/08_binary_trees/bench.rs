struct Node {
    left: Option<Box<Node>>,
    right: Option<Box<Node>>,
}

fn make_tree(depth: i32) -> Box<Node> {
    if depth > 0 {
        Box::new(Node {
            left: Some(make_tree(depth - 1)),
            right: Some(make_tree(depth - 1)),
        })
    } else {
        Box::new(Node {
            left: None,
            right: None,
        })
    }
}

fn check_tree(n: &Node) -> i64 {
    match (&n.left, &n.right) {
        (Some(l), Some(r)) => 1 + check_tree(l) + check_tree(r),
        _ => 1,
    }
}

fn main() {
    let min_depth = 4;
    let max_depth = 16;
    let stretch_depth = max_depth + 1;

    let stretch = make_tree(stretch_depth);
    let stretch_check = check_tree(&stretch);
    drop(stretch);

    let long_lived = make_tree(max_depth);

    let mut total_check: i64 = 0;
    let mut depth = min_depth;
    while depth <= max_depth {
        let iterations = 1 << (max_depth - depth + min_depth);
        let mut check: i64 = 0;
        for _ in 0..iterations {
            let t = make_tree(depth);
            check += check_tree(&t);
        }
        total_check += check;
        depth += 2;
    }

    let long_check = check_tree(&long_lived);
    drop(long_lived);

    println!("RESULT={}:{}:{}", stretch_check, total_check, long_check);
}
