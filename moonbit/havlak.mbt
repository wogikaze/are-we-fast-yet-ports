// Adapted based on SOM and Java benchmark.
//  Copyright 2011 Google Inc.
//
//      Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//      You may obtain a copy of the License at
//
//  http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//      See the License for the specific language governing permissions and
//          limitations under the License.

///|
struct BasicBlock {
  name : Int32
  in_edges : @som.Vector[BasicBlock]
  out_edges : @som.Vector[BasicBlock]
}

///|
fn BasicBlock::BasicBlock(name : Int32) -> BasicBlock {
  { name, in_edges: @som.Vector(size=2), out_edges: @som.Vector(size=2), }
}

///|
fn BasicBlock::get_num_pred(self : BasicBlock) -> Int32 {
  self.in_edges.size()
}

///|
fn BasicBlock::add_out_edge(self : BasicBlock, to : BasicBlock) -> Unit {
  self.out_edges.append(to)
}

///|
fn BasicBlock::add_in_edge(self : BasicBlock, from : BasicBlock) -> Unit {
  self.in_edges.append(from)
}

///|
impl @som.CustomHash for BasicBlock with fn custom_hash(self) {
  self.name
}

///|
#warnings("-unused_field")
struct BasicBlockEdge {
  from : BasicBlock
  to : BasicBlock
}

///|
fn add_basic_block_edge(
  cfg : ControlFlowGraph,
  from_name : Int32,
  to_name : Int32,
) -> Unit {
  let from = cfg.create_node(from_name)
  let to = cfg.create_node(to_name)
  from.add_out_edge(to)
  to.add_in_edge(from)
  cfg.add_edge({ from, to, })
}

///|
struct ControlFlowGraph {
  mut start_node : BasicBlock?
  basic_block_map : @som.Vector[BasicBlock]
  edge_list : @som.Vector[BasicBlockEdge]
}

///|
fn ControlFlowGraph::ControlFlowGraph() -> ControlFlowGraph {
  {
    start_node: None,
    basic_block_map: @som.Vector(),
    edge_list: @som.Vector(),
  }
}

///|
fn ControlFlowGraph::create_node(
  self : ControlFlowGraph,
  name : Int32,
) -> BasicBlock {
  let node = if self.basic_block_map.at(name) is Some(_) {
    self.basic_block_map.at(name).unwrap()
  } else {
    let node = BasicBlock(name)
    self.basic_block_map.at_put(name, node)
    node
  }
  if self.get_num_nodes() == 1 {
    self.start_node = Some(node)
  }
  node
}

///|
fn ControlFlowGraph::add_edge(
  self : ControlFlowGraph,
  edge : BasicBlockEdge,
) -> Unit {
  self.edge_list.append(edge)
}

///|
fn ControlFlowGraph::get_num_nodes(self : ControlFlowGraph) -> Int32 {
  self.basic_block_map.size()
}

///|
#warnings("-unused_field")
struct SimpleLoop {
  is_reducible : Bool
  mut parent : SimpleLoop?
  mut is_root : Bool
  mut nesting_level : Int32
  mut depth_level : Int32
  mut counter : Int32
  basic_blocks : @som.IdentitySet[BasicBlock]
  children : @som.IdentitySet[SimpleLoop]
  header : BasicBlock?
}

///|
fn SimpleLoop::SimpleLoop(bb : BasicBlock?, is_reducible : Bool) -> SimpleLoop {
  let basic_blocks = @som.IdentitySet()
  let children = @som.IdentitySet()
  if bb is Some(bb) {
    basic_blocks.add(bb)
  }
  {
    is_reducible,
    parent: None,
    is_root: false,
    nesting_level: 0,
    depth_level: 0,
    counter: 0,
    basic_blocks,
    children,
    header: bb,
  }
}

///|
fn SimpleLoop::add_node(self : SimpleLoop, bb : BasicBlock) -> Unit {
  self.basic_blocks.add(bb)
}

