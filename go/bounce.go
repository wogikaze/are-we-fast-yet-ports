package main

type Ball struct {
	x, y, xVel, yVel int
}

func newBall(random *Random) *Ball {
	b := &Ball{}
	b.x = random.next() % 500
	b.y = random.next() % 500
	b.xVel = random.next()%300 - 150
	b.yVel = random.next()%300 - 150
	return b
}

func abs(n int) int {
	if n < 0 {
		return -n
	}
	return n
}

func (b *Ball) bounce() bool {
	const xLimit = 500
	const yLimit = 500
	bounced := false

	b.x += b.xVel
	b.y += b.yVel

	if b.x > xLimit {
		b.x = xLimit
		b.xVel = -abs(b.xVel)
		bounced = true
	}

	if b.x < 0 {
		b.x = 0
		b.xVel = abs(b.xVel)
		bounced = true
	}

	if b.y > yLimit {
		b.y = yLimit
		b.yVel = -abs(b.yVel)
		bounced = true
	}

	if b.y < 0 {
		b.y = 0
		b.yVel = abs(b.yVel)
		bounced = true
	}

	return bounced
}

type Bounce struct{}

func (*Bounce) benchmark() any {
	random := newRandom()
	const ballCount = 100
	bounces := 0
	balls := make([]*Ball, ballCount)

	for i := range balls {
		balls[i] = newBall(random)
	}

	for i := 0; i < 50; i++ {
		for _, ball := range balls {
			if ball.bounce() {
				bounces++
			}
		}
	}
	return bounces
}

func (*Bounce) verifyResult(result any) bool {
	return result.(int) == 1331
}
