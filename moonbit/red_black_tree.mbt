// Copyright (c) 2001-2010, Purdue University. All rights reserved.
// Copyright (C) 2015 Apple Inc. All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//  * Redistributions of source code must retain the above copyright
//    notice, this list of conditions and the following disclaimer.
//  * Redistributions in binary form must reproduce the above copyright
//    notice, this list of conditions and the following disclaimer in the
//    documentation and/or other materials provided with the distribution.
//  * Neither the name of the Purdue University nor the
//    names of its contributors may be used to endorse or promote products
//    derived from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER BE LIABLE FOR ANY
// DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
// ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
trait Comparable {
  fn compare_to(Self, Self) -> Int32
}

///|
struct Entry[K, V] {
  key : K
  value : V
}

///|
struct InsertResult[K, V] {
  is_new_entry : Bool
  new_node : Node[K, V]?
  old_value : V?
}

///|
enum Color {
  Red
  Black
}

///|
struct Node[K, V] {
  key : K
  mut value : V
  mut left : Node[K, V]?
  mut right : Node[K, V]?
  mut parent : Node[K, V]?
  mut color : Color
}

///|
fn[K, V] Node::Node(key : K, value : V) -> Node[K, V] {
  { key, value, left: None, right: None, parent: None, color: Red, }
}

///|
fn[K, V] tree_minimum(x : Node[K, V]) -> Node[K, V] {
  let mut current = x
  while current.left is Some(left) {
    current = left
  }
  current
}

///|
/// Reference equality of a possibly missing node and a node.
fn[K, V] is_node(a : Node[K, V]?, b : Node[K, V]) -> Bool {
  a is Some(a) && physical_equal(a, b)
}

///|
/// `!node || node.color === 'black'`
fn[K, V] is_black(node : Node[K, V]?) -> Bool {
  match node {
    None => true
    Some(node) => node.color is Black
  }
}

///|
fn[K, V] Node::successor(self : Node[K, V]) -> Node[K, V]? {
  let mut x = self
  if x.right is Some(right) {
    return Some(tree_minimum(right))
  }
  let mut y = x.parent
  while y is Some(node) && is_node(node.right, x) {
    x = node
    y = node.parent
  }
  y
}

///|
struct RedBlackTree[K, V] {
  mut root : Node[K, V]?
}

///|
fn[K, V] RedBlackTree::RedBlackTree() -> RedBlackTree[K, V] {
  { root: None, }
}

///|
fn[K : Comparable, V] RedBlackTree::put(
  self : RedBlackTree[K, V],
  key : K,
  value : V,
) -> V? {
  let insertion_result = self.tree_insert(key, value)
  if !insertion_result.is_new_entry {
    return insertion_result.old_value
  }
  let mut x = insertion_result.new_node.unwrap()
  while !is_node(self.root, x) && x.parent.unwrap().color is Red {
    let parent = x.parent.unwrap()
    let grandparent = parent.parent.unwrap()
    if is_node(grandparent.left, parent) {
      if grandparent.right is Some(y) && y.color is Red {
        // Case 1
        parent.color = Black
        y.color = Black
        grandparent.color = Red
        x = grandparent
      } else {
        if is_node(parent.right, x) {
          // Case 2
          x = parent
          self.left_rotate(x)
        }
        // Case 3
        x.parent.unwrap().color = Black
        x.parent.unwrap().parent.unwrap().color = Red
        self.right_rotate(x.parent.unwrap().parent.unwrap())
      }
    } else if grandparent.left is Some(y) && y.color is Red {
      // Same as "then" clause with "right" and "left" exchanged.
      // Case 1
      parent.color = Black
      y.color = Black
      grandparent.color = Red
      x = grandparent
    } else {
      if is_node(parent.left, x) {
        // Case 2
        x = parent
        self.right_rotate(x)
      }
      // Case 3
      x.parent.unwrap().color = Black
      x.parent.unwrap().parent.unwrap().color = Red
      self.left_rotate(x.parent.unwrap().parent.unwrap())
    }
  }
  self.root.unwrap().color = Black
  None
}

///|
fn[K : Comparable, V] RedBlackTree::remove(
  self : RedBlackTree[K, V],
  key : K,
) -> V? {
  guard self.find_node(key) is Some(z) else { return None }

  // Y is the node to be unlinked from the tree.
  let y = if z.left is None || z.right is None {
    z
  } else {
    z.successor().unwrap()
  }

  // X is the child of y which might potentially replace y in the tree. X might
  // be null at this point.
  let x = if y.left is Some(_) { y.left } else { y.right }
  let x_parent = y.parent
  if x is Some(x) {
    x.parent = y.parent
  }
  match y.parent {
    None => self.root = x
    Some(parent) =>
      if is_node(parent.left, y) {
        parent.left = x
      } else {
        parent.right = x
      }
  }
  if !physical_equal(y, z) {
    if y.color is Black {
      self.remove_fixup(x, x_parent)
    }
    y.parent = z.parent
    y.color = z.color
    y.left = z.left
    y.right = z.right
    if z.left is Some(left) {
      left.parent = Some(y)
    }
    if z.right is Some(right) {
      right.parent = Some(y)
    }
    match z.parent {
      Some(parent) =>
        if is_node(parent.left, z) {
          parent.left = Some(y)
        } else {
          parent.right = Some(y)
        }
      None => self.root = Some(y)
    }
  } else if y.color is Black {
    self.remove_fixup(x, x_parent)
  }
  Some(z.value)
}

///|
fn[K : Comparable, V] RedBlackTree::get(
  self : RedBlackTree[K, V],
  key : K,
) -> V? {
  match self.find_node(key) {
    None => None
    Some(node) => Some(node.value)
  }
}