///|
fn SimpleLoop::add_child_loop(self : SimpleLoop, child : SimpleLoop) -> Unit {
  self.children.add(child)
}

///|
fn SimpleLoop::set_parent(self : SimpleLoop, parent : SimpleLoop) -> Unit {
  self.parent = Some(parent)
  parent.add_child_loop(self)
}

///|
fn SimpleLoop::set_nesting_level(self : SimpleLoop, level : Int32) -> Unit {
  self.nesting_level = level
  if level == 0 {
    self.is_root = true
  }
}

///|
struct LoopStructureGraph {
  mut loop_counter : Int32
  loops : @som.Vector[SimpleLoop]
  root : SimpleLoop
}

///|
fn LoopStructureGraph::LoopStructureGraph() -> LoopStructureGraph {
  let lsg = {
    loop_counter: 0,
    loops: @som.Vector(),
    root: SimpleLoop(None, true),
  }
  lsg.root.set_nesting_level(0)
  lsg.root.counter = lsg.loop_counter
  lsg.loop_counter += 1
  lsg.loops.append(lsg.root)
  lsg
}

///|
fn LoopStructureGraph::create_new_loop(
  self : LoopStructureGraph,
  bb : BasicBlock,
  is_reducible : Bool,
) -> SimpleLoop {
  let new_loop = SimpleLoop(Some(bb), is_reducible)
  new_loop.counter = self.loop_counter
  self.loop_counter += 1
  self.loops.append(new_loop)
  new_loop
}

///|
fn LoopStructureGraph::calculate_nesting_level(
  self : LoopStructureGraph,
) -> Unit {
  // link up all 1st level loops to artificial root node.
  self.loops.for_each(liter => {
    if !liter.is_root {
      if liter.parent is None {
        liter.set_parent(self.root)
      }
    }
  })
  // recursively traverse the tree and assign levels.
  self.calculate_nesting_level_rec(self.root, 0)
}

///|
fn LoopStructureGraph::calculate_nesting_level_rec(
  self : LoopStructureGraph,
  current : SimpleLoop,
  depth : Int32,
) -> Unit {
  current.depth_level = depth
  current.children.for_each(liter => {
    self.calculate_nesting_level_rec(liter, depth + 1)
    current.set_nesting_level(
      if current.nesting_level > 1 + liter.nesting_level {
        current.nesting_level
      } else {
        1 + liter.nesting_level
      },
    )
  })
}

///|
fn LoopStructureGraph::get_num_loops(self : LoopStructureGraph) -> Int32 {
  self.loops.size()
}

///|
struct UnionFindNode {
  mut parent : UnionFindNode?
  mut bb : BasicBlock?
  mut dfs_number : Int32
  mut loop_ : SimpleLoop?
}

///|
fn UnionFindNode::UnionFindNode() -> UnionFindNode {
  { parent: None, bb: None, dfs_number: 0, loop_: None, }
}

///|
/// Initialize this node.
fn UnionFindNode::init_node(
  self : UnionFindNode,
  bb : BasicBlock,
  dfs_number : Int32,
) -> Unit {
  self.parent = Some(self)
  self.bb = Some(bb)
  self.dfs_number = dfs_number
  self.loop_ = None
}

///|
/// Union/Find Algorithm - The find routine.
///
/// Implemented with Path Compression (inner loops are only
/// visited and collapsed once, however, deep nests would still
/// result in significant traversals).
fn UnionFindNode::find_set(self : UnionFindNode) -> UnionFindNode {
  let node_list = @som.Vector()
  let mut node = self
  while true {
    let parent = node.parent.unwrap()
    if physical_equal(node, parent) {
      break
    }
    if !physical_equal(parent, parent.parent.unwrap()) {
      node_list.append(node)
    }
    node = parent
  }
  // Path Compression, all nodes' parents point to the 1st level parent.
  node_list.for_each(iter => iter.union(self.parent.unwrap()))
  node
}

