package main

import (
	"fmt"
	"math"
)

type BasicBlock struct {
	name     int
	inEdges  *Vector[*BasicBlock]
	outEdges *Vector[*BasicBlock]
}

func newBasicBlock(name int) *BasicBlock {
	return &BasicBlock{name, newVectorSize[*BasicBlock](2), newVectorSize[*BasicBlock](2)}
}

func (b *BasicBlock) getNumPred() int            { return b.inEdges.size() }
func (b *BasicBlock) addOutEdge(to *BasicBlock)  { b.outEdges.append(to) }
func (b *BasicBlock) addInEdge(from *BasicBlock) { b.inEdges.append(from) }
func (b *BasicBlock) customHash() int            { return b.name }

type BasicBlockEdge struct {
	from *BasicBlock
	to   *BasicBlock
}

func newBasicBlockEdge(cfg *ControlFlowGraph, fromName, toName int) *BasicBlockEdge {
	e := &BasicBlockEdge{}
	e.from = cfg.createNode(fromName)
	e.to = cfg.createNode(toName)

	e.from.addOutEdge(e.to)
	e.to.addInEdge(e.from)

	cfg.addEdge(e)
	return e
}

type ControlFlowGraph struct {
	startNode     *BasicBlock
	basicBlockMap *Vector[*BasicBlock]
	edgeList      *Vector[*BasicBlockEdge]
}

func newControlFlowGraph() *ControlFlowGraph {
	return &ControlFlowGraph{
		basicBlockMap: newVector[*BasicBlock](),
		edgeList:      newVector[*BasicBlockEdge](),
	}
}

func (g *ControlFlowGraph) createNode(name int) *BasicBlock {
	var node *BasicBlock
	if g.basicBlockMap.at(name) != nil {
		node = g.basicBlockMap.at(name)
	} else {
		node = newBasicBlock(name)
		g.basicBlockMap.atPut(name, node)
	}

	if g.getNumNodes() == 1 {
		g.startNode = node
	}
	return node
}

func (g *ControlFlowGraph) addEdge(edge *BasicBlockEdge) {
	g.edgeList.append(edge)
}

func (g *ControlFlowGraph) getNumNodes() int {
	return g.basicBlockMap.size()
}

type SimpleLoop struct {
	isReducible  bool
	parent       *SimpleLoop
	isRoot       bool
	nestingLevel int
	depthLevel   int
	counter      int
	basicBlocks  *IdentitySet[*BasicBlock]
	children     *IdentitySet[*SimpleLoop]
	header       *BasicBlock
}

func newSimpleLoop(bb *BasicBlock, isReducible bool) *SimpleLoop {
	l := &SimpleLoop{
		isReducible: isReducible,
		basicBlocks: newIdentitySet[*BasicBlock](),
		children:    newIdentitySet[*SimpleLoop](),
	}
	if bb != nil {
		l.basicBlocks.add(bb)
	}
	l.header = bb
	return l
}

func (l *SimpleLoop) addNode(bb *BasicBlock) {
	l.basicBlocks.add(bb)
}

func (l *SimpleLoop) addChildLoop(loop *SimpleLoop) {
	l.children.add(loop)
}

func (l *SimpleLoop) setParent(parent *SimpleLoop) {
	l.parent = parent
	l.parent.addChildLoop(l)
}

func (l *SimpleLoop) setNestingLevel(level int) {
	l.nestingLevel = level
	if level == 0 {
		l.isRoot = true
	}
}

type LoopStructureGraph struct {
	loopCounter int
	loops       *Vector[*SimpleLoop]
	root        *SimpleLoop
}

func newLoopStructureGraph() *LoopStructureGraph {
	g := &LoopStructureGraph{
		loops: newVector[*SimpleLoop](),
		root:  newSimpleLoop(nil, true),
	}
	g.root.setNestingLevel(0)
	g.root.counter = g.loopCounter
	g.loopCounter++
	g.loops.append(g.root)
	return g
}

func (g *LoopStructureGraph) createNewLoop(bb *BasicBlock, isReducible bool) *SimpleLoop {
	loop := newSimpleLoop(bb, isReducible)
	loop.counter = g.loopCounter
	g.loopCounter++
	g.loops.append(loop)
	return loop
}

func (g *LoopStructureGraph) calculateNestingLevel() {
	// link up all 1st level loops to artificial root node.
	g.loops.forEach(func(liter *SimpleLoop) {
		if !liter.isRoot {
			if liter.parent == nil {
				liter.setParent(g.root)
			}
		}
	})

	// recursively traverse the tree and assign levels.
	g.calculateNestingLevelRec(g.root, 0)
}

