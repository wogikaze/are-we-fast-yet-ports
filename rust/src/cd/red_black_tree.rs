use std::cmp::Ordering;

use crate::arena::{define_id, Arena};

pub trait Key: Copy {
    fn compare_to(self, other: Self) -> Ordering;
}

#[derive(Clone, Copy, PartialEq)]
enum Color {
    Red,
    Black,
}

define_id!(NodeId);

struct Node<K, V> {
    key: K,
    value: V,
    left: Option<NodeId>,
    right: Option<NodeId>,
    parent: Option<NodeId>,
    color: Color,
}

enum InsertResult<V> {
    NewEntry(NodeId),
    OldValue(V),
}

/// The nodes live in an arena owned by the tree. The slot of a removed node
/// is reused by a later insertion.
pub struct RedBlackTree<K, V> {
    nodes: Arena<NodeId, Node<K, V>>,
    unused: Vec<NodeId>,
    root: Option<NodeId>,
}

impl<K: Key, V> RedBlackTree<K, V> {
    pub fn new() -> Self {
        RedBlackTree {
            nodes: Arena::new(),
            unused: Vec::new(),
            root: None,
        }
    }

    fn left(&self, x: NodeId) -> Option<NodeId> {
        self.nodes[x].left
    }

    fn right(&self, x: NodeId) -> Option<NodeId> {
        self.nodes[x].right
    }

    fn parent(&self, x: NodeId) -> Option<NodeId> {
        self.nodes[x].parent
    }

    /// The parent of a node which is known to have one.
    fn parent_of(&self, x: NodeId) -> NodeId {
        self.nodes[x].parent.expect("node has no parent")
    }

    fn set_color(&mut self, x: NodeId, color: Color) {
        self.nodes[x].color = color;
    }

    fn is_red(&self, x: Option<NodeId>) -> bool {
        x.is_some_and(|x| self.nodes[x].color == Color::Red)
    }

    fn tree_minimum(&self, x: NodeId) -> NodeId {
        let mut current = x;
        while let Some(left) = self.left(current) {
            current = left;
        }
        current
    }

    fn successor(&self, node: NodeId) -> Option<NodeId> {
        let mut x = node;
        if let Some(right) = self.right(x) {
            return Some(self.tree_minimum(right));
        }

        let mut y = self.parent(x);
        while let Some(parent) = y {
            if Some(x) != self.right(parent) {
                break;
            }
            x = parent;
            y = self.parent(parent);
        }
        y
    }

    pub fn put(&mut self, key: K, value: V) -> Option<V> {
        let mut x = match self.tree_insert(key, value) {
            InsertResult::OldValue(old_value) => return Some(old_value),
            InsertResult::NewEntry(new_node) => new_node,
        };

        while Some(x) != self.root && self.is_red(self.parent(x)) {
            let parent = self.parent_of(x);
            let grandparent = self.parent_of(parent);
            if Some(parent) == self.left(grandparent) {
                match self.right(grandparent) {
                    Some(y) if self.is_red(Some(y)) => {
                        // Case 1
                        self.set_color(parent, Color::Black);
                        self.set_color(y, Color::Black);
                        self.set_color(grandparent, Color::Red);
                        x = grandparent;
                    }
                    _ => {
                        if Some(x) == self.right(parent) {
                            // Case 2
                            x = parent;
                            self.left_rotate(x);
                        }
                        // Case 3
                        let parent = self.parent_of(x);
                        let grandparent = self.parent_of(parent);
                        self.set_color(parent, Color::Black);
                        self.set_color(grandparent, Color::Red);
                        self.right_rotate(grandparent);
                    }
                }
            } else {
                // Same as "then" clause with "right" and "left" exchanged.
                match self.left(grandparent) {
                    Some(y) if self.is_red(Some(y)) => {
                        // Case 1
                        self.set_color(parent, Color::Black);
                        self.set_color(y, Color::Black);
                        self.set_color(grandparent, Color::Red);
                        x = grandparent;
                    }
                    _ => {
                        if Some(x) == self.left(parent) {
                            // Case 2
                            x = parent;
                            self.right_rotate(x);
                        }
                        // Case 3
                        let parent = self.parent_of(x);
                        let grandparent = self.parent_of(parent);
                        self.set_color(parent, Color::Black);
                        self.set_color(grandparent, Color::Red);
                        self.left_rotate(grandparent);
                    }
                }
            }
        }

        let root = self.root.expect("tree is empty");
        self.set_color(root, Color::Black);
        None
    }

