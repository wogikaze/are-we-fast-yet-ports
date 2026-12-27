const std = @import("std");
const Allocator = std.mem.Allocator;
const mem = @import("mem.zig");
const som = @import("som.zig");
const Vector = som.Vector;
const Set = som.Set;
const IdentitySet = som.IdentitySet;
const IdentityDictionary = som.IdentityDictionary;

const BasicBlock = struct {
    name: u32,
    in_edges: Vector(*BasicBlock),
    out_edges: Vector(*BasicBlock),

    fn create(gpa: Allocator, name: u32) *BasicBlock {
        return mem.new(gpa, BasicBlock{
            .name = name,
            .in_edges = .init(gpa, 2),
            .out_edges = .init(gpa, 2),
        });
    }

    fn getNumPred(self: *const BasicBlock) usize {
        return self.in_edges.size();
    }

    fn addOutEdge(self: *BasicBlock, gpa: Allocator, to: *BasicBlock) void {
        self.out_edges.append(gpa, to);
    }

    fn addInEdge(self: *BasicBlock, gpa: Allocator, from: *BasicBlock) void {
        self.in_edges.append(gpa, from);
    }

    pub fn customHash(self: *const BasicBlock) u32 {
        return self.name;
    }
};

const BasicBlockEdge = struct {
    from: *BasicBlock,
    to: *BasicBlock,

    fn create(cfg: *ControlFlowGraph, from_name: u32, to_name: u32) void {
        const from = cfg.createNode(from_name);
        const to = cfg.createNode(to_name);
        const self = mem.new(cfg.gpa, BasicBlockEdge{ .from = from, .to = to });

        from.addOutEdge(cfg.gpa, to);
        to.addInEdge(cfg.gpa, from);

        cfg.addEdge(self);
    }
};

const ControlFlowGraph = struct {
    gpa: Allocator,
    start_node: ?*BasicBlock = null,
    basic_block_map: Vector(*BasicBlock) = .empty,
    edge_list: Vector(*BasicBlockEdge) = .empty,

    fn createNode(self: *ControlFlowGraph, name: u32) *BasicBlock {
        const node = self.basic_block_map.at(name) orelse node: {
            const node: *BasicBlock = .create(self.gpa, name);
            self.basic_block_map.atPut(self.gpa, name, node);
            break :node node;
        };

        if (self.getNumNodes() == 1) self.start_node = node;
        return node;
    }

    fn addEdge(self: *ControlFlowGraph, edge: *BasicBlockEdge) void {
        self.edge_list.append(self.gpa, edge);
    }

    fn getNumNodes(self: *const ControlFlowGraph) usize {
        return self.basic_block_map.size();
    }
};

const SimpleLoop = struct {
    is_reducible: bool,
    parent: ?*SimpleLoop = null,
    is_root: bool = false,
    nesting_level: i32 = 0,
    depth_level: i32 = 0,
    counter: i32 = 0,
    basic_blocks: IdentitySet(*BasicBlock),
    children: IdentitySet(*SimpleLoop),
    header: ?*BasicBlock,

    fn create(gpa: Allocator, bb: ?*BasicBlock, is_reducible: bool) *SimpleLoop {
        const self = mem.new(gpa, SimpleLoop{
            .is_reducible = is_reducible,
            .basic_blocks = .init(gpa),
            .children = .init(gpa),
            .header = bb,
        });
        if (bb) |b| self.basic_blocks.add(gpa, b);
        return self;
    }

    fn addNode(self: *SimpleLoop, gpa: Allocator, bb: *BasicBlock) void {
        self.basic_blocks.add(gpa, bb);
    }

    fn addChildLoop(self: *SimpleLoop, gpa: Allocator, loop: *SimpleLoop) void {
        self.children.add(gpa, loop);
    }

    fn setParent(self: *SimpleLoop, gpa: Allocator, parent: *SimpleLoop) void {
        self.parent = parent;
        parent.addChildLoop(gpa, self);
    }

    fn setNestingLevel(self: *SimpleLoop, level: i32) void {
        self.nesting_level = level;
        if (level == 0) self.is_root = true;
    }
};