///|
/// Union/Find Algorithm - The union routine.
///
/// Trivial. Assigning parent pointer is enough,
/// we rely on path compression.
fn UnionFindNode::union(self : UnionFindNode, other : UnionFindNode) -> Unit {
  self.parent = Some(other)
}

///|
#warnings("-unused_constructor")
enum BasicBlockClass {
  NonHeader // a regular BB
  Reducible // reducible loop
  SelfLoop // single BB loop
  Irreducible // irreducible loop
  Dead // a dead BB
}

///|
const UNVISITED = 2147483647 // Marker for uninitialized nodes.

///|
const MAXNONBACKPREDS = 32768 // Safeguard against pathological algorithm behavior.

///|
struct HavlakLoopFinder {
  cfg : ControlFlowGraph
  lsg : LoopStructureGraph
  non_back_preds : @som.Vector[@som.Set[Int32]]
  back_preds : @som.Vector[@som.Vector[Int32]]
  number : @som.IdentityDictionary[BasicBlock, Int32]
  mut max_size : Int32
  mut header : FixedArray[Int32]
  mut type_ : FixedArray[BasicBlockClass]
  mut last : FixedArray[Int32]
  mut nodes : FixedArray[UnionFindNode?]
}

///|
fn HavlakLoopFinder::HavlakLoopFinder(
  cfg : ControlFlowGraph,
  lsg : LoopStructureGraph,
) -> HavlakLoopFinder {
  {
    cfg,
    lsg,
    non_back_preds: @som.Vector(),
    back_preds: @som.Vector(),
    number: @som.IdentityDictionary(),
    max_size: 0,
    header: [],
    type_: [],
    last: [],
    nodes: [],
  }
}

///|
/// As described in the paper, determine whether a node 'w' is a
/// "true" ancestor for node 'v'.
///
/// Dominance can be tested quickly using a pre-order trick
/// for depth-first spanning trees. This is why DFS is the first
/// thing we run below.
fn HavlakLoopFinder::is_ancestor(
  self : HavlakLoopFinder,
  w : Int32,
  v : Int32,
) -> Bool {
  w <= v && v <= self.last[w]
}

///|
/// DFS - Depth-First-Search
///
/// DESCRIPTION:
/// Simple depth first traversal along out edges with node numbering.
fn HavlakLoopFinder::do_dfs(
  self : HavlakLoopFinder,
  current_node : BasicBlock,
  current : Int32,
) -> Int32 {
  self.nodes[current].unwrap().init_node(current_node, current)
  self.number.at_put(current_node, current)
  let mut last_id = current
  let outer_blocks = current_node.out_edges
  for i = 0; i < outer_blocks.size(); i = i + 1 {
    let target = outer_blocks.at(i).unwrap()
    if self.number.at(target).unwrap() == UNVISITED {
      last_id = self.do_dfs(target, last_id + 1)
    }
  }
  self.last[current] = last_id
  last_id
}

///|
fn HavlakLoopFinder::init_all_nodes(self : HavlakLoopFinder) -> Unit {
  // Step a:
  //   - initialize all nodes as unvisited.
  //   - depth-first traversal and numbering.
  //   - unreached BB's are marked as dead.
  self.cfg.basic_block_map.for_each(bb => self.number.at_put(bb, UNVISITED))
  self.do_dfs(self.cfg.start_node.unwrap(), 0) |> ignore
}

///|
fn HavlakLoopFinder::identify_edges(
  self : HavlakLoopFinder,
  size : Int32,
) -> Unit {
  // Step b:
  //   - iterate over all nodes.
  //
  //   A backedge comes from a descendant in the DFS tree, and non-backedges
  //   from non-descendants (following Tarjan).
  //
  //   - check incoming edges 'v' and add them to either
  //     - the list of backedges (backPreds) or
  //     - the list of non-backedges (nonBackPreds)
  for w = 0; w < size; w = w + 1 {
    self.header[w] = 0
    self.type_[w] = NonHeader
    match self.nodes[w].unwrap().bb {
      None => self.type_[w] = Dead
      Some(node_w) => self.process_edges(node_w, w)
    }
  }
}