    pub fn remove(&mut self, key: K) -> Option<V>
    where
        V: Copy,
    {
        let z = self.find_node(key)?;

        // Y is the node to be unlinked from the tree.
        let y = if self.left(z).is_none() || self.right(z).is_none() {
            z
        } else {
            self.successor(z).expect("node has no successor")
        };

        // X is the child of y which might potentially replace y in the tree. X might be null at
        // this point.
        let x = self.left(y).or(self.right(y));
        let x_parent = self.parent(y);
        if let Some(x) = x {
            self.nodes[x].parent = x_parent;
        }
        self.replace_child(x_parent, y, x);

        if y != z {
            if self.nodes[y].color == Color::Black {
                self.remove_fixup(x, x_parent);
            }

            let Node {
                left,
                right,
                parent,
                color,
                ..
            } = self.nodes[z];
            let node = &mut self.nodes[y];
            node.parent = parent;
            node.color = color;
            node.left = left;
            node.right = right;

            if let Some(left) = left {
                self.nodes[left].parent = Some(y);
            }
            if let Some(right) = right {
                self.nodes[right].parent = Some(y);
            }
            self.replace_child(parent, z, Some(y));
        } else if self.nodes[y].color == Color::Black {
            self.remove_fixup(x, x_parent);
        }

        self.unused.push(z);
        Some(self.nodes[z].value)
    }

    /// Links `new` where `parent`, or the root if there is none, has `old`.
    fn replace_child(&mut self, parent: Option<NodeId>, old: NodeId, new: Option<NodeId>) {
        match parent {
            None => self.root = new,
            Some(parent) => {
                if Some(old) == self.left(parent) {
                    self.nodes[parent].left = new;
                } else {
                    self.nodes[parent].right = new;
                }
            }
        }
    }

    pub fn get(&self, key: K) -> Option<&V> {
        self.find_node(key).map(|node| &self.nodes[node].value)
    }

    pub fn get_mut(&mut self, key: K) -> Option<&mut V> {
        self.find_node(key).map(|node| &mut self.nodes[node].value)
    }

    pub fn for_each(&mut self, mut callback: impl FnMut(K, &mut V)) {
        let mut current = self.root.map(|root| self.tree_minimum(root));
        while let Some(id) = current {
            let node = &mut self.nodes[id];
            callback(node.key, &mut node.value);
            current = self.successor(id);
        }
    }

    fn find_node(&self, key: K) -> Option<NodeId> {
        let mut current = self.root;
        while let Some(id) = current {
            let node = &self.nodes[id];
            current = match key.compare_to(node.key) {
                Ordering::Equal => return current,
                Ordering::Less => node.left,
                Ordering::Greater => node.right,
            };
        }
        None
    }

    fn tree_insert(&mut self, key: K, value: V) -> InsertResult<V> {
        let mut y = None;
        let mut x = self.root;
        while let Some(id) = x {
            y = x;
            let node = &mut self.nodes[id];
            x = match key.compare_to(node.key) {
                Ordering::Less => node.left,
                Ordering::Greater => node.right,
                Ordering::Equal => {
                    let old_value = std::mem::replace(&mut node.value, value);
                    return InsertResult::OldValue(old_value);
                }
            };
        }

        let z = self.new_node(Node {
            key,
            value,
            left: None,
            right: None,
            parent: y,
            color: Color::Red,
        });
        match y {
            None => self.root = Some(z),
            Some(y) => {
                let parent = &mut self.nodes[y];
                if key.compare_to(parent.key) == Ordering::Less {
                    parent.left = Some(z);
                } else {
                    parent.right = Some(z);
                }
            }
        }
        InsertResult::NewEntry(z)
    }

    fn new_node(&mut self, node: Node<K, V>) -> NodeId {
        match self.unused.pop() {
            Some(id) => {
                self.nodes[id] = node;
                id
            }
            None => self.nodes.alloc(node),
        }
    }

