use crate::arena::{define_id, Arena, Id};
use crate::benchmark::Benchmark;
use crate::som::{DictKey, IdentityDictionary, IdentitySet, Set, Vector};

define_id!(BlockId);
define_id!(LoopId);
define_id!(NodeId);

struct BasicBlock {
    name: u32,
    in_edges: Vector<BlockId>,
    out_edges: Vector<BlockId>,
}

impl BasicBlock {
    fn new(name: u32) -> Self {
        BasicBlock {
            name,
            in_edges: Vector::with_size(2),
            out_edges: Vector::with_size(2),
        }
    }

    fn get_num_pred(&self) -> usize {
        self.in_edges.size()
    }
}

impl DictKey for &BasicBlock {
    fn custom_hash(self) -> u32 {
        self.name
    }

    fn is_same(self, other: Self) -> bool {
        std::ptr::eq(self, other)
    }
}

#[allow(dead_code)] // never read, as upstream
struct BasicBlockEdge {
    from: BlockId,
    to: BlockId,
}

struct ControlFlowGraph {
    blocks: Arena<BlockId, BasicBlock>,
    start_node: Option<BlockId>,
    basic_block_map: Vector<BlockId>,
    edge_list: Vector<BasicBlockEdge>,
}

impl ControlFlowGraph {
    fn new() -> Self {
        ControlFlowGraph {
            blocks: Arena::new(),
            start_node: None,
            basic_block_map: Vector::new(),
            edge_list: Vector::new(),
        }
    }

    fn create_node(&mut self, name: u32) -> BlockId {
        let node = match self.basic_block_map.at(name as usize) {
            Some(&node) => node,
            None => {
                let node = self.blocks.alloc(BasicBlock::new(name));
                self.basic_block_map.at_put(name as usize, node);
                node
            }
        };

        if self.get_num_nodes() == 1 {
            self.start_node = Some(node);
        }
        node
    }

    /// Upstream's constructor of `BasicBlockEdge`.
    fn create_edge(&mut self, from_name: u32, to_name: u32) {
        let from = self.create_node(from_name);
        let to = self.create_node(to_name);

        self.blocks[from].out_edges.append(to);
        self.blocks[to].in_edges.append(from);

        self.edge_list.append(BasicBlockEdge { from, to });
    }

    fn get_num_nodes(&self) -> usize {
        self.basic_block_map.size()
    }
}

#[allow(dead_code)] // some attributes are only written, as upstream
struct SimpleLoop {
    is_reducible: bool,
    parent: Option<LoopId>,
    is_root: bool,
    nesting_level: i32,
    depth_level: i32,
    counter: i32,
    basic_blocks: IdentitySet<BlockId>,
    children: IdentitySet<LoopId>,
    header: Option<BlockId>,
}

impl SimpleLoop {
    fn new(bb: Option<BlockId>, is_reducible: bool) -> Self {
        let mut basic_blocks = IdentitySet::new();
        if let Some(bb) = bb {
            basic_blocks.add(bb);
        }
        SimpleLoop {
            is_reducible,
            parent: None,
            is_root: false,
            nesting_level: 0,
            depth_level: 0,
            counter: 0,
            basic_blocks,
            children: IdentitySet::new(),
            header: bb,
        }
    }

    fn set_nesting_level(&mut self, level: i32) {
        self.nesting_level = level;
        if level == 0 {
            self.is_root = true;
        }
    }
}

struct LoopStructureGraph {
    arena: Arena<LoopId, SimpleLoop>,
    loop_counter: i32,
    loops: Vector<LoopId>,
    root: LoopId,
}

impl LoopStructureGraph {
    fn new() -> Self {
        let mut root_loop = SimpleLoop::new(None, true);
        root_loop.set_nesting_level(0);

        let mut arena = Arena::new();
        let root = arena.alloc(root_loop);
        let mut loops = Vector::new();
        loops.append(root);
        LoopStructureGraph {
            arena,
            loop_counter: 1,
            loops,
            root,
        }
    }

