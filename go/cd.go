package main

import (
	"fmt"
	"math"
)

type Vector2D struct {
	x, y float64
}

func (v *Vector2D) plus(other *Vector2D) *Vector2D {
	return &Vector2D{v.x + other.x, v.y + other.y}
}

func (v *Vector2D) minus(other *Vector2D) *Vector2D {
	return &Vector2D{v.x - other.x, v.y - other.y}
}

func compareNumbers(a, b float64) int {
	if a == b {
		return 0
	}
	if a < b {
		return -1
	}
	if a > b {
		return 1
	}

	// We say that NaN is smaller than non-NaN.
	if !math.IsNaN(a) {
		return 1
	}
	return -1
}

func (v *Vector2D) compareTo(other *Vector2D) int {
	result := compareNumbers(v.x, other.x)
	if result != 0 {
		return result
	}
	return compareNumbers(v.y, other.y)
}

type Vector3D struct {
	x, y, z float64
}

func (v *Vector3D) plus(other *Vector3D) *Vector3D {
	return &Vector3D{v.x + other.x, v.y + other.y, v.z + other.z}
}

func (v *Vector3D) minus(other *Vector3D) *Vector3D {
	return &Vector3D{v.x - other.x, v.y - other.y, v.z - other.z}
}

func (v *Vector3D) dot(other *Vector3D) float64 {
	return v.x*other.x + v.y*other.y + v.z*other.z
}

func (v *Vector3D) squaredMagnitude() float64 {
	return v.dot(v)
}

func (v *Vector3D) magnitude() float64 {
	return math.Sqrt(v.squaredMagnitude())
}

func (v *Vector3D) times(amount float64) *Vector3D {
	return &Vector3D{v.x * amount, v.y * amount, v.z * amount}
}

type CallSign struct {
	value int
}

func (c *CallSign) compareTo(other *CallSign) int {
	if c.value == other.value {
		return 0
	}
	if c.value < other.value {
		return -1
	}
	return 1
}

type Collision struct {
	aircraftA *CallSign
	aircraftB *CallSign
	position  *Vector3D
}

const (
	minX            = 0.0
	minY            = 0.0
	maxX            = 1000.0
	maxY            = 1000.0
	minZ            = 0.0
	maxZ            = 10.0
	proximityRadius = 1.0
	goodVoxelSize   = proximityRadius * 2.0
)

func isInVoxel(voxel *Vector2D, motion *Motion) bool {
	if voxel.x > maxX || voxel.x < minX || voxel.y > maxY || voxel.y < minY {
		return false
	}

	init := motion.posOne
	fin := motion.posTwo

	const vS = goodVoxelSize
	const r = proximityRadius / 2.0

	vX := voxel.x
	x0 := init.x
	xv := fin.x - init.x

	vY := voxel.y
	y0 := init.y
	yv := fin.y - init.y

	lowX := (vX - r - x0) / xv
	highX := (vX + vS + r - x0) / xv

	if xv < 0 {
		lowX, highX = highX, lowX
	}

	lowY := (vY - r - y0) / yv
	highY := (vY + vS + r - y0) / yv

	if yv < 0 {
		lowY, highY = highY, lowY
	}

	return ((xv == 0 && vX <= x0+r && x0-r <= vX+vS) || // no motion in x
		(lowX <= 1 && 1 <= highX) ||
		(lowX <= 0 && 0 <= highX) ||
		(0 <= lowX && highX <= 1)) &&
		((yv == 0 && vY <= y0+r && y0-r <= vY+vS) || // no motion in y
			(lowY <= 1 && 1 <= highY) ||
			(lowY <= 0 && 0 <= highY) ||
			(0 <= lowY && highY <= 1)) &&
		(xv == 0 ||
			yv == 0 || // no motion in x or y or both
			(lowY <= highX && highX <= highY) ||
			(lowY <= lowX && lowX <= highY) ||
			(lowX <= lowY && highY <= highX))
}

type voxelMapTree = RedBlackTree[*Vector2D, *Vector[*Motion]]

func putIntoMap(voxelMap *voxelMapTree, voxel *Vector2D, motion *Motion) {
	vec := voxelMap.get(voxel)
	if vec == nil {
		vec = newVector[*Motion]()
		voxelMap.put(voxel, vec)
	}
	vec.append(motion)
}

var (
	horizontal = &Vector2D{goodVoxelSize, 0}
	vertical   = &Vector2D{0, goodVoxelSize}
)