///|
fn HavlakLoopFinder::process_edges(
  self : HavlakLoopFinder,
  node_w : BasicBlock,
  w : Int32,
) -> Unit {
  if node_w.get_num_pred() > 0 {
    node_w.in_edges.for_each(node_v => {
      let v = self.number.at(node_v).unwrap()
      if v != UNVISITED {
        if self.is_ancestor(w, v) {
          self.back_preds.at(w).unwrap().append(v)
        } else {
          self.non_back_preds.at(w).unwrap().add(v)
        }
      }
    })
  }
}

///|
/// Find loops and build loop forest using Havlak's algorithm, which
/// is derived from Tarjan. Variable names and step numbering has
/// been chosen to be identical to the nomenclature in Havlak's
/// paper (which, in turn, is similar to the one used by Tarjan).
fn HavlakLoopFinder::find_loops(self : HavlakLoopFinder) -> Unit {
  if self.cfg.start_node is None {
    return
  }
  let size = self.cfg.get_num_nodes()
  self.non_back_preds.remove_all()
  self.back_preds.remove_all()
  self.number.remove_all()
  if size > self.max_size {
    self.header = FixedArray::make(size, 0)
    self.type_ = FixedArray::make(size, NonHeader)
    self.last = FixedArray::make(size, 0)
    self.nodes = FixedArray::make(size, None)
    self.max_size = size
  }
  for i = 0; i < size; i = i + 1 {
    self.non_back_preds.append(@som.Set())
    self.back_preds.append(@som.Vector())
    self.nodes[i] = Some(UnionFindNode())
  }
  self.init_all_nodes()
  self.identify_edges(size)

  // Start node is root of all other loops.
  self.header[0] = 0

  // Step c:
  //
  // The outer loop, unchanged from Tarjan. It does nothing except
  // for those nodes which are the destinations of backedges.
  // For a header node w, we chase backward from the sources of the
  // backedges adding nodes to the set P, representing the body of
  // the loop headed by w.
  //
  // By running through the nodes in reverse of the DFST preorder,
  // we ensure that inner loop headers will be processed before the
  // headers for surrounding loops.
  for w = size - 1; w >= 0; w = w - 1 {
    // this is 'P' in Havlak's paper
    let node_pool = @som.Vector()
    if self.nodes[w].unwrap().bb is Some(node_w) {
      self.step_d(w, node_pool)

      // Copy nodePool to workList.
      let work_list = @som.Vector()
      node_pool.for_each(niter => work_list.append(niter))
      if node_pool.size() != 0 {
        self.type_[w] = Reducible
      }

      // work the list...
      while !work_list.is_empty() {
        let x = work_list.remove_first().unwrap()

        // Step e:
        //
        // Step e represents the main difference from Tarjan's method.
        // Chasing upwards from the sources of a node w's backedges. If
        // there is a node y' that is not a descendant of w, w is marked
        // the header of an irreducible loop, there is another entry
        // into this loop that avoids w.

        // The algorithm has degenerated. Break and
        // return in this case.
        let non_back_size = self.non_back_preds.at(x.dfs_number).unwrap().size()
        if non_back_size > MAXNONBACKPREDS {
          return
        }
        self.step_e_process_non_back_preds(w, node_pool, work_list, x)
      }

      // Collapse/Unionize nodes in a SCC to a single node
      // For every SCC found, create a loop descriptor and link it in.
      if node_pool.size() > 0 || self.type_[w] is SelfLoop {
        let new_loop = self.lsg.create_new_loop(
          node_w,
          !(self.type_[w] is Irreducible),
        )
        self.set_loop_attributes(w, node_pool, new_loop)
      }
    }
  } // Step c
}