func (g *LoopStructureGraph) calculateNestingLevelRec(loop *SimpleLoop, depth int) {
	loop.depthLevel = depth
	loop.children.forEach(func(liter *SimpleLoop) {
		g.calculateNestingLevelRec(liter, depth+1)

		loop.setNestingLevel(max(loop.nestingLevel, 1+liter.nestingLevel))
	})
}

func (g *LoopStructureGraph) getNumLoops() int {
	return g.loops.size()
}

type UnionFindNode struct {
	parent    *UnionFindNode
	bb        *BasicBlock
	loop      *SimpleLoop
	dfsNumber int
}

func (n *UnionFindNode) initNode(bb *BasicBlock, dfsNumber int) {
	n.parent = n
	n.bb = bb
	n.dfsNumber = dfsNumber
	n.loop = nil
}

// Union/Find Algorithm - The find routine.
//
// Implemented with Path Compression (inner loops are only
// visited and collapsed once, however, deep nests would still
// result in significant traversals).
func (n *UnionFindNode) findSet() *UnionFindNode {
	nodeList := newVector[*UnionFindNode]()
	node := n

	for node != node.parent {
		if node.parent != node.parent.parent {
			nodeList.append(node)
		}
		node = node.parent
	}

	// Path Compression, all nodes' parents point to the 1st level parent.
	nodeList.forEach(func(iter *UnionFindNode) { iter.union(n.parent) })
	return node
}

// Union/Find Algorithm - The union routine.
//
// Trivial. Assigning parent pointer is enough,
// we rely on path compression.
func (n *UnionFindNode) union(basicBlock *UnionFindNode) {
	n.parent = basicBlock
}

// BasicBlockClass classifies basic blocks and loops.
type BasicBlockClass uint8

const (
	bbNonHeader   BasicBlockClass = iota // a regular BB
	bbReducible                          // reducible loop
	bbSelf                               // single BB loop
	bbIrreducible                        // irreducible loop
	bbDead                               // a dead BB
)

const (
	unvisited       = math.MaxInt32 // Marker for uninitialized nodes.
	maxNonBackPreds = 32 * 1024     // Safeguard against pathological algorithm behavior.
)

type HavlakLoopFinder struct {
	cfg *ControlFlowGraph
	lsg *LoopStructureGraph

	nonBackPreds *Vector[*Set[int]]
	backPreds    *Vector[*Vector[int]]
	number       *IdentityDictionary[*BasicBlock, int]
	maxSize      int

	header []int
	type_  []BasicBlockClass
	last   []int
	nodes  []*UnionFindNode
}

func newHavlakLoopFinder(cfg *ControlFlowGraph, lsg *LoopStructureGraph) *HavlakLoopFinder {
	return &HavlakLoopFinder{
		cfg:          cfg,
		lsg:          lsg,
		nonBackPreds: newVector[*Set[int]](),
		backPreds:    newVector[*Vector[int]](),
		number:       newIdentityDictionary[*BasicBlock, int](),
	}
}

// As described in the paper, determine whether a node 'w' is a
// "true" ancestor for node 'v'.
//
// Dominance can be tested quickly using a pre-order trick
// for depth-first spanning trees. This is why DFS is the first
// thing we run below.
func (f *HavlakLoopFinder) isAncestor(w, v int) bool {
	return w <= v && v <= f.last[w]
}

// Simple depth first traversal along out edges with node numbering.
func (f *HavlakLoopFinder) doDFS(currentNode *BasicBlock, current int) int {
	f.nodes[current].initNode(currentNode, current)
	f.number.atPut(currentNode, current)

	lastId := current
	outerBlocks := currentNode.outEdges

	for i := 0; i < outerBlocks.size(); i++ {
		target := outerBlocks.at(i)
		if f.number.at(target) == unvisited {
			lastId = f.doDFS(target, lastId+1)
		}
	}

	f.last[current] = lastId
	return lastId
}

func (f *HavlakLoopFinder) initAllNodes() {
	// Step a:
	//   - initialize all nodes as unvisited.
	//   - depth-first traversal and numbering.
	//   - unreached BB's are marked as dead.
	f.cfg.basicBlockMap.forEach(func(bb *BasicBlock) {
		f.number.atPut(bb, unvisited)
	})

	f.doDFS(f.cfg.startNode, 0)
}

func (f *HavlakLoopFinder) identifyEdges(size int) {
	// Step b:
	//   - iterate over all nodes.
	//
	//   A backedge comes from a descendant in the DFS tree, and non-backedges
	//   from non-descendants (following Tarjan).
	//
	//   - check incoming edges 'v' and add them to either
	//     - the list of backedges (backPreds) or
	//     - the list of non-backedges (nonBackPreds)
	for w := 0; w < size; w++ {
		f.header[w] = 0
		f.type_[w] = bbNonHeader

		nodeW := f.nodes[w].bb
		if nodeW == nil {
			f.type_[w] = bbDead
		} else {
			f.processEdges(nodeW, w)
		}
	}
}