///|
fn[K, V] RedBlackTree::for_each(
  self : RedBlackTree[K, V],
  callback : (Entry[K, V]) -> Unit,
) -> Unit {
  guard self.root is Some(root) else { return }
  let mut current = Some(tree_minimum(root))
  while current is Some(node) {
    callback({ key: node.key, value: node.value, })
    current = node.successor()
  }
}

///|
fn[K : Comparable, V] RedBlackTree::find_node(
  self : RedBlackTree[K, V],
  key : K,
) -> Node[K, V]? {
  let mut current = self.root
  while current is Some(node) {
    let comparison_result = key.compare_to(node.key)
    if comparison_result == 0 {
      return current
    }
    if comparison_result < 0 {
      current = node.left
    } else {
      current = node.right
    }
  }
  None
}

///|
fn[K : Comparable, V] RedBlackTree::tree_insert(
  self : RedBlackTree[K, V],
  key : K,
  value : V,
) -> InsertResult[K, V] {
  let mut y : Node[K, V]? = None
  let mut x = self.root
  while x is Some(node) {
    y = x
    let comparison_result = key.compare_to(node.key)
    if comparison_result < 0 {
      x = node.left
    } else if comparison_result > 0 {
      x = node.right
    } else {
      let old_value = node.value
      node.value = value
      return {
        is_new_entry: false,
        new_node: None,
        old_value: Some(old_value),
      }
    }
  }
  let z = Node(key, value)
  z.parent = y
  match y {
    None => self.root = Some(z)
    Some(y) =>
      if key.compare_to(y.key) < 0 {
        y.left = Some(z)
      } else {
        y.right = Some(z)
      }
  }
  { is_new_entry: true, new_node: Some(z), old_value: None, }
}

///|
fn[K, V] RedBlackTree::left_rotate(
  self : RedBlackTree[K, V],
  x : Node[K, V],
) -> Unit {
  let y = x.right.unwrap()

  // Turn y's left subtree into x's right subtree.
  x.right = y.left
  if y.left is Some(left) {
    left.parent = Some(x)
  }

  // Link x's parent to y.
  y.parent = x.parent
  match x.parent {
    None => self.root = Some(y)
    Some(parent) =>
      if is_node(parent.left, x) {
        parent.left = Some(y)
      } else {
        parent.right = Some(y)
      }
  }

  // Put x on y's left.
  y.left = Some(x)
  x.parent = Some(y)
}

///|
fn[K, V] RedBlackTree::right_rotate(
  self : RedBlackTree[K, V],
  y : Node[K, V],
) -> Unit {
  let x = y.left.unwrap()

  // Turn x's right subtree into y's left subtree.
  y.left = x.right
  if x.right is Some(right) {
    right.parent = Some(y)
  }

  // Link y's parent to x;
  x.parent = y.parent
  match y.parent {
    None => self.root = Some(x)
    Some(parent) =>
      if is_node(parent.left, y) {
        parent.left = Some(x)
      } else {
        parent.right = Some(x)
      }
  }
  x.right = Some(y)
  y.parent = Some(x)
}

///|
/// `a === b` for possibly missing nodes.
fn[K, V] same_node(a : Node[K, V]?, b : Node[K, V]?) -> Bool {
  match (a, b) {
    (None, None) => true
    (Some(a), Some(b)) => physical_equal(a, b)
    _ => false
  }
}

///|
fn[K, V] RedBlackTree::remove_fixup(
  self : RedBlackTree[K, V],
  x : Node[K, V]?,
  x_parent : Node[K, V]?,
) -> Unit {
  let mut x = x
  let mut x_parent = x_parent
  while !same_node(x, self.root) && is_black(x) {
    let parent = x_parent.unwrap()
    if same_node(x, parent.left) {
      // Note: the text points out that w cannot be null. The reason is not
      // obvious from simply looking at the code; it comes about from the
      // properties of the red-black tree.
      let mut w = parent.right.unwrap()
      if w.color is Red {
        // Case 1
        w.color = Black
        parent.color = Red
        self.left_rotate(parent)
        w = parent.right.unwrap()
      }
      if is_black(w.left) && is_black(w.right) {
        // Case 2
        w.color = Red
        x = x_parent
        x_parent = parent.parent
      } else {
        if is_black(w.right) {
          // Case 3
          w.left.unwrap().color = Black
          w.color = Red
          self.right_rotate(w)
          w = parent.right.unwrap()
        }
        // Case 4
        w.color = parent.color
        parent.color = Black
        if w.right is Some(right) {
          right.color = Black
        }
        self.left_rotate(parent)
        x = self.root
        x_parent = x.unwrap().parent
      }
    } else {
      // Same as "then" clause with "right" and "left" exchanged.
      let mut w = parent.left.unwrap()
      if w.color is Red {
        // Case 1
        w.color = Black
        parent.color = Red
        self.right_rotate(parent)
        w = parent.left.unwrap()
      }
      if is_black(w.right) && is_black(w.left) {
        // Case 2
        w.color = Red
        x = x_parent
        x_parent = parent.parent
      } else {
        if is_black(w.left) {
          // Case 3
          w.right.unwrap().color = Black
          w.color = Red
          self.left_rotate(w)
          w = parent.left.unwrap()
        }
        // Case 4
        w.color = parent.color
        parent.color = Black
        if w.left is Some(left) {
          left.color = Black
        }
        self.right_rotate(parent)
        x = self.root
        x_parent = x.unwrap().parent
      }
    }
  }
  if x is Some(x) {
    x.color = Black
  }
}