    fn left_rotate(&mut self, x: NodeId) {
        let y = self.right(x).expect("no right child to rotate");

        // Turn y's left subtree into x's right subtree.
        let y_left = self.left(y);
        self.nodes[x].right = y_left;
        if let Some(y_left) = y_left {
            self.nodes[y_left].parent = Some(x);
        }

        // Link x's parent to y.
        let x_parent = self.parent(x);
        self.nodes[y].parent = x_parent;
        self.replace_child(x_parent, x, Some(y));

        // Put x on y's left.
        self.nodes[y].left = Some(x);
        self.nodes[x].parent = Some(y);
    }

    fn right_rotate(&mut self, y: NodeId) {
        let x = self.left(y).expect("no left child to rotate");

        // Turn x's right subtree into y's left subtree.
        let x_right = self.right(x);
        self.nodes[y].left = x_right;
        if let Some(x_right) = x_right {
            self.nodes[x_right].parent = Some(y);
        }

        // Link y's parent to x;
        let y_parent = self.parent(y);
        self.nodes[x].parent = y_parent;
        self.replace_child(y_parent, y, Some(x));

        self.nodes[x].right = Some(y);
        self.nodes[y].parent = Some(x);
    }

    fn remove_fixup(&mut self, mut x: Option<NodeId>, mut x_parent: Option<NodeId>) {
        const NO_SIBLING: &str = "a black node has a sibling";

        while x != self.root && !self.is_red(x) {
            let parent = x_parent.expect("only the root has no parent");
            if x == self.left(parent) {
                // Note: the text points out that w cannot be null. The reason is not obvious from
                // simply looking at the code; it comes about from the properties of the red-black
                // tree.
                let mut w = self.right(parent).expect(NO_SIBLING);
                if self.is_red(Some(w)) {
                    // Case 1
                    self.set_color(w, Color::Black);
                    self.set_color(parent, Color::Red);
                    self.left_rotate(parent);
                    w = self.right(parent).expect(NO_SIBLING);
                }
                if !self.is_red(self.left(w)) && !self.is_red(self.right(w)) {
                    // Case 2
                    self.set_color(w, Color::Red);
                    x = Some(parent);
                    x_parent = self.parent(parent);
                } else {
                    if !self.is_red(self.right(w)) {
                        // Case 3
                        if let Some(left) = self.left(w) {
                            self.set_color(left, Color::Black);
                        }
                        self.set_color(w, Color::Red);
                        self.right_rotate(w);
                        w = self.right(parent).expect(NO_SIBLING);
                    }
                    // Case 4
                    self.set_color(w, self.nodes[parent].color);
                    self.set_color(parent, Color::Black);
                    if let Some(right) = self.right(w) {
                        self.set_color(right, Color::Black);
                    }
                    self.left_rotate(parent);
                    x = self.root;
                    x_parent = None;
                }
            } else {
                // Same as "then" clause with "right" and "left" exchanged.
                let mut w = self.left(parent).expect(NO_SIBLING);
                if self.is_red(Some(w)) {
                    // Case 1
                    self.set_color(w, Color::Black);
                    self.set_color(parent, Color::Red);
                    self.right_rotate(parent);
                    w = self.left(parent).expect(NO_SIBLING);
                }
                if !self.is_red(self.right(w)) && !self.is_red(self.left(w)) {
                    // Case 2
                    self.set_color(w, Color::Red);
                    x = Some(parent);
                    x_parent = self.parent(parent);
                } else {
                    if !self.is_red(self.left(w)) {
                        // Case 3
                        if let Some(right) = self.right(w) {
                            self.set_color(right, Color::Black);
                        }
                        self.set_color(w, Color::Red);
                        self.left_rotate(w);
                        w = self.left(parent).expect(NO_SIBLING);
                    }
                    // Case 4
                    self.set_color(w, self.nodes[parent].color);
                    self.set_color(parent, Color::Black);
                    if let Some(left) = self.left(w) {
                        self.set_color(left, Color::Black);
                    }
                    self.right_rotate(parent);
                    x = self.root;
                    x_parent = None;
                }
            }
        }
        if let Some(x) = x {
            self.set_color(x, Color::Black);
        }
    }
}