func (f *HavlakLoopFinder) processEdges(nodeW *BasicBlock, w int) {
	if nodeW.getNumPred() > 0 {
		nodeW.inEdges.forEach(func(nodeV *BasicBlock) {
			v := f.number.at(nodeV)
			if v != unvisited {
				if f.isAncestor(w, v) {
					f.backPreds.at(w).append(v)
				} else {
					f.nonBackPreds.at(w).add(v)
				}
			}
		})
	}
}

// Find loops and build loop forest using Havlak's algorithm, which
// is derived from Tarjan. Variable names and step numbering has
// been chosen to be identical to the nomenclature in Havlak's
// paper (which, in turn, is similar to the one used by Tarjan).
func (f *HavlakLoopFinder) findLoops() {
	if f.cfg.startNode == nil {
		return
	}

	size := f.cfg.getNumNodes()

	f.nonBackPreds.removeAll()
	f.backPreds.removeAll()
	f.number.removeAll()
	if size > f.maxSize {
		f.header = make([]int, size)
		f.type_ = make([]BasicBlockClass, size)
		f.last = make([]int, size)
		f.nodes = make([]*UnionFindNode, size)
		f.maxSize = size
	}

	for i := 0; i < size; i++ {
		f.nonBackPreds.append(newSet[int]())
		f.backPreds.append(newVector[int]())
		f.nodes[i] = &UnionFindNode{}
	}

	f.initAllNodes()
	f.identifyEdges(size)

	// Start node is root of all other loops.
	f.header[0] = 0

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
	for w := size - 1; w >= 0; w-- {
		// this is 'P' in Havlak's paper
		nodePool := newVector[*UnionFindNode]()

		nodeW := f.nodes[w].bb
		if nodeW != nil {
			f.stepD(w, nodePool)

			// Copy nodePool to workList.
			workList := newVector[*UnionFindNode]()
			nodePool.forEach(func(niter *UnionFindNode) { workList.append(niter) })

			if nodePool.size() != 0 {
				f.type_[w] = bbReducible
			}

			// work the list...
			for !workList.isEmpty() {
				x := workList.removeFirst()

				// Step e:
				//
				// Step e represents the main difference from Tarjan's method.
				// Chasing upwards from the sources of a node w's backedges. If
				// there is a node y' that is not a descendant of w, w is marked
				// the header of an irreducible loop, there is another entry
				// into this loop that avoids w.

				// The algorithm has degenerated. Break and
				// return in this case.
				nonBackSize := f.nonBackPreds.at(x.dfsNumber).size()
				if nonBackSize > maxNonBackPreds {
					return
				}
				f.stepEProcessNonBackPreds(w, nodePool, workList, x)
			}

			// Collapse/Unionize nodes in a SCC to a single node
			// For every SCC found, create a loop descriptor and link it in.
			if nodePool.size() > 0 || f.type_[w] == bbSelf {
				loop := f.lsg.createNewLoop(nodeW, f.type_[w] != bbIrreducible)
				f.setLoopAttributes(w, nodePool, loop)
			}
		}
	}
}

func (f *HavlakLoopFinder) stepEProcessNonBackPreds(w int, nodePool, workList *Vector[*UnionFindNode], x *UnionFindNode) {
	f.nonBackPreds.at(x.dfsNumber).forEach(func(iter int) {
		y := f.nodes[iter]
		ydash := y.findSet()

		if !f.isAncestor(w, ydash.dfsNumber) {
			f.type_[w] = bbIrreducible
			f.nonBackPreds.at(w).add(ydash.dfsNumber)
		} else if ydash.dfsNumber != w {
			if !nodePool.hasSome(func(e *UnionFindNode) bool { return e == ydash }) {
				workList.append(ydash)
				nodePool.append(ydash)
			}
		}
	})
}

func (f *HavlakLoopFinder) setLoopAttributes(w int, nodePool *Vector[*UnionFindNode], loop *SimpleLoop) {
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
	f.nodes[w].loop = loop

	nodePool.forEach(func(node *UnionFindNode) {
		// Add nodes to loop descriptor.
		f.header[node.dfsNumber] = w
		node.union(f.nodes[w])

		// Nested loops are not added, but linked together.
		if node.loop != nil {
			node.loop.setParent(loop)
		} else {
			loop.addNode(node.bb)
		}
	})
}

func (f *HavlakLoopFinder) stepD(w int, nodePool *Vector[*UnionFindNode]) {
	f.backPreds.at(w).forEach(func(v int) {
		if v != w {
			nodePool.append(f.nodes[v].findSet())
		} else {
			f.type_[w] = bbSelf
		}
	})
}