func recurse(voxelMap *voxelMapTree, seen *RedBlackTree[*Vector2D, bool], nextVoxel *Vector2D, motion *Motion) {
	if !isInVoxel(nextVoxel, motion) {
		return
	}
	if seen.put(nextVoxel, true) {
		return
	}

	putIntoMap(voxelMap, nextVoxel, motion)

	recurse(voxelMap, seen, nextVoxel.minus(horizontal), motion)
	recurse(voxelMap, seen, nextVoxel.plus(horizontal), motion)
	recurse(voxelMap, seen, nextVoxel.minus(vertical), motion)
	recurse(voxelMap, seen, nextVoxel.plus(vertical), motion)
	recurse(voxelMap, seen, nextVoxel.minus(horizontal).minus(vertical), motion)
	recurse(voxelMap, seen, nextVoxel.minus(horizontal).plus(vertical), motion)
	recurse(voxelMap, seen, nextVoxel.plus(horizontal).minus(vertical), motion)
	recurse(voxelMap, seen, nextVoxel.plus(horizontal).plus(vertical), motion)
}

func voxelHash(position *Vector3D) *Vector2D {
	xDiv := int(position.x / goodVoxelSize)
	yDiv := int(position.y / goodVoxelSize)

	result := &Vector2D{}
	result.x = goodVoxelSize * float64(xDiv)
	result.y = goodVoxelSize * float64(yDiv)

	if position.x < 0 {
		result.x -= goodVoxelSize
	}

	if position.y < 0 {
		result.y -= goodVoxelSize
	}

	return result
}

func drawMotionOnVoxelMap(voxelMap *voxelMapTree, motion *Motion) {
	seen := newRedBlackTree[*Vector2D, bool]()
	recurse(voxelMap, seen, voxelHash(motion.posOne), motion)
}

func reduceCollisionSet(motions *Vector[*Motion]) *Vector[*Vector[*Motion]] {
	voxelMap := newRedBlackTree[*Vector2D, *Vector[*Motion]]()
	motions.forEach(func(motion *Motion) { drawMotionOnVoxelMap(voxelMap, motion) })

	result := newVector[*Vector[*Motion]]()
	voxelMap.forEach(func(e *TreeEntry[*Vector2D, *Vector[*Motion]]) {
		if e.value.size() > 1 {
			result.append(e.value)
		}
	})
	return result
}

type Motion struct {
	callsign *CallSign
	posOne   *Vector3D
	posTwo   *Vector3D
}

func (m *Motion) delta() *Vector3D {
	return m.posTwo.minus(m.posOne)
}

func (m *Motion) findIntersection(other *Motion) *Vector3D {
	init1 := m.posOne
	init2 := other.posOne
	vec1 := m.delta()
	vec2 := other.delta()
	const radius = proximityRadius

	// this test is not geometrical 3-d intersection test, it takes the fact that the aircraft move
	// into account; so it is more like a 4d test
	// (it assumes that both of the aircraft have a constant speed over the tested interval)

	// we thus have two points, each of them moving on its line segment at constant speed;
	// we are looking for times when the distance between these two points is smaller than r

	// vec1 is vector of aircraft 1
	// vec2 is vector of aircraft 2

	// a = (V2 - V1)^T * (V2 - V1)
	a := vec2.minus(vec1).squaredMagnitude()

	if a != 0 {
		// we are first looking for instances of time when the planes are exactly r from each other
		// at least one plane is moving; if the planes are moving in parallel, they do not have
		// constant speed

		// point P1 = I1 + vV1
		// point P2 = I2 + vV2
		//   - looking for v, such that dist(P1,P2) = || P1 - P2 || = r
		//   0 = -r^2 + <I1-I2,I1-I2> + v * 2<I1-I2, V1-V2> + v^2 *<V1-V2,V1-V2>
		//   so we calculate a, b, c - and solve the quadratic equation
		//   0 = c + bv + av^2

		// b = 2 * <I1-I2, V1-V2>
		b := 2 * init1.minus(init2).dot(vec1.minus(vec2))

		// c = -r^2 + (I2 - I1)^T * (I2 - I1)
		c := -radius*radius + init2.minus(init1).squaredMagnitude()

		discr := b*b - 4*a*c
		if discr < 0 {
			return nil
		}

		v1 := (-b - math.Sqrt(discr)) / (2 * a)
		v2 := (-b + math.Sqrt(discr)) / (2 * a)

		if v1 <= v2 &&
			((v1 <= 1 && 1 <= v2) || (v1 <= 0 && 0 <= v2) || (0 <= v1 && v2 <= 1)) {
			// Pick a good "time" at which to report the collision.
			var v float64
			if v1 <= 0 {
				// The collision started before this frame. Report it at the start of the frame.
				v = 0
			} else {
				// The collision started during this frame. Report it at that moment.
				v = v1
			}

			result1 := init1.plus(vec1.times(v))
			result2 := init2.plus(vec2.times(v))

			result := result1.plus(result2).times(0.5)
			if result.x >= minX && result.x <= maxX &&
				result.y >= minY && result.y <= maxY &&
				result.z >= minZ && result.z <= maxZ {
				return result
			}
		}

		return nil
	}

	// the planes have the same speeds and are moving in parallel (or they are not moving at all)
	// they thus have the same distance all the time; we calculate it from the initial point

	// dist = || i2 - i1 || = sqrt(  ( i2 - i1 )^T * ( i2 - i1 ) )
	dist := init2.minus(init1).magnitude()
	if dist <= radius {
		return init1.plus(init2).times(0.5)
	}

	return nil
}