const LoopStructureGraph = struct {
    /// Owns the loops of this graph.
    gpa: Allocator,
    loop_counter: i32 = 0,
    loops: Vector(*SimpleLoop) = .empty,
    root: *SimpleLoop,

    fn create(gpa: Allocator) *LoopStructureGraph {
        const self = mem.new(gpa, LoopStructureGraph{
            .gpa = gpa,
            .root = .create(gpa, null, true),
        });
        self.root.setNestingLevel(0);
        self.root.counter = self.loop_counter;
        self.loop_counter += 1;
        self.loops.append(gpa, self.root);
        return self;
    }

    fn createNewLoop(self: *LoopStructureGraph, bb: *BasicBlock, is_reducible: bool) *SimpleLoop {
        const loop: *SimpleLoop = .create(self.gpa, bb, is_reducible);
        loop.counter = self.loop_counter;
        self.loop_counter += 1;
        self.loops.append(self.gpa, loop);
        return loop;
    }

    fn calculateNestingLevel(self: *LoopStructureGraph) void {
        // link up all 1st level loops to artificial root node.
        var it = self.loops.iterator();
        while (it.next()) |liter| {
            if (!liter.is_root and liter.parent == null) liter.setParent(self.gpa, self.root);
        }

        // recursively traverse the tree and assign levels.
        calculateNestingLevelRec(self.root, 0);
    }

    fn calculateNestingLevelRec(loop: *SimpleLoop, depth: i32) void {
        loop.depth_level = depth;
        var it = loop.children.iterator();
        while (it.next()) |liter| {
            calculateNestingLevelRec(liter, depth + 1);
            loop.setNestingLevel(@max(loop.nesting_level, 1 + liter.nesting_level));
        }
    }

    fn getNumLoops(self: *const LoopStructureGraph) usize {
        return self.loops.size();
    }
};

const UnionFindNode = struct {
    parent: *UnionFindNode = undefined,
    bb: ?*BasicBlock = null,
    dfs_number: usize = 0,
    loop: ?*SimpleLoop = null,

    // Initialize this node.
    fn initNode(self: *UnionFindNode, bb: *BasicBlock, dfs_number: usize) void {
        self.parent = self;
        self.bb = bb;
        self.dfs_number = dfs_number;
        self.loop = null;
    }

    // Union/Find Algorithm - The find routine.
    //
    // Implemented with Path Compression (inner loops are only
    // visited and collapsed once, however, deep nests would still
    // result in significant traversals).
    //
    fn findSet(self: *UnionFindNode, gpa: Allocator) *UnionFindNode {
        var node_list: Vector(*UnionFindNode) = .empty;
        var node = self;

        while (node != node.parent) {
            if (node.parent != node.parent.parent) node_list.append(gpa, node);
            node = node.parent;
        }

        // Path Compression, all nodes' parents point to the 1st level parent.
        var it = node_list.iterator();
        while (it.next()) |iter| iter.union_(self.parent);
        return node;
    }

    // Union/Find Algorithm - The union routine.
    //
    // Trivial. Assigning parent pointer is enough,
    // we rely on path compression.
    //
    fn union_(self: *UnionFindNode, basic_block: *UnionFindNode) void {
        self.parent = basic_block;
    }
};

const BasicBlockClass = enum {
    top, // uninitialized
    nonheader, // a regular BB
    reducible, // reducible loop
    self, // single BB loop
    irreducible, // irreducible loop
    dead, // a dead BB
};

const unvisited: usize = 2147483647; // Marker for uninitialized nodes.
const max_non_back_preds = 32 * 1024; // Safeguard against pathological algorithm behavior.