type LoopTesterApp struct {
	cfg *ControlFlowGraph
	lsg *LoopStructureGraph
}

func newLoopTesterApp() *LoopTesterApp {
	a := &LoopTesterApp{newControlFlowGraph(), newLoopStructureGraph()}
	a.cfg.createNode(0)
	return a
}

// Create 4 basic blocks, corresponding to and if/then/else clause
// with a CFG that looks like a diamond
func (a *LoopTesterApp) buildDiamond(start int) int {
	bb0 := start
	newBasicBlockEdge(a.cfg, bb0, bb0+1)
	newBasicBlockEdge(a.cfg, bb0, bb0+2)
	newBasicBlockEdge(a.cfg, bb0+1, bb0+3)
	newBasicBlockEdge(a.cfg, bb0+2, bb0+3)

	return bb0 + 3
}

// Connect two existing nodes
func (a *LoopTesterApp) buildConnect(start, end int) {
	newBasicBlockEdge(a.cfg, start, end)
}

// Form a straight connected sequence of n basic blocks
func (a *LoopTesterApp) buildStraight(start, n int) int {
	for i := 0; i < n; i++ {
		a.buildConnect(start+i, start+i+1)
	}
	return start + n
}

// Construct a simple loop with two diamonds in it
func (a *LoopTesterApp) buildBaseLoop(from int) int {
	header := a.buildStraight(from, 1)
	diamond1 := a.buildDiamond(header)
	d11 := a.buildStraight(diamond1, 1)
	diamond2 := a.buildDiamond(d11)

	footer := a.buildStraight(diamond2, 1)
	a.buildConnect(diamond2, d11)
	a.buildConnect(diamond1, header)

	a.buildConnect(footer, from)
	footer = a.buildStraight(footer, 1)
	return footer
}

func (a *LoopTesterApp) main(numDummyLoops, findLoopIterations, parLoops, pparLoops, ppparLoops int) []int {
	a.constructSimpleCFG()
	a.addDummyLoops(numDummyLoops)
	a.constructCFG(parLoops, pparLoops, ppparLoops)

	// Performing Loop Recognition, 1 Iteration, then findLoopIteration
	a.findLoops(a.lsg)
	for i := 0; i < findLoopIterations; i++ {
		a.findLoops(newLoopStructureGraph())
	}

	a.lsg.calculateNestingLevel()
	return []int{a.lsg.getNumLoops(), a.cfg.getNumNodes()}
}

func (a *LoopTesterApp) constructCFG(parLoops, pparLoops, ppparLoops int) {
	n := 2

	for parlooptrees := 0; parlooptrees < parLoops; parlooptrees++ {
		a.cfg.createNode(n + 1)
		a.buildConnect(2, n+1)
		n++

		for i := 0; i < pparLoops; i++ {
			top := n
			n = a.buildStraight(n, 1)
			for j := 0; j < ppparLoops; j++ {
				n = a.buildBaseLoop(n)
			}
			bottom := a.buildStraight(n, 1)
			a.buildConnect(n, top)
			n = bottom
		}
		a.buildConnect(n, 1)
	}
}

func (a *LoopTesterApp) addDummyLoops(numDummyLoops int) {
	for dummyloop := 0; dummyloop < numDummyLoops; dummyloop++ {
		a.findLoops(a.lsg)
	}
}

func (a *LoopTesterApp) findLoops(loopStructure *LoopStructureGraph) {
	finder := newHavlakLoopFinder(a.cfg, loopStructure)
	finder.findLoops()
}

func (a *LoopTesterApp) constructSimpleCFG() {
	a.cfg.createNode(0)
	a.buildBaseLoop(0)
	a.cfg.createNode(1)
	newBasicBlockEdge(a.cfg, 0, 2)
}

type Havlak struct{}

func (h *Havlak) innerBenchmarkLoop(innerIterations int) bool {
	return h.verifyResult(
		newLoopTesterApp().main(innerIterations, 50, 10 /* was 100 */, 10, 5),
		innerIterations)
}

func (*Havlak) verifyResult(result []int, innerIterations int) bool {
	switch innerIterations {
	case 15000:
		return result[0] == 46602 && result[1] == 5213
	case 1500:
		return result[0] == 6102 && result[1] == 5213
	case 150:
		return result[0] == 2052 && result[1] == 5213
	case 15:
		return result[0] == 1647 && result[1] == 5213
	case 1:
		return result[0] == 1605 && result[1] == 5213
	}

	fmt.Printf("No verification result for %d found\n", innerIterations)
	fmt.Printf("Result is %d, %d\n", result[0], result[1])
	return false
}
