package main

// Comparable is a key of a RedBlackTree.
type Comparable[K any] interface {
	comparable
	compareTo(other K) int
}

type Color uint8

const (
	red Color = iota
	black
)

type TreeEntry[K, V any] struct {
	key   K
	value V
}

// InsertResult is what treeInsert returns. oldValue is the zero value of V
// where upstream has null.
type InsertResult[K Comparable[K], V any] struct {
	isNewEntry bool
	newNode    *Node[K, V]
	oldValue   V
}

type Node[K Comparable[K], V any] struct {
	key    K
	value  V
	left   *Node[K, V]
	right  *Node[K, V]
	parent *Node[K, V]
	color  Color
}

func treeMinimum[K Comparable[K], V any](x *Node[K, V]) *Node[K, V] {
	current := x
	for current.left != nil {
		current = current.left
	}
	return current
}

func (n *Node[K, V]) successor() *Node[K, V] {
	x := n
	if x.right != nil {
		return treeMinimum(x.right)
	}

	y := x.parent
	for y != nil && x == y.right {
		x = y
		y = y.parent
	}
	return y
}

type RedBlackTree[K Comparable[K], V any] struct {
	root *Node[K, V]
}

func newRedBlackTree[K Comparable[K], V any]() *RedBlackTree[K, V] {
	return &RedBlackTree[K, V]{}
}

// put returns the previous value of key, or the zero value if there was none.
func (t *RedBlackTree[K, V]) put(key K, value V) V {
	insertionResult := t.treeInsert(key, value)
	if !insertionResult.isNewEntry {
		return insertionResult.oldValue
	}

	x := insertionResult.newNode

	for x != t.root && x.parent.color == red {
		if x.parent == x.parent.parent.left {
			y := x.parent.parent.right
			if y != nil && y.color == red {
				// Case 1
				x.parent.color = black
				y.color = black
				x.parent.parent.color = red
				x = x.parent.parent
			} else {
				if x == x.parent.right {
					// Case 2
					x = x.parent
					t.leftRotate(x)
				}
				// Case 3
				x.parent.color = black
				x.parent.parent.color = red
				t.rightRotate(x.parent.parent)
			}
		} else {
			// Same as "then" clause with "right" and "left" exchanged.
			y := x.parent.parent.left
			if y != nil && y.color == red {
				// Case 1
				x.parent.color = black
				y.color = black
				x.parent.parent.color = red
				x = x.parent.parent
			} else {
				if x == x.parent.left {
					// Case 2
					x = x.parent
					t.rightRotate(x)
				}
				// Case 3
				x.parent.color = black
				x.parent.parent.color = red
				t.leftRotate(x.parent.parent)
			}
		}
	}

	t.root.color = black
	var null V
	return null
}

func (t *RedBlackTree[K, V]) remove(key K) V {
	z := t.findNode(key)
	if z == nil {
		var null V
		return null
	}

	// Y is the node to be unlinked from the tree.
	var y *Node[K, V]
	if z.left == nil || z.right == nil {
		y = z
	} else {
		y = z.successor()
	}

	// Y is guaranteed to be non-null at this point.
	var x *Node[K, V]
	if y.left != nil {
		x = y.left
	} else {
		x = y.right
	}

	// X is the child of y which might potentially replace y in the tree. X might be null at
	// this point.
	var xParent *Node[K, V]
	if x != nil {
		x.parent = y.parent
		xParent = x.parent
	} else {
		xParent = y.parent
	}
	if y.parent == nil {
		t.root = x
	} else if y == y.parent.left {
		y.parent.left = x
	} else {
		y.parent.right = x
	}

	if y != z {
		if y.color == black {
			t.removeFixup(x, xParent)
		}

		y.parent = z.parent
		y.color = z.color
		y.left = z.left
		y.right = z.right

		if z.left != nil {
			z.left.parent = y
		}
		if z.right != nil {
			z.right.parent = y
		}
		if z.parent != nil {
			if z.parent.left == z {
				z.parent.left = y
			} else {
				z.parent.right = y
			}
		} else {
			t.root = y
		}
	} else if y.color == black {
		t.removeFixup(x, xParent)
	}

	return z.value
}

func (t *RedBlackTree[K, V]) get(key K) V {
	node := t.findNode(key)
	if node == nil {
		var null V
		return null
	}
	return node.value
}