    fn create_new_loop(&mut self, bb: BlockId, is_reducible: bool) -> LoopId {
        let mut new_loop = SimpleLoop::new(Some(bb), is_reducible);
        new_loop.counter = self.loop_counter;
        self.loop_counter += 1;
        let id = self.arena.alloc(new_loop);
        self.loops.append(id);
        id
    }

    fn set_parent(&mut self, child: LoopId, parent: LoopId) {
        self.arena[child].parent = Some(parent);
        self.arena[parent].children.add(child);
    }

    fn calculate_nesting_level(&mut self) {
        // link up all 1st level loops to artificial root node.
        for i in 0..self.loops.size() {
            let liter = *self.loops.at(i).unwrap();
            if !self.arena[liter].is_root && self.arena[liter].parent.is_none() {
                self.set_parent(liter, self.root);
            }
        }

        // recursively traverse the tree and assign levels.
        self.calculate_nesting_level_rec(self.root, 0);
    }

    fn calculate_nesting_level_rec(&mut self, current: LoopId, depth: i32) {
        self.arena[current].depth_level = depth;
        for i in 0..self.arena[current].children.size() {
            let liter = *self.arena[current].children.at(i).unwrap();
            self.calculate_nesting_level_rec(liter, depth + 1);

            let level = self.arena[current]
                .nesting_level
                .max(1 + self.arena[liter].nesting_level);
            self.arena[current].set_nesting_level(level);
        }
    }

    fn get_num_loops(&self) -> usize {
        self.loops.size()
    }
}

struct UnionFindNode {
    parent: NodeId,
    bb: Option<BlockId>,
    dfs_number: i32,
    loop_: Option<LoopId>,
}

impl UnionFindNode {
    fn init_node(&mut self, this: NodeId, bb: BlockId, dfs_number: i32) {
        self.parent = this;
        self.bb = Some(bb);
        self.dfs_number = dfs_number;
        self.loop_ = None;
    }
}

type Nodes = Arena<NodeId, UnionFindNode>;

fn node_id(dfs_number: i32) -> NodeId {
    NodeId::from_index(dfs_number as usize)
}

// Union/Find Algorithm - The find routine.
//
// Implemented with Path Compression (inner loops are only
// visited and collapsed once, however, deep nests would still
// result in significant traversals).
fn find_set(nodes: &mut Nodes, this: NodeId) -> NodeId {
    let mut node_list = Vector::new();
    let mut node = this;

    while node != nodes[node].parent {
        let parent = nodes[node].parent;
        if parent != nodes[parent].parent {
            node_list.append(node);
        }
        node = parent;
    }

    // Path Compression, all nodes' parents point to the 1st level parent.
    node_list.for_each(|&iter| nodes[iter].parent = nodes[this].parent);
    node
}

#[derive(Clone, Copy, PartialEq)]
enum BlockType {
    NonHeader,
    Reducible,
    SelfLoop,
    Irreducible,
    Dead,
}

const UNVISITED: i32 = i32::MAX; // Marker for uninitialized nodes.
const MAXNONBACKPREDS: usize = 32 * 1024; // Safeguard against pathological algorithm behavior.

struct HavlakLoopFinder<'a> {
    non_back_preds: Vector<Set<i32>>,
    back_preds: Vector<Vector<i32>>,
    number: IdentityDictionary<&'a BasicBlock, i32>,
    max_size: usize,

    header: Box<[i32]>,
    type_: Box<[BlockType]>,
    last: Box<[i32]>,
    nodes: Nodes,

    cfg: &'a ControlFlowGraph,
    lsg: &'a mut LoopStructureGraph,
}

impl<'a> HavlakLoopFinder<'a> {
    fn new(cfg: &'a ControlFlowGraph, lsg: &'a mut LoopStructureGraph) -> Self {
        HavlakLoopFinder {
            non_back_preds: Vector::new(),
            back_preds: Vector::new(),
            number: IdentityDictionary::new(),
            max_size: 0,
            header: Box::default(),
            type_: Box::default(),
            last: Box::default(),
            nodes: Arena::new(),
            cfg,
            lsg,
        }
    }

    // As described in the paper, determine whether a node 'w' is a
    // "true" ancestor for node 'v'.
    //
    // Dominance can be tested quickly using a pre-order trick
    // for depth-first spanning trees. This is why DFS is the first
    // thing we run below.
    fn is_ancestor(&self, w: i32, v: i32) -> bool {
        w <= v && v <= self.last[w as usize]
    }

