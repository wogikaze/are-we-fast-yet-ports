package main

type Permute struct {
	count    int
	checksum int
	v        []int
}

func (p *Permute) benchmark() any {
	p.count = 0
	p.checksum = 0
	p.v = []int{0, 1, 2, 3, 4, 5, 6}
	p.permute(7)
	return p.checksum
}

func (p *Permute) verifyResult(result any) bool {
	return result.(int) == 720 && p.count == 8660
}

func (p *Permute) permute(n int) {
	p.count++
	if n != 1 {
		p.permute(n - 1)
		for i := n - 2; i >= 0; i-- {
			p.swap(n-1, i)
			p.permute(n - 1)
			p.swap(n-1, i)
		}
	} else {
		p.checksum = (p.checksum*31 + p.v[0]) & 65535
	}
}

func (p *Permute) swap(i, j int) {
	tmp := p.v[i]
	p.v[i] = p.v[j]
	p.v[j] = tmp
}
