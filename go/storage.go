package main

// Tree is an array of subtrees. A leaf is an array of empty entries.
type Tree []Tree

type Storage struct {
	count   int
	leafSum int
}

func (s *Storage) benchmark() any {
	random := newRandom()
	s.count = 0
	s.leafSum = 0
	s.buildTreeDepth(7, random)
	return s.leafSum
}

func (s *Storage) verifyResult(result any) bool {
	return result.(int) == 22420 && s.count == 5461
}

func (s *Storage) buildTreeDepth(depth int, random *Random) Tree {
	s.count++
	if depth == 1 {
		leaf := make(Tree, random.next()%10+1)
		s.leafSum += len(leaf)
		return leaf
	}
	arr := make(Tree, 4)
	for i := range arr {
		arr[i] = s.buildTreeDepth(depth-1, random)
	}
	return arr
}