    // Simple depth first traversal along out edges with node numbering.
    fn do_dfs(&mut self, current_node: BlockId, current: i32) -> i32 {
        let cfg = self.cfg;
        let block = &cfg.blocks[current_node];

        let id = node_id(current);
        self.nodes[id].init_node(id, current_node, current);
        self.number.at_put(block, current);

        let mut last_id = current;
        let outer_blocks = &block.out_edges;

        for i in 0..outer_blocks.size() {
            let target = *outer_blocks.at(i).unwrap();
            if self.number.at(&cfg.blocks[target]) == Some(UNVISITED) {
                last_id = self.do_dfs(target, last_id + 1);
            }
        }

        self.last[current as usize] = last_id;
        last_id
    }

    // - initialize all nodes as unvisited.
    // - depth-first traversal and numbering.
    // - unreached BB's are marked as dead.
    fn init_all_nodes(&mut self, start_node: BlockId) {
        let cfg = self.cfg;
        cfg.basic_block_map
            .for_each(|&bb| self.number.at_put(&cfg.blocks[bb], UNVISITED));

        self.do_dfs(start_node, 0);
    }

    // Iterate over all nodes.
    //
    // A backedge comes from a descendant in the DFS tree, and non-backedges
    // from non-descendants (following Tarjan).
    //
    // - check incoming edges 'v' and add them to either
    //   - the list of backedges (back_preds) or
    //   - the list of non-backedges (non_back_preds)
    fn identify_edges(&mut self, size: usize) {
        for w in 0..size {
            self.header[w] = 0;
            self.type_[w] = BlockType::NonHeader;

            match self.nodes[NodeId::from_index(w)].bb {
                None => self.type_[w] = BlockType::Dead,
                Some(node_w) => self.process_edges(node_w, w as i32),
            }
        }
    }

    fn process_edges(&mut self, node_w: BlockId, w: i32) {
        let cfg = self.cfg;
        let block = &cfg.blocks[node_w];
        if block.get_num_pred() > 0 {
            block.in_edges.for_each(|&node_v| {
                let v = self.number.at(&cfg.blocks[node_v]).unwrap();
                if v != UNVISITED {
                    if self.is_ancestor(w, v) {
                        self.back_preds.at_mut(w as usize).unwrap().append(v);
                    } else {
                        self.non_back_preds.at_mut(w as usize).unwrap().add(v);
                    }
                }
            });
        }
    }

    // Find loops and build loop forest using Havlak's algorithm, which
    // is derived from Tarjan. Variable names and step numbering has
    // been chosen to be identical to the nomenclature in Havlak's
    // paper (which, in turn, is similar to the one used by Tarjan).
    fn find_loops(&mut self) {
        let Some(start_node) = self.cfg.start_node else {
            return;
        };

        let size = self.cfg.get_num_nodes();

        self.non_back_preds.remove_all();
        self.back_preds.remove_all();
        self.number.remove_all();
        if size > self.max_size {
            self.header = vec![0; size].into_boxed_slice();
            self.type_ = vec![BlockType::NonHeader; size].into_boxed_slice();
            self.last = vec![0; size].into_boxed_slice();
            self.max_size = size;
        }
        self.nodes = Arena::with_capacity(size);

        for i in 0..size {
            self.non_back_preds.append(Set::new());
            self.back_preds.append(Vector::new());
            self.nodes.alloc(UnionFindNode {
                parent: NodeId::from_index(i),
                bb: None,
                dfs_number: 0,
                loop_: None,
            });
        }

        self.init_all_nodes(start_node);
        self.identify_edges(size);

        // Start node is root of all other loops.
        self.header[0] = 0;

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
        for w in (0..size).rev() {
            // this is 'P' in Havlak's paper
            let mut node_pool = Vector::new();

            if let Some(node_w) = self.nodes[NodeId::from_index(w)].bb {
                self.step_d(w as i32, &mut node_pool);

                // Copy node_pool to work_list.
                let mut work_list = Vector::new();
                node_pool.for_each(|&niter| work_list.append(niter));

                if node_pool.size() != 0 {
                    self.type_[w] = BlockType::Reducible;
                }

                // work the list...
                while let Some(x) = work_list.remove_first() {
                    // Step e:
                    //
                    // Step e represents the main difference from Tarjan's method.
                    // Chasing upwards from the sources of a node w's backedges. If
                    // there is a node y' that is not a descendant of w, w is marked
                    // the header of an irreducible loop, there is another entry
                    // into this loop that avoids w.

                    // The algorithm has degenerated. Break and
                    // return in this case.
                    let x_dfs = self.nodes[x].dfs_number as usize;
                    let non_back_size = self.non_back_preds.at(x_dfs).unwrap().size();
                    if non_back_size > MAXNONBACKPREDS {
                        return;
                    }
                    self.step_e_process_non_back_preds(
                        w as i32,
                        &mut node_pool,
                        &mut work_list,
                        x_dfs,
                    );
                }

                // Collapse/Unionize nodes in a SCC to a single node
                // For every SCC found, create a loop descriptor and link it in.
                if node_pool.size() > 0 || self.type_[w] == BlockType::SelfLoop {
                    let new_loop = self
                        .lsg
                        .create_new_loop(node_w, self.type_[w] != BlockType::Irreducible);
                    self.set_loop_attributes(w as i32, &node_pool, new_loop);
                }
            }
        }
    }