const HavlakLoopFinder = struct {
    /// Holds everything that lives as long as this finder.
    gpa: Allocator,
    cfg: *ControlFlowGraph,
    lsg: *LoopStructureGraph,

    non_back_preds: Vector(*Set(usize)) = .empty,
    back_preds: Vector(*Vector(usize)) = .empty,
    number: IdentityDictionary(BasicBlock, usize),
    max_size: usize = 0,

    header: []usize = &.{},
    type: []BasicBlockClass = &.{},
    last: []usize = &.{},
    nodes: []*UnionFindNode = &.{},

    fn create(gpa: Allocator, cfg: *ControlFlowGraph, lsg: *LoopStructureGraph) *HavlakLoopFinder {
        return mem.new(gpa, HavlakLoopFinder{
            .gpa = gpa,
            .cfg = cfg,
            .lsg = lsg,
            .number = .init(gpa),
        });
    }

    // As described in the paper, determine whether a node 'w' is a
    // "true" ancestor for node 'v'.
    //
    // Dominance can be tested quickly using a pre-order trick
    // for depth-first spanning trees. This is why DFS is the first
    // thing we run below.
    fn isAncestor(self: *const HavlakLoopFinder, w: usize, v: usize) bool {
        return w <= v and v <= self.last[w];
    }

    // DFS - Depth-First-Search
    //
    // DESCRIPTION:
    // Simple depth first traversal along out edges with node numbering.
    fn doDFS(self: *HavlakLoopFinder, current_node: *BasicBlock, current: usize) usize {
        self.nodes[current].initNode(current_node, current);
        self.number.atPut(self.gpa, current_node, current);

        var last_id = current;
        const outer_blocks = &current_node.out_edges;

        var i: usize = 0;
        while (i < outer_blocks.size()) : (i += 1) {
            const target = outer_blocks.at(i).?;
            if (self.number.at(target).? == unvisited) {
                last_id = self.doDFS(target, last_id + 1);
            }
        }

        self.last[current] = last_id;
        return last_id;
    }

    fn initAllNodes(self: *HavlakLoopFinder) void {
        // Step a:
        //   - initialize all nodes as unvisited.
        //   - depth-first traversal and numbering.
        //   - unreached BB's are marked as dead.
        var it = self.cfg.basic_block_map.iterator();
        while (it.next()) |bb| self.number.atPut(self.gpa, bb, unvisited);

        _ = self.doDFS(self.cfg.start_node.?, 0);
    }

    fn identifyEdges(self: *HavlakLoopFinder, size: usize) void {
        // Step b:
        //   - iterate over all nodes.
        //
        //   A backedge comes from a descendant in the DFS tree, and non-backedges
        //   from non-descendants (following Tarjan).
        //
        //   - check incoming edges 'v' and add them to either
        //     - the list of backedges (backPreds) or
        //     - the list of non-backedges (nonBackPreds)
        for (0..size) |w| {
            self.header[w] = 0;
            self.type[w] = .nonheader;

            if (self.nodes[w].bb) |node_w| {
                self.processEdges(node_w, w);
            } else {
                self.type[w] = .dead;
            }
        }
    }

    fn processEdges(self: *HavlakLoopFinder, node_w: *BasicBlock, w: usize) void {
        if (node_w.getNumPred() > 0) {
            var it = node_w.in_edges.iterator();
            while (it.next()) |node_v| {
                const v = self.number.at(node_v).?;
                if (v != unvisited) {
                    if (self.isAncestor(w, v)) {
                        self.back_preds.at(w).?.append(self.gpa, v);
                    } else {
                        self.non_back_preds.at(w).?.add(self.gpa, v);
                    }
                }
            }
        }
    }

    // Find loops and build loop forest using Havlak's algorithm, which
    // is derived from Tarjan. Variable names and step numbering has
    // been chosen to be identical to the nomenclature in Havlak's
    // paper (which, in turn, is similar to the one used by Tarjan).
    fn findLoops(self: *HavlakLoopFinder) void {
        if (self.cfg.start_node == null) return;

        const gpa = self.gpa;
        const size = self.cfg.getNumNodes();

        self.non_back_preds.removeAll(gpa);
        self.back_preds.removeAll(gpa);
        self.number.removeAll(gpa);
        if (size > self.max_size) {
            self.header = mem.newArray(gpa, usize, size);
            self.type = mem.newArray(gpa, BasicBlockClass, size);
            self.last = mem.newArray(gpa, usize, size);
            self.nodes = mem.newArray(gpa, *UnionFindNode, size);
            self.max_size = size;
        }

        for (0..size) |i| {
            self.non_back_preds.append(gpa, mem.new(gpa, Set(usize).init(gpa)));
            self.back_preds.append(gpa, mem.new(gpa, Vector(usize).empty));
            self.nodes[i] = mem.new(gpa, UnionFindNode{});
        }

        self.initAllNodes();
        self.identifyEdges(size);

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
        //
        var w = size;
        while (w > 0) {
            w -= 1;
            // this is 'P' in Havlak's paper
            var node_pool: Vector(*UnionFindNode) = .empty;

            const node_w = self.nodes[w].bb orelse continue;
            self.stepD(w, &node_pool);

            // Copy nodePool to workList.
            var work_list: Vector(*UnionFindNode) = .empty;
            var it = node_pool.iterator();
            while (it.next()) |niter| work_list.append(gpa, niter);

            if (node_pool.size() != 0) self.type[w] = .reducible;

            // work the list...
            while (work_list.removeFirst()) |x| {
                // Step e:
                //
                // Step e represents the main difference from Tarjan's method.
                // Chasing upwards from the sources of a node w's backedges. If
                // there is a node y' that is not a descendant of w, w is marked
                // the header of an irreducible loop, there is another entry
                // into this loop that avoids w.

                // The algorithm has degenerated. Break and
                // return in this case.
                const non_back_size = self.non_back_preds.at(x.dfs_number).?.size();
                if (non_back_size > max_non_back_preds) return;
                self.stepEProcessNonBackPreds(w, &node_pool, &work_list, x);
            }

            // Collapse/Unionize nodes in a SCC to a single node
            // For every SCC found, create a loop descriptor and link it in.
            //
            if (node_pool.size() > 0 or self.type[w] == .self) {
                const loop = self.lsg.createNewLoop(node_w, self.type[w] != .irreducible);
                self.setLoopAttributes(w, &node_pool, loop);
            }
        } // Step c
    } // findLoops

    fn stepEProcessNonBackPreds(
        self: *HavlakLoopFinder,
        w: usize,
        node_pool: *Vector(*UnionFindNode),
        work_list: *Vector(*UnionFindNode),
        x: *UnionFindNode,
    ) void {
        var it = self.non_back_preds.at(x.dfs_number).?.iterator();
        while (it.next()) |iter| {
            const y = self.nodes[iter];
            const ydash = y.findSet(self.gpa);

            if (!self.isAncestor(w, ydash.dfs_number)) {
                self.type[w] = .irreducible;
                self.non_back_preds.at(w).?.add(self.gpa, ydash.dfs_number);
            } else if (ydash.dfs_number != w) {
                if (!node_pool.hasSome(ydash, sameNode)) {
                    work_list.append(self.gpa, ydash);
                    node_pool.append(self.gpa, ydash);
                }
            }
        }
    }

    fn sameNode(ydash: *UnionFindNode, e: *UnionFindNode) bool {
        return e == ydash;
    }

    fn setLoopAttributes(
        self: *HavlakLoopFinder,
        w: usize,
        node_pool: *const Vector(*UnionFindNode),
        loop: *SimpleLoop,
    ) void {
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
        //
        self.nodes[w].loop = loop;

        var it = node_pool.iterator();
        while (it.next()) |node| {
            // Add nodes to loop descriptor.
            self.header[node.dfs_number] = w;
            node.union_(self.nodes[w]);

            // Nested loops are not added, but linked together.
            if (node.loop) |inner| {
                inner.setParent(self.lsg.gpa, loop);
            } else {
                loop.addNode(self.lsg.gpa, node.bb.?);
            }
        }
    }

    fn stepD(self: *HavlakLoopFinder, w: usize, node_pool: *Vector(*UnionFindNode)) void {
        var it = self.back_preds.at(w).?.iterator();
        while (it.next()) |v| {
            if (v != w) {
                node_pool.append(self.gpa, self.nodes[v].findSet(self.gpa));
            } else {
                self.type[w] = .self;
            }
        }
    }
};

