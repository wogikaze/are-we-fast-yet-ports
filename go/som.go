package main

// The SOM class library: Vector, Set, Dictionary and Random.

const (
	initialSize     = 10
	initialCapacity = 16
)

// Vector is upstream's growable array with a movable first index. Where
// upstream returns null, it returns the zero value of E.
type Vector[E comparable] struct {
	storage  []E
	firstIdx int
	lastIdx  int
}

func newVector[E comparable]() *Vector[E] {
	return &Vector[E]{}
}

func newVectorSize[E comparable](size int) *Vector[E] {
	if size == 0 {
		return &Vector[E]{}
	}
	return &Vector[E]{storage: make([]E, size)}
}

func vectorWith[E comparable](elem E) *Vector[E] {
	v := newVectorSize[E](1)
	v.append(elem)
	return v
}

func (v *Vector[E]) at(idx int) E {
	if idx >= len(v.storage) {
		var null E
		return null
	}
	return v.storage[idx]
}

// grow replaces the storage by a longer copy.
func (v *Vector[E]) grow(newLength int) {
	newStorage := make([]E, newLength)
	copy(newStorage, v.storage)
	v.storage = newStorage
}

func (v *Vector[E]) atPut(idx int, val E) {
	if v.storage == nil {
		v.storage = make([]E, max(idx+1, initialSize))
	} else if idx >= len(v.storage) {
		newLength := len(v.storage)
		for newLength <= idx {
			newLength *= 2
		}
		v.grow(newLength)
	}
	v.storage[idx] = val
	if v.lastIdx < idx+1 {
		v.lastIdx = idx + 1
	}
}

func (v *Vector[E]) append(elem E) {
	if v.storage == nil {
		v.storage = make([]E, initialSize)
	} else if v.lastIdx >= len(v.storage) {
		v.grow(2 * len(v.storage))
	}
	v.storage[v.lastIdx] = elem
	v.lastIdx++
}

func (v *Vector[E]) isEmpty() bool {
	return v.lastIdx == v.firstIdx
}

func (v *Vector[E]) forEach(fn func(E)) {
	for i := v.firstIdx; i < v.lastIdx; i++ {
		fn(v.storage[i])
	}
}

func (v *Vector[E]) hasSome(fn func(E) bool) bool {
	for i := v.firstIdx; i < v.lastIdx; i++ {
		if fn(v.storage[i]) {
			return true
		}
	}
	return false
}

func (v *Vector[E]) getOne(fn func(E) bool) E {
	for i := v.firstIdx; i < v.lastIdx; i++ {
		e := v.storage[i]
		if fn(e) {
			return e
		}
	}
	var null E
	return null
}

func (v *Vector[E]) removeFirst() E {
	if v.isEmpty() {
		var null E
		return null
	}
	v.firstIdx++
	return v.storage[v.firstIdx-1]
}

func (v *Vector[E]) remove(obj E) bool {
	if v.storage == nil || v.isEmpty() {
		return false
	}

	newArray := make([]E, v.capacity())
	newLast := 0
	found := false

	v.forEach(func(it E) {
		if it == obj {
			found = true
		} else {
			newArray[newLast] = it
			newLast++
		}
	})

	v.storage = newArray
	v.lastIdx = newLast
	v.firstIdx = 0
	return found
}

func (v *Vector[E]) removeAll() {
	v.firstIdx = 0
	v.lastIdx = 0
	if v.storage != nil {
		v.storage = make([]E, len(v.storage))
	}
}

func (v *Vector[E]) size() int {
	return v.lastIdx - v.firstIdx
}

func (v *Vector[E]) capacity() int {
	return len(v.storage)
}

// Set is upstream's set: a Vector with a linear search before each add.
type Set[E comparable] struct {
	items *Vector[E]
}

func newSet[E comparable]() *Set[E] {
	return &Set[E]{items: newVectorSize[E](initialSize)}
}

func (s *Set[E]) size() int {
	return s.items.size()
}

func (s *Set[E]) forEach(fn func(E)) {
	s.items.forEach(fn)
}

func (s *Set[E]) hasSome(fn func(E) bool) bool {
	return s.items.hasSome(fn)
}

func (s *Set[E]) getOne(fn func(E) bool) E {
	return s.items.getOne(fn)
}

func (s *Set[E]) add(obj E) {
	if !s.contains(obj) {
		s.items.append(obj)
	}
}

func (s *Set[E]) contains(obj E) bool {
	return s.hasSome(func(e E) bool { return e == obj })
}

func (s *Set[E]) removeAll() {
	s.items.removeAll()
}

// IdentitySet compares by identity. Go's == already does so for pointers, so
// it needs no contains method of its own.
type IdentitySet[E comparable] struct {
	Set[E]
}

func newIdentitySet[E comparable]() *IdentitySet[E] {
	return &IdentitySet[E]{Set[E]{items: newVectorSize[E](initialSize)}}
}

// CustomHash is a key of a Dictionary.
type CustomHash interface {
	comparable
	customHash() int
}

// DictEntry is one link of a bucket's chain.
type DictEntry[K CustomHash, V comparable] struct {
	hash  int
	key   K
	value V
	next  *DictEntry[K, V]
}

