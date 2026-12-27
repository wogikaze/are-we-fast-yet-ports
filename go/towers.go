package main

type TowersDisk struct {
	size int
	next *TowersDisk
}

func (d *TowersDisk) pileSize() int {
	if d.next == nil {
		return 1
	}
	return 1 + d.next.pileSize()
}

type Towers struct {
	piles     []*TowersDisk
	movesDone int
}

func (t *Towers) benchmark() any {
	t.piles = make([]*TowersDisk, 3)
	t.buildTowerAt(0, 13)
	t.movesDone = 0
	t.moveDisks(13, 0, 1)
	return t.movesDone
}

func (t *Towers) verifyResult(result any) bool {
	return result.(int) == 8191 &&
		t.piles[0] == nil &&
		t.piles[1] != nil &&
		t.piles[1].pileSize() == 13 &&
		t.piles[2] == nil
}

func (t *Towers) pushDisk(disk *TowersDisk, pile int) {
	top := t.piles[pile]
	if top != nil && disk.size >= top.size {
		panic("Cannot put a big disk on a smaller one")
	}

	disk.next = top
	t.piles[pile] = disk
}

func (t *Towers) popDiskFrom(pile int) *TowersDisk {
	top := t.piles[pile]
	if top == nil {
		panic("Attempting to remove a disk from an empty pile")
	}

	t.piles[pile] = top.next
	top.next = nil
	return top
}

func (t *Towers) moveTopDisk(fromPile, toPile int) {
	t.pushDisk(t.popDiskFrom(fromPile), toPile)
	t.movesDone++
}

func (t *Towers) buildTowerAt(pile, disks int) {
	for i := disks; i > 0; i-- {
		t.pushDisk(&TowersDisk{size: i}, pile)
	}
}

func (t *Towers) moveDisks(disks, fromPile, toPile int) {
	if disks == 1 {
		t.moveTopDisk(fromPile, toPile)
	} else {
		otherPile := 3 - fromPile - toPile
		t.moveDisks(disks-1, fromPile, otherPile)
		t.moveTopDisk(fromPile, toPile)
		t.moveDisks(disks-1, otherPile, toPile)
	}
}