type CollisionDetector struct {
	state *RedBlackTree[*CallSign, *Vector3D]
}

func newCollisionDetector() *CollisionDetector {
	return &CollisionDetector{newRedBlackTree[*CallSign, *Vector3D]()}
}

func (d *CollisionDetector) handleNewFrame(frame *Vector[*Aircraft]) *Vector[*Collision] {
	motions := newVector[*Motion]()
	seen := newRedBlackTree[*CallSign, bool]()

	frame.forEach(func(aircraft *Aircraft) {
		oldPosition := d.state.put(aircraft.callsign, aircraft.position)
		newPosition := aircraft.position
		seen.put(aircraft.callsign, true)

		if oldPosition == nil {
			// Treat newly introduced aircraft as if they were stationary.
			oldPosition = newPosition
		}
		motions.append(&Motion{aircraft.callsign, oldPosition, newPosition})
	})

	// Remove aircraft that are no longer present.
	toRemove := newVector[*CallSign]()
	d.state.forEach(func(e *TreeEntry[*CallSign, *Vector3D]) {
		if !seen.get(e.key) {
			toRemove.append(e.key)
		}
	})

	toRemove.forEach(func(e *CallSign) { d.state.remove(e) })

	allReduced := reduceCollisionSet(motions)
	collisions := newVector[*Collision]()

	allReduced.forEach(func(reduced *Vector[*Motion]) {
		for i := 0; i < reduced.size(); i++ {
			motion1 := reduced.at(i)
			for j := i + 1; j < reduced.size(); j++ {
				motion2 := reduced.at(j)
				collision := motion1.findIntersection(motion2)
				if collision != nil {
					collisions.append(&Collision{motion1.callsign, motion2.callsign, collision})
				}
			}
		}
	})

	return collisions
}

type Aircraft struct {
	callsign *CallSign
	position *Vector3D
}

type Simulator struct {
	aircraft *Vector[*CallSign]
}

func newSimulator(numAircraft int) *Simulator {
	s := &Simulator{newVector[*CallSign]()}
	for i := 0; i < numAircraft; i++ {
		s.aircraft.append(&CallSign{i})
	}
	return s
}

func (s *Simulator) simulate(time float64) *Vector[*Aircraft] {
	frame := newVector[*Aircraft]()
	for i := 0; i < s.aircraft.size(); i += 2 {
		frame.append(&Aircraft{
			s.aircraft.at(i),
			&Vector3D{time, math.Cos(time)*2 + float64(i*3), 10},
		})
		frame.append(&Aircraft{
			s.aircraft.at(i + 1),
			&Vector3D{time, math.Sin(time)*2 + float64(i*3), 10},
		})
	}
	return frame
}

type CD struct{}

func (*CD) cd(numAircrafts int) int {
	const numFrames = 200
	simulator := newSimulator(numAircrafts)
	detector := newCollisionDetector()

	actualCollisions := 0
	for i := 0; i < numFrames; i++ {
		time := float64(i) / 10
		collisions := detector.handleNewFrame(simulator.simulate(time))
		actualCollisions += collisions.size()
	}
	return actualCollisions
}

func (*CD) verifyResult(actualCollisions, numAircrafts int) bool {
	switch numAircrafts {
	case 1000:
		return actualCollisions == 14484
	case 500:
		return actualCollisions == 14484
	case 250:
		return actualCollisions == 10830
	case 200:
		return actualCollisions == 8655
	case 100:
		return actualCollisions == 4305
	case 10:
		return actualCollisions == 390
	case 2:
		return actualCollisions == 42
	}

	fmt.Printf("No verification result for %d found\n", numAircrafts)
	fmt.Printf("Result is %d\n", actualCollisions)
	return false
}

func (c *CD) innerBenchmarkLoop(innerIterations int) bool {
	return c.verifyResult(c.cd(innerIterations), innerIterations)
}
