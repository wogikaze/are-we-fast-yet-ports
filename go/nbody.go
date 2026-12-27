package main

import (
	"fmt"
	"math"
)

const daysPerYear = 365.24

// Variables, because Go evaluates constant expressions exactly and upstream
// rounds each product to a double.
var (
	pi        = 3.141592653589793
	solarMass = 4 * pi * pi
)

type Body struct {
	x, y, z, vx, vy, vz, mass float64
}

func newBody(x, y, z, vx, vy, vz, mass float64) *Body {
	return &Body{
		x:    x,
		y:    y,
		z:    z,
		vx:   vx * daysPerYear,
		vy:   vy * daysPerYear,
		vz:   vz * daysPerYear,
		mass: mass * solarMass,
	}
}

func (b *Body) offsetMomentum(px, py, pz float64) {
	b.vx = -(px / solarMass)
	b.vy = -(py / solarMass)
	b.vz = -(pz / solarMass)
}

func jupiter() *Body {
	return newBody(
		4.8414314424647209,
		-1.16032004402742839,
		-1.03622044471123109e-1,
		1.66007664274403694e-3,
		7.69901118419740425e-3,
		-6.90460016972063023e-5,
		9.54791938424326609e-4,
	)
}

func saturn() *Body {
	return newBody(
		8.34336671824457987,
		4.12479856412430479,
		-4.03523417114321381e-1,
		-2.76742510726862411e-3,
		4.99852801234917238e-3,
		2.30417297573763929e-5,
		2.85885980666130812e-4,
	)
}

func uranus() *Body {
	return newBody(
		1.2894369562139131e1,
		-1.51111514016986312e1,
		-2.23307578892655734e-1,
		2.96460137564761618e-3,
		2.3784717395948095e-3,
		-2.96589568540237556e-5,
		4.36624404335156298e-5,
	)
}

func neptune() *Body {
	return newBody(
		1.53796971148509165e1,
		-2.59193146099879641e1,
		1.79258772950371181e-1,
		2.68067772490389322e-3,
		1.62824170038242295e-3,
		-9.5159225451971587e-5,
		5.15138902046611451e-5,
	)
}

func sun() *Body {
	return newBody(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0)
}

type NBodySystem struct {
	bodies []*Body
}

func newNBodySystem() *NBodySystem {
	return &NBodySystem{bodies: createBodies()}
}

func createBodies() []*Body {
	bodies := []*Body{sun(), jupiter(), saturn(), uranus(), neptune()}

	px := 0.0
	py := 0.0
	pz := 0.0

	for _, b := range bodies {
		px += b.vx * b.mass
		py += b.vy * b.mass
		pz += b.vz * b.mass
	}

	bodies[0].offsetMomentum(px, py, pz)

	return bodies
}

func (s *NBodySystem) advance(dt float64) {
	for i := 0; i < len(s.bodies); i++ {
		iBody := s.bodies[i]

		for j := i + 1; j < len(s.bodies); j++ {
			jBody := s.bodies[j]
			dx := iBody.x - jBody.x
			dy := iBody.y - jBody.y
			dz := iBody.z - jBody.z

			dSquared := dx*dx + dy*dy + dz*dz
			distance := math.Sqrt(dSquared)
			mag := dt / (dSquared * distance)

			iBody.vx -= dx * jBody.mass * mag
			iBody.vy -= dy * jBody.mass * mag
			iBody.vz -= dz * jBody.mass * mag

			jBody.vx += dx * iBody.mass * mag
			jBody.vy += dy * iBody.mass * mag
			jBody.vz += dz * iBody.mass * mag
		}
	}

	for _, body := range s.bodies {
		body.x += dt * body.vx
		body.y += dt * body.vy
		body.z += dt * body.vz
	}
}

func (s *NBodySystem) energy() float64 {
	e := 0.0

	for i := 0; i < len(s.bodies); i++ {
		iBody := s.bodies[i]
		e += 0.5 * iBody.mass * (iBody.vx*iBody.vx + iBody.vy*iBody.vy + iBody.vz*iBody.vz)

		for j := i + 1; j < len(s.bodies); j++ {
			jBody := s.bodies[j]
			dx := iBody.x - jBody.x
			dy := iBody.y - jBody.y
			dz := iBody.z - jBody.z

			distance := math.Sqrt(dx*dx + dy*dy + dz*dz)
			e -= (iBody.mass * jBody.mass) / distance
		}
	}
	return e
}

type NBody struct{}

func (*NBody) verifyResult(result float64, innerIterations int) bool {
	switch innerIterations {
	case 1:
		return result == -0.16907495402506745
	case 1000:
		return result == -0.169087605234606
	case 2500:
		return result == -0.16904494640912998
	case 6000:
		return result == -0.16906451438666262
	case 15000:
		return result == -0.169057006678299
	case 40000:
		return result == -0.16905240492390325
	case 100000:
		return result == -0.16907985939165887
	case 250000:
		return result == -0.1690859889909308
	case 600000:
		return result == -0.16909732952327347
	case 1500000:
		return result == -0.1690571525383204
	case 4000000:
		return result == -0.1690492626284344
	case 10000000:
		return result == -0.1690778416543499
	case 16000000:
		return result == -0.1690175726653723
	}

	fmt.Printf("No verification result for %d found\n", innerIterations)
	fmt.Printf("Result is %v\n", result)
	return false
}

func (n *NBody) innerBenchmarkLoop(innerIterations int) bool {
	system := newNBodySystem()
	for i := 0; i < innerIterations; i++ {
		system.advance(0.01)
	}

	return n.verifyResult(system.energy(), innerIterations)
}
