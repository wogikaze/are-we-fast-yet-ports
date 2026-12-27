package main

type Element struct {
	val  int
	next *Element
}

func (e *Element) sum() int {
	if e.next == nil {
		return e.val
	}
	return e.val + e.next.sum()
}

func (e *Element) length() int {
	if e.next == nil {
		return 1
	}
	return 1 + e.next.length()
}

type List struct {
	takCount int
}

func (l *List) benchmark() any {
	l.takCount = 0
	result := l.tak(l.makeList(15), l.makeList(10), l.makeList(6))
	return result.length() + result.sum()
}

func (l *List) makeList(length int) *Element {
	if length == 0 {
		return nil
	}
	return &Element{length, l.makeList(length - 1)}
}

func (l *List) isShorterThan(x, y *Element) bool {
	xTail := x
	yTail := y

	for yTail != nil {
		if xTail == nil {
			return true
		}
		xTail = xTail.next
		yTail = yTail.next
	}
	return false
}

func (l *List) tak(x, y, z *Element) *Element {
	l.takCount++
	if l.isShorterThan(y, x) {
		return l.tak(
			l.tak(x.next, y, z),
			l.tak(y.next, z, x),
			l.tak(z.next, x, y),
		)
	}
	return z
}

func (l *List) verifyResult(result any) bool {
	return result.(int) == 65 && l.takCount == 2809
}