func (e *DictEntry[K, V]) match(hash int, key K) bool {
	return e.hash == hash && key == e.key
}

func hashFn[K CustomHash](key K) int {
	var null K
	if key == null {
		return 0
	}
	hash := key.customHash()
	return hash ^ int(uint32(hash)>>16)
}

// Dictionary is upstream's chained hash map.
type Dictionary[K CustomHash, V comparable] struct {
	buckets []*DictEntry[K, V]
	size_   int
}

func (d *Dictionary[K, V]) size() int {
	return d.size_
}

func (d *Dictionary[K, V]) isEmpty() bool {
	return d.size_ == 0
}

func (d *Dictionary[K, V]) getBucketIdx(hash int) int {
	return (len(d.buckets) - 1) & hash
}

func (d *Dictionary[K, V]) getBucket(hash int) *DictEntry[K, V] {
	return d.buckets[d.getBucketIdx(hash)]
}

func (d *Dictionary[K, V]) at(key K) V {
	hash := hashFn(key)
	e := d.getBucket(hash)

	for e != nil {
		if e.match(hash, key) {
			return e.value
		}
		e = e.next
	}
	var null V
	return null
}

func (d *Dictionary[K, V]) containsKey(key K) bool {
	hash := hashFn(key)
	e := d.getBucket(hash)

	for e != nil {
		if e.match(hash, key) {
			return true
		}
		e = e.next
	}
	return false
}

func (d *Dictionary[K, V]) atPut(key K, value V) {
	hash := hashFn(key)
	i := d.getBucketIdx(hash)
	current := d.buckets[i]

	if current == nil {
		d.buckets[i] = d.newEntry(key, value, hash)
		d.size_++
	} else {
		d.insertBucketEntry(key, value, hash, current)
	}

	if d.size_ > len(d.buckets) {
		d.resize()
	}
}

func (d *Dictionary[K, V]) newEntry(key K, value V, hash int) *DictEntry[K, V] {
	return &DictEntry[K, V]{hash: hash, key: key, value: value}
}

func (d *Dictionary[K, V]) insertBucketEntry(key K, value V, hash int, head *DictEntry[K, V]) {
	current := head

	for {
		if current.match(hash, key) {
			current.value = value
			return
		}
		if current.next == nil {
			d.size_++
			current.next = d.newEntry(key, value, hash)
			return
		}
		current = current.next
	}
}

func (d *Dictionary[K, V]) resize() {
	oldStorage := d.buckets
	d.buckets = make([]*DictEntry[K, V], len(oldStorage)*2)
	d.transferEntries(oldStorage)
}

func (d *Dictionary[K, V]) transferEntries(oldStorage []*DictEntry[K, V]) {
	for i, current := range oldStorage {
		if current != nil {
			oldStorage[i] = nil

			if current.next == nil {
				d.buckets[current.hash&(len(d.buckets)-1)] = current
			} else {
				d.splitBucket(oldStorage, i, current)
			}
		}
	}
}

func (d *Dictionary[K, V]) splitBucket(oldStorage []*DictEntry[K, V], i int, head *DictEntry[K, V]) {
	var loHead, loTail, hiHead, hiTail *DictEntry[K, V]
	current := head

	for current != nil {
		if current.hash&len(oldStorage) == 0 {
			if loTail == nil {
				loHead = current
			} else {
				loTail.next = current
			}
			loTail = current
		} else {
			if hiTail == nil {
				hiHead = current
			} else {
				hiTail.next = current
			}
			hiTail = current
		}
		current = current.next
	}

	if loTail != nil {
		loTail.next = nil
		d.buckets[i] = loHead
	}
	if hiTail != nil {
		hiTail.next = nil
		d.buckets[i+len(oldStorage)] = hiHead
	}
}

func (d *Dictionary[K, V]) removeAll() {
	d.buckets = make([]*DictEntry[K, V], len(d.buckets))
	d.size_ = 0
}

func (d *Dictionary[K, V]) getKeys() *Vector[K] {
	keys := newVectorSize[K](d.size_)
	for _, current := range d.buckets {
		for current != nil {
			keys.append(current.key)
			current = current.next
		}
	}
	return keys
}

func (d *Dictionary[K, V]) getValues() *Vector[V] {
	values := newVectorSize[V](d.size_)
	for _, current := range d.buckets {
		for current != nil {
			values.append(current.value)
			current = current.next
		}
	}
	return values
}

// IdentityDictionary compares keys by identity. Go's == already does so for
// pointers, so it needs no entry type of its own.
type IdentityDictionary[K CustomHash, V comparable] struct {
	Dictionary[K, V]
}

func newIdentityDictionary[K CustomHash, V comparable]() *IdentityDictionary[K, V] {
	return &IdentityDictionary[K, V]{
		Dictionary[K, V]{buckets: make([]*DictEntry[K, V], initialCapacity)},
	}
}

// Random is upstream's deterministic generator.
type Random struct {
	seed int
}

func newRandom() *Random {
	return &Random{seed: 74755}
}

func (r *Random) next() int {
	r.seed = (r.seed*1309 + 13849) & 65535
	return r.seed
}
