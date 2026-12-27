package main

type Queens struct {
	freeMaxs  []bool
	freeRows  []bool
	freeMins  []bool
	queenRows []int
	count     int
	checksum  int
}

// newFilled is upstream's new Array(size).fill(value).
func newFilled[T any](size int, value T) []T {
	arr := make([]T, size)
	for i := range arr {
		arr[i] = value
	}
	return arr
}

func (q *Queens) benchmark() any {
	q.count = 0
	q.checksum = 0
	result := true
	for i := 0; i < 10; i++ {
		result = result && q.queens()
	}
	return result
}

func (q *Queens) verifyResult(result any) bool {
	return result.(bool) && q.count == 1130 && q.checksum == 20884
}

func (q *Queens) queens() bool {
	q.freeRows = newFilled(8, true)
	q.freeMaxs = newFilled(16, true)
	q.freeMins = newFilled(16, true)
	q.queenRows = newFilled(8, -1)

	result := q.placeQueen(0)
	q.checksum = ((q.checksum*31+q.queenRows[0])*31 + q.queenRows[7]) & 65535
	return result
}

func (q *Queens) placeQueen(c int) bool {
	q.count++
	for r := 0; r < 8; r++ {
		if q.getRowColumn(r, c) {
			q.queenRows[r] = c
			q.setRowColumn(r, c, false)

			if c == 7 {
				return true
			}

			if q.placeQueen(c + 1) {
				return true
			}
			q.setRowColumn(r, c, true)
		}
	}
	return false
}

func (q *Queens) getRowColumn(r, c int) bool {
	return q.freeRows[r] && q.freeMaxs[c+r] && q.freeMins[c-r+7]
}

func (q *Queens) setRowColumn(r, c int, v bool) {
	q.freeRows[r] = v
	q.freeMaxs[c+r] = v
	q.freeMins[c-r+7] = v
}