const LoopTesterApp = struct {
    cfg: *ControlFlowGraph,
    lsg: *LoopStructureGraph,
    /// Reset after each findLoops call.
    scratch: std.heap.ArenaAllocator,

    fn init(gpa: Allocator) LoopTesterApp {
        const self: LoopTesterApp = .{
            .cfg = mem.new(gpa, ControlFlowGraph{ .gpa = gpa }),
            .lsg = .create(gpa),
            .scratch = mem.newArena(),
        };
        _ = self.cfg.createNode(0);
        return self;
    }

    // Create 4 basic blocks, corresponding to and if/then/else clause
    // with a CFG that looks like a diamond
    fn buildDiamond(self: *LoopTesterApp, start: u32) u32 {
        const bb0 = start;
        BasicBlockEdge.create(self.cfg, bb0, bb0 + 1);
        BasicBlockEdge.create(self.cfg, bb0, bb0 + 2);
        BasicBlockEdge.create(self.cfg, bb0 + 1, bb0 + 3);
        BasicBlockEdge.create(self.cfg, bb0 + 2, bb0 + 3);
        return bb0 + 3;
    }

    // Connect two existing nodes
    fn buildConnect(self: *LoopTesterApp, start: u32, end: u32) void {
        BasicBlockEdge.create(self.cfg, start, end);
    }

    // Form a straight connected sequence of n basic blocks
    fn buildStraight(self: *LoopTesterApp, start: u32, n: u32) u32 {
        var i: u32 = 0;
        while (i < n) : (i += 1) self.buildConnect(start + i, start + i + 1);
        return start + n;
    }

    // Construct a simple loop with two diamonds in it
    fn buildBaseLoop(self: *LoopTesterApp, from: u32) u32 {
        const header = self.buildStraight(from, 1);
        const diamond1 = self.buildDiamond(header);
        const d11 = self.buildStraight(diamond1, 1);
        const diamond2 = self.buildDiamond(d11);

        var footer = self.buildStraight(diamond2, 1);
        self.buildConnect(diamond2, d11);
        self.buildConnect(diamond1, header);

        self.buildConnect(footer, from);
        footer = self.buildStraight(footer, 1);
        return footer;
    }

    fn main(
        self: *LoopTesterApp,
        num_dummy_loops: i32,
        find_loop_iterations: i32,
        par_loops: i32,
        ppar_loops: i32,
        pppar_loops: i32,
    ) [2]usize {
        self.constructSimpleCFG();
        self.addDummyLoops(num_dummy_loops);
        self.constructCFG(par_loops, ppar_loops, pppar_loops);

        // Performing Loop Recognition, 1 Iteration, then findLoopIteration
        self.findLoops(self.lsg);
        var i: i32 = 0;
        while (i < find_loop_iterations) : (i += 1) {
            self.findLoops(.create(self.scratch.allocator()));
        }

        self.lsg.calculateNestingLevel();
        return .{ self.lsg.getNumLoops(), self.cfg.getNumNodes() };
    }

    fn constructCFG(self: *LoopTesterApp, par_loops: i32, ppar_loops: i32, pppar_loops: i32) void {
        var n: u32 = 2;

        var parlooptrees: i32 = 0;
        while (parlooptrees < par_loops) : (parlooptrees += 1) {
            _ = self.cfg.createNode(n + 1);
            self.buildConnect(2, n + 1);
            n += 1;

            var i: i32 = 0;
            while (i < ppar_loops) : (i += 1) {
                const top = n;
                n = self.buildStraight(n, 1);
                var j: i32 = 0;
                while (j < pppar_loops) : (j += 1) n = self.buildBaseLoop(n);
                const bottom = self.buildStraight(n, 1);
                self.buildConnect(n, top);
                n = bottom;
            }
            self.buildConnect(n, 1);
        }
    }

    fn addDummyLoops(self: *LoopTesterApp, num_dummy_loops: i32) void {
        var i: i32 = 0;
        while (i < num_dummy_loops) : (i += 1) self.findLoops(self.lsg);
    }

    fn findLoops(self: *LoopTesterApp, loop_structure: *LoopStructureGraph) void {
        const finder: *HavlakLoopFinder =
            .create(self.scratch.allocator(), self.cfg, loop_structure);
        finder.findLoops();
        _ = self.scratch.reset(.retain_capacity);
    }

    fn constructSimpleCFG(self: *LoopTesterApp) void {
        _ = self.cfg.createNode(0);
        _ = self.buildBaseLoop(0);
        _ = self.cfg.createNode(1);
        BasicBlockEdge.create(self.cfg, 0, 2);
    }
};

pub const Havlak = struct {
    pub fn init() Havlak {
        return .{};
    }

    pub fn innerBenchmarkLoop(_: *Havlak, inner_iterations: i32) bool {
        var arena = mem.newArena();
        defer arena.deinit();
        var app: LoopTesterApp = .init(arena.allocator());
        defer app.scratch.deinit();

        return verifyResult(app.main(inner_iterations, 50, 10, 10, 5), inner_iterations);
    }

    fn verifyResult(result: [2]usize, inner_iterations: i32) bool {
        const num_loops: usize = switch (inner_iterations) {
            15000 => 46602,
            1500 => 6102,
            150 => 2052,
            15 => 1647,
            1 => 1605,
            else => {
                std.log.err("No verification result for {d} found", .{inner_iterations});
                std.log.err("Result is: {d}, {d}", .{ result[0], result[1] });
                return false;
            },
        };
        return result[0] == num_loops and result[1] == 5213;
    }
};