    fn step_e_process_non_back_preds(
        &mut self,
        w: i32,
        node_pool: &mut Vector<NodeId>,
        work_list: &mut Vector<NodeId>,
        x_dfs: usize,
    ) {
        let mut i = 0;
        while let Some(&iter) = self.non_back_preds.at(x_dfs).unwrap().at(i) {
            i += 1;
            let ydash = find_set(&mut self.nodes, node_id(iter));
            let ydash_dfs = self.nodes[ydash].dfs_number;

            if !self.is_ancestor(w, ydash_dfs) {
                self.type_[w as usize] = BlockType::Irreducible;
                self.non_back_preds
                    .at_mut(w as usize)
                    .unwrap()
                    .add(ydash_dfs);
            } else if ydash_dfs != w && !node_pool.has_some(|&e| e == ydash) {
                work_list.append(ydash);
                node_pool.append(ydash);
            }
        }
    }

    fn set_loop_attributes(&mut self, w: i32, node_pool: &Vector<NodeId>, new_loop: LoopId) {
        // At this point, one can set attributes to the loop, such as:
        //
        // the bottom node:
        //    iter  = back_preds[w].begin();
        //    loop bottom is: nodes[iter].node);
        //
        // the number of backedges:
        //    back_preds[w].size()
        //
        // whether this loop is reducible:
        //    type[w] != BlockType::Irreducible
        self.nodes[node_id(w)].loop_ = Some(new_loop);

        node_pool.for_each(|&id| {
            // Add nodes to loop descriptor.
            let node = &mut self.nodes[id];
            self.header[node.dfs_number as usize] = w;
            node.parent = node_id(w);

            // Nested loops are not added, but linked together.
            if let Some(nested) = node.loop_ {
                self.lsg.set_parent(nested, new_loop);
            } else if let Some(bb) = node.bb {
                self.lsg.arena[new_loop].basic_blocks.add(bb);
            }
        });
    }

    fn step_d(&mut self, w: i32, node_pool: &mut Vector<NodeId>) {
        self.back_preds.at(w as usize).unwrap().for_each(|&v| {
            if v != w {
                node_pool.append(find_set(&mut self.nodes, node_id(v)));
            } else {
                self.type_[w as usize] = BlockType::SelfLoop;
            }
        });
    }
}

struct LoopTesterApp {
    cfg: ControlFlowGraph,
    lsg: LoopStructureGraph,
}

impl LoopTesterApp {
    fn new() -> Self {
        let mut cfg = ControlFlowGraph::new();
        cfg.create_node(0);
        LoopTesterApp {
            cfg,
            lsg: LoopStructureGraph::new(),
        }
    }