///|
fn HavlakLoopFinder::step_e_process_non_back_preds(
  self : HavlakLoopFinder,
  w : Int32,
  node_pool : @som.Vector[UnionFindNode],
  work_list : @som.Vector[UnionFindNode],
  x : UnionFindNode,
) -> Unit {
  self.non_back_preds
  .at(x.dfs_number)
  .unwrap()
  .for_each(iter => {
    let y = self.nodes[iter].unwrap()
    let ydash = y.find_set()
    if !self.is_ancestor(w, ydash.dfs_number) {
      self.type_[w] = Irreducible
      self.non_back_preds.at(w).unwrap().add(ydash.dfs_number)
    } else if ydash.dfs_number != w {
      if !node_pool.has_some(e => physical_equal(e, ydash)) {
        work_list.append(ydash)
        node_pool.append(ydash)
      }
    }
  })
}

///|
fn HavlakLoopFinder::set_loop_attributes(
  self : HavlakLoopFinder,
  w : Int32,
  node_pool : @som.Vector[UnionFindNode],
  new_loop : SimpleLoop,
) -> Unit {
  // At this point, one can set attributes to the loop, such as:
  //
  // the bottom node:
  //    iter  = backPreds[w].begin();
  //    loop bottom is: nodes[iter].node);
  //
  // the number of backedges:
  //    backPreds[w].size()
  //
  // whether this loop is reducible:
  //    type[w] != BasicBlockClass.BB_IRREDUCIBLE
  self.nodes[w].unwrap().loop_ = Some(new_loop)
  node_pool.for_each(node => {
    // Add nodes to loop descriptor.
    self.header[node.dfs_number] = w
    node.union(self.nodes[w].unwrap())

    // Nested loops are not added, but linked together.
    match node.loop_ {
      Some(inner) => inner.set_parent(new_loop)
      None => new_loop.add_node(node.bb.unwrap())
    }
  })
}

///|
fn HavlakLoopFinder::step_d(
  self : HavlakLoopFinder,
  w : Int32,
  node_pool : @som.Vector[UnionFindNode],
) -> Unit {
  self.back_preds
  .at(w)
  .unwrap()
  .for_each(v => {
    if v != w {
      node_pool.append(self.nodes[v].unwrap().find_set())
    } else {
      self.type_[w] = SelfLoop
    }
  })
}

///|
struct LoopTesterApp {
  cfg : ControlFlowGraph
  lsg : LoopStructureGraph
}

///|
fn LoopTesterApp::LoopTesterApp() -> LoopTesterApp {
  let app = { cfg: ControlFlowGraph(), lsg: LoopStructureGraph(), }
  app.cfg.create_node(0) |> ignore
  app
}

///|
/// Create 4 basic blocks, corresponding to and if/then/else clause
/// with a CFG that looks like a diamond
fn LoopTesterApp::build_diamond(self : LoopTesterApp, start : Int32) -> Int32 {
  let bb0 = start
  add_basic_block_edge(self.cfg, bb0, bb0 + 1)
  add_basic_block_edge(self.cfg, bb0, bb0 + 2)
  add_basic_block_edge(self.cfg, bb0 + 1, bb0 + 3)
  add_basic_block_edge(self.cfg, bb0 + 2, bb0 + 3)
  bb0 + 3
}

///|
/// Connect two existing nodes
fn LoopTesterApp::build_connect(
  self : LoopTesterApp,
  start : Int32,
  end : Int32,
) -> Unit {
  add_basic_block_edge(self.cfg, start, end)
}

///|
/// Form a straight connected sequence of n basic blocks
fn LoopTesterApp::build_straight(
  self : LoopTesterApp,
  start : Int32,
  n : Int32,
) -> Int32 {
  for i = 0; i < n; i = i + 1 {
    self.build_connect(start + i, start + i + 1)
  }
  start + n
}