func (t *RedBlackTree[K, V]) forEach(fn func(*TreeEntry[K, V])) {
	if t.root == nil {
		return
	}
	current := treeMinimum(t.root)
	for current != nil {
		fn(&TreeEntry[K, V]{current.key, current.value})
		current = current.successor()
	}
}

func (t *RedBlackTree[K, V]) findNode(key K) *Node[K, V] {
	current := t.root
	for current != nil {
		comparisonResult := key.compareTo(current.key)
		if comparisonResult == 0 {
			return current
		}
		if comparisonResult < 0 {
			current = current.left
		} else {
			current = current.right
		}
	}
	return nil
}

func (t *RedBlackTree[K, V]) treeInsert(key K, value V) *InsertResult[K, V] {
	var y *Node[K, V]
	x := t.root
	for x != nil {
		y = x
		comparisonResult := key.compareTo(x.key)
		if comparisonResult < 0 {
			x = x.left
		} else if comparisonResult > 0 {
			x = x.right
		} else {
			oldValue := x.value
			x.value = value
			return &InsertResult[K, V]{isNewEntry: false, oldValue: oldValue}
		}
	}

	z := &Node[K, V]{key: key, value: value}
	z.parent = y
	if y == nil {
		t.root = z
	} else if key.compareTo(y.key) < 0 {
		y.left = z
	} else {
		y.right = z
	}
	return &InsertResult[K, V]{isNewEntry: true, newNode: z}
}

func (t *RedBlackTree[K, V]) leftRotate(x *Node[K, V]) *Node[K, V] {
	y := x.right

	// Turn y's left subtree into x's right subtree.
	x.right = y.left
	if y.left != nil {
		y.left.parent = x
	}

	// Link x's parent to y.
	y.parent = x.parent
	if x.parent == nil {
		t.root = y
	} else if x == x.parent.left {
		x.parent.left = y
	} else {
		x.parent.right = y
	}

	// Put x on y's left.
	y.left = x
	x.parent = y

	return y
}

func (t *RedBlackTree[K, V]) rightRotate(y *Node[K, V]) *Node[K, V] {
	x := y.left

	// Turn x's right subtree into y's left subtree.
	y.left = x.right
	if x.right != nil {
		x.right.parent = y
	}

	// Link y's parent to x;
	x.parent = y.parent
	if y.parent == nil {
		t.root = x
	} else if y == y.parent.left {
		y.parent.left = x
	} else {
		y.parent.right = x
	}

	x.right = y
	y.parent = x

	return x
}

func (t *RedBlackTree[K, V]) removeFixup(x, xParent *Node[K, V]) {
	for x != t.root && (x == nil || x.color == black) {
		if x == xParent.left {
			// Note: the text points out that w cannot be null. The reason is not obvious from
			// simply looking at the code; it comes about from the properties of the red-black
			// tree.
			w := xParent.right
			if w.color == red {
				// Case 1
				w.color = black
				xParent.color = red
				t.leftRotate(xParent)
				w = xParent.right
			}
			if (w.left == nil || w.left.color == black) &&
				(w.right == nil || w.right.color == black) {
				// Case 2
				w.color = red
				x = xParent
				xParent = x.parent
			} else {
				if w.right == nil || w.right.color == black {
					// Case 3
					w.left.color = black
					w.color = red
					t.rightRotate(w)
					w = xParent.right
				}
				// Case 4
				w.color = xParent.color
				xParent.color = black
				if w.right != nil {
					w.right.color = black
				}
				t.leftRotate(xParent)
				x = t.root
				xParent = x.parent
			}
		} else {
			// Same as "then" clause with "right" and "left" exchanged.
			w := xParent.left
			if w.color == red {
				// Case 1
				w.color = black
				xParent.color = red
				t.rightRotate(xParent)
				w = xParent.left
			}
			if (w.right == nil || w.right.color == black) &&
				(w.left == nil || w.left.color == black) {
				// Case 2
				w.color = red
				x = xParent
				xParent = x.parent
			} else {
				if w.left == nil || w.left.color == black {
					// Case 3
					w.right.color = black
					w.color = red
					t.leftRotate(w)
					w = xParent.left
				}
				// Case 4
				w.color = xParent.color
				xParent.color = black
				if w.left != nil {
					w.left.color = black
				}
				t.rightRotate(xParent)
				x = t.root
				xParent = x.parent
			}
		}
	}
	if x != nil {
		x.color = black
	}
}