    // Create 4 basic blocks, corresponding to and if/then/else clause
    // with a CFG that looks like a diamond
    fn build_diamond(&mut self, start: u32) -> u32 {
        let bb0 = start;
        self.cfg.create_edge(bb0, bb0 + 1);
        self.cfg.create_edge(bb0, bb0 + 2);
        self.cfg.create_edge(bb0 + 1, bb0 + 3);
        self.cfg.create_edge(bb0 + 2, bb0 + 3);

        bb0 + 3
    }

    // Connect two existing nodes
    fn build_connect(&mut self, start: u32, end: u32) {
        self.cfg.create_edge(start, end);
    }

    // Form a straight connected sequence of n basic blocks
    fn build_straight(&mut self, start: u32, n: u32) -> u32 {
        for i in 0..n {
            self.build_connect(start + i, start + i + 1);
        }
        start + n
    }

    // Construct a simple loop with two diamonds in it
    fn build_base_loop(&mut self, from: u32) -> u32 {
        let header = self.build_straight(from, 1);
        let diamond1 = self.build_diamond(header);
        let d11 = self.build_straight(diamond1, 1);
        let diamond2 = self.build_diamond(d11);

        let footer = self.build_straight(diamond2, 1);
        self.build_connect(diamond2, d11);
        self.build_connect(diamond1, header);

        self.build_connect(footer, from);
        self.build_straight(footer, 1)
    }

    fn main(
        &mut self,
        num_dummy_loops: i32,
        find_loop_iterations: i32,
        par_loops: i32,
        ppar_loops: i32,
        pppar_loops: i32,
    ) -> [usize; 2] {
        self.construct_simple_cfg();
        self.add_dummy_loops(num_dummy_loops);
        self.construct_cfg(par_loops, ppar_loops, pppar_loops);

        // Performing Loop Recognition, 1 Iteration, then find_loop_iterations
        Self::find_loops(&self.cfg, &mut self.lsg);
        for _ in 0..find_loop_iterations {
            Self::find_loops(&self.cfg, &mut LoopStructureGraph::new());
        }

        self.lsg.calculate_nesting_level();
        [self.lsg.get_num_loops(), self.cfg.get_num_nodes()]
    }

    fn construct_cfg(&mut self, par_loops: i32, ppar_loops: i32, pppar_loops: i32) {
        let mut n = 2;

        for _ in 0..par_loops {
            self.cfg.create_node(n + 1);
            self.build_connect(2, n + 1);
            n += 1;

            for _ in 0..ppar_loops {
                let top = n;
                n = self.build_straight(n, 1);
                for _ in 0..pppar_loops {
                    n = self.build_base_loop(n);
                }
                let bottom = self.build_straight(n, 1);
                self.build_connect(n, top);
                n = bottom;
            }
            self.build_connect(n, 1);
        }
    }

    fn add_dummy_loops(&mut self, num_dummy_loops: i32) {
        for _ in 0..num_dummy_loops {
            Self::find_loops(&self.cfg, &mut self.lsg);
        }
    }

    fn find_loops(cfg: &ControlFlowGraph, loop_structure: &mut LoopStructureGraph) {
        HavlakLoopFinder::new(cfg, loop_structure).find_loops();
    }

    fn construct_simple_cfg(&mut self) {
        self.cfg.create_node(0);
        self.build_base_loop(0);
        self.cfg.create_node(1);
        self.cfg.create_edge(0, 2);
    }
}

fn verify(result: [usize; 2], inner_iterations: i32) -> bool {
    let expected = match inner_iterations {
        15000 => [46602, 5213],
        1500 => [6102, 5213],
        150 => [2052, 5213],
        15 => [1647, 5213],
        1 => [1605, 5213],
        _ => {
            eprintln!("No verification result for {inner_iterations} found");
            eprintln!("Result is: {}, {}", result[0], result[1]);
            return false;
        }
    };
    result == expected
}

pub struct Havlak;

impl Benchmark for Havlak {
    type Output = [usize; 2];

    fn inner_benchmark_loop(&mut self, inner_iterations: i32) -> bool {
        let result = LoopTesterApp::new().main(inner_iterations, 50, 10 /* was 100 */, 10, 5);
        verify(result, inner_iterations)
    }
}