///|
/// Construct a simple loop with two diamonds in it
fn LoopTesterApp::build_base_loop(self : LoopTesterApp, from : Int32) -> Int32 {
  let header = self.build_straight(from, 1)
  let diamond1 = self.build_diamond(header)
  let d11 = self.build_straight(diamond1, 1)
  let diamond2 = self.build_diamond(d11)
  let footer = self.build_straight(diamond2, 1)
  self.build_connect(diamond2, d11)
  self.build_connect(diamond1, header)
  self.build_connect(footer, from)
  self.build_straight(footer, 1)
}

///|
fn LoopTesterApp::main_(
  self : LoopTesterApp,
  num_dummy_loops : Int32,
  find_loop_iterations : Int32,
  par_loops : Int32,
  ppar_loops : Int32,
  pppar_loops : Int32,
) -> (Int32, Int32) {
  self.construct_simple_cfg()
  self.add_dummy_loops(num_dummy_loops)
  self.construct_cfg(par_loops, ppar_loops, pppar_loops)

  // Performing Loop Recognition, 1 Iteration, then findLoopIteration
  self.find_loops(self.lsg)
  for i = 0; i < find_loop_iterations; i = i + 1 {
    self.find_loops(LoopStructureGraph())
  }
  self.lsg.calculate_nesting_level()
  (self.lsg.get_num_loops(), self.cfg.get_num_nodes())
}

///|
fn LoopTesterApp::construct_cfg(
  self : LoopTesterApp,
  par_loops : Int32,
  ppar_loops : Int32,
  pppar_loops : Int32,
) -> Unit {
  let mut n = 2
  for parlooptrees = 0
      parlooptrees < par_loops
      parlooptrees = parlooptrees + 1 {
    self.cfg.create_node(n + 1) |> ignore
    self.build_connect(2, n + 1)
    n += 1
    for i = 0; i < ppar_loops; i = i + 1 {
      let top = n
      n = self.build_straight(n, 1)
      for j = 0; j < pppar_loops; j = j + 1 {
        n = self.build_base_loop(n)
      }
      let bottom = self.build_straight(n, 1)
      self.build_connect(n, top)
      n = bottom
    }
    self.build_connect(n, 1)
  }
}

///|
fn LoopTesterApp::add_dummy_loops(
  self : LoopTesterApp,
  num_dummy_loops : Int32,
) -> Unit {
  for i = 0; i < num_dummy_loops; i = i + 1 {
    self.find_loops(self.lsg)
  }
}

///|
fn LoopTesterApp::find_loops(
  self : LoopTesterApp,
  loop_structure : LoopStructureGraph,
) -> Unit {
  let finder = HavlakLoopFinder(self.cfg, loop_structure)
  finder.find_loops()
}

///|
fn LoopTesterApp::construct_simple_cfg(self : LoopTesterApp) -> Unit {
  self.cfg.create_node(0) |> ignore
  self.build_base_loop(0) |> ignore
  self.cfg.create_node(1) |> ignore
  add_basic_block_edge(self.cfg, 0, 2)
}

///|
struct Havlak {}

///|
fn Havlak::Havlak() -> Havlak {
  Havlak::{ }
}

///|
fn Havlak::verify_result(
  _self : Havlak,
  result : (Int32, Int32),
  inner_iterations : Int32,
) -> Bool {
  match inner_iterations {
    15000 => result.0 == 46602 && result.1 == 5213
    1500 => result.0 == 6102 && result.1 == 5213
    150 => result.0 == 2052 && result.1 == 5213
    15 => result.0 == 1647 && result.1 == 5213
    1 => result.0 == 1605 && result.1 == 5213
    _ => no_verification_result(inner_iterations, "\{result.0}, \{result.1}")
  }
}

///|
impl Benchmark for Havlak with fn inner_benchmark_loop(self, inner_iterations) {
  self.verify_result(
    LoopTesterApp().main_(inner_iterations, 50, 10, 10, 5),
    inner_iterations,
  )
}
