package main

import (
	_ "embed"
	"fmt"
)

//go:embed rap.json
var rapBenchmarkMinified string

func stringHash(s string) int {
	// this is not a proper hash, but sufficient for the benchmark,
	// and very portable!
	return len(s) * 1402589
}

type HashIndexTable struct {
	hashTable []int
}

func newHashIndexTable() *HashIndexTable {
	return &HashIndexTable{make([]int, 32)} // must be a power of two
}

func (t *HashIndexTable) add(name string, index int) {
	slot := t.hashSlotFor(name)
	if index < 0xff {
		// increment by 1, 0 stands for empty
		t.hashTable[slot] = (index + 1) & 0xff
	} else {
		t.hashTable[slot] = 0
	}
}

func (t *HashIndexTable) get(name string) int {
	slot := t.hashSlotFor(name)
	// subtract 1, 0 stands for empty
	return (t.hashTable[slot] & 0xff) - 1
}

func (t *HashIndexTable) hashSlotFor(element string) int {
	return stringHash(element) & (len(t.hashTable) - 1)
}

type JsonValue interface {
	isObject() bool
	isArray() bool
	isNumber() bool
	isString() bool
	isBoolean() bool
	isTrue() bool
	isFalse() bool
	isNull() bool
	asObject() *JsonObject
	asArray() *JsonArray
}

// jsonValue holds the defaults of upstream's JsonValue class.
type jsonValue struct{}

func (jsonValue) isObject() bool        { return false }
func (jsonValue) isArray() bool         { return false }
func (jsonValue) isNumber() bool        { return false }
func (jsonValue) isString() bool        { return false }
func (jsonValue) isBoolean() bool       { return false }
func (jsonValue) isTrue() bool          { return false }
func (jsonValue) isFalse() bool         { return false }
func (jsonValue) isNull() bool          { return false }
func (jsonValue) asObject() *JsonObject { panic("Not an object") }
func (jsonValue) asArray() *JsonArray   { panic("Not an array") }

type JsonArray struct {
	jsonValue
	values *Vector[JsonValue]
}

func newJsonArray() *JsonArray {
	return &JsonArray{values: newVector[JsonValue]()}
}

func (a *JsonArray) add(value JsonValue) *JsonArray {
	if value == nil {
		panic("value is null")
	}
	a.values.append(value)
	return a
}

func (a *JsonArray) size() int               { return a.values.size() }
func (a *JsonArray) get(index int) JsonValue { return a.values.at(index) }
func (a *JsonArray) isArray() bool           { return true }
func (a *JsonArray) asArray() *JsonArray     { return a }

type JsonLiteral struct {
	jsonValue
	value    string
	isNull_  bool
	isTrue_  bool
	isFalse_ bool
}

func newJsonLiteral(value string) *JsonLiteral {
	return &JsonLiteral{
		value:    value,
		isNull_:  value == "null",
		isTrue_:  value == "true",
		isFalse_: value == "false",
	}
}

var (
	jsonNull  = newJsonLiteral("null")
	jsonTrue  = newJsonLiteral("true")
	jsonFalse = newJsonLiteral("false")
)

func (l *JsonLiteral) String() string  { return l.value }
func (l *JsonLiteral) isNull() bool    { return l.isNull_ }
func (l *JsonLiteral) isTrue() bool    { return l.isTrue_ }
func (l *JsonLiteral) isFalse() bool   { return l.isFalse_ }
func (l *JsonLiteral) isBoolean() bool { return l.isTrue_ || l.isFalse_ }

type JsonNumber struct {
	jsonValue
	string string
}

func (n *JsonNumber) String() string { return n.string }
func (n *JsonNumber) isNumber() bool { return true }

type JsonString struct {
	jsonValue
	string string
}

func (s *JsonString) isString() bool { return true }

type JsonObject struct {
	jsonValue
	names  *Vector[string]
	values *Vector[JsonValue]
	table  *HashIndexTable
}

func newJsonObject() *JsonObject {
	return &JsonObject{
		names:  newVector[string](),
		values: newVector[JsonValue](),
		table:  newHashIndexTable(),
	}
}

func (o *JsonObject) add(name string, value JsonValue) *JsonObject {
	if value == nil {
		panic("value is null")
	}
	o.table.add(name, o.names.size())
	o.names.append(name)
	o.values.append(value)
	return o
}

func (o *JsonObject) get(name string) JsonValue {
	index := o.indexOf(name)
	if index == -1 {
		return nil
	}
	return o.values.at(index)
}

func (o *JsonObject) size() int             { return o.names.size() }
func (o *JsonObject) isEmpty() bool         { return o.names.isEmpty() }
func (o *JsonObject) isObject() bool        { return true }
func (o *JsonObject) asObject() *JsonObject { return o }

func (o *JsonObject) indexOf(name string) int {
	index := o.table.get(name)
	if index != -1 && name == o.names.at(index) {
		return index
	}
	panic("not implemented") // Not needed for benchmark
}

type ParseException struct {
	message string
	offset  int
	line    int
	column  int
}

func (e *ParseException) Error() string {
	return fmt.Sprintf("%s at %d:%d", e.message, e.line, e.column)
}

// Parser reads its input one character at a time. current is a string of one
// character, or empty at the end of the text, where upstream has null.
type Parser struct {
	input         string
	index         int
	line          int
	captureStart  int
	column        int
	current       string
	captureBuffer string
}

func newParser(input string) *Parser {
	return &Parser{input: input, index: -1, line: 1, captureStart: -1}
}

func (p *Parser) parse() JsonValue {
	p.read()
	p.skipWhiteSpace()
	result := p.readValue()
	p.skipWhiteSpace()
	if !p.isEndOfText() {
		panic(p.error("Unexpected character"))
	}
	return result
}

func (p *Parser) readValue() JsonValue {
	switch p.current {
	case "n":
		return p.readNull()
	case "t":
		return p.readTrue()
	case "f":
		return p.readFalse()
	case "\"":
		return p.readString()
	case "[":
		return p.readArray()
	case "{":
		return p.readObject()
	case "-", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
		return p.readNumber()
	}
	panic(p.expected("value"))
}

func (p *Parser) readArray() JsonValue {
	p.read()
	array := newJsonArray()
	p.skipWhiteSpace()
	if p.readChar("]") {
		return array
	}
	for {
		p.skipWhiteSpace()
		array.add(p.readValue())
		p.skipWhiteSpace()
		if !p.readChar(",") {
			break
		}
	}
	if !p.readChar("]") {
		panic(p.expected("',' or ']'"))
	}
	return array
}

func (p *Parser) readObject() JsonValue {
	p.read()
	object := newJsonObject()
	p.skipWhiteSpace()
	if p.readChar("}") {
		return object
	}
	for {
		p.skipWhiteSpace()
		name := p.readName()
		p.skipWhiteSpace()
		if !p.readChar(":") {
			panic(p.expected("':'"))
		}
		p.skipWhiteSpace()
		object.add(name, p.readValue())
		p.skipWhiteSpace()
		if !p.readChar(",") {
			break
		}
	}
	if !p.readChar("}") {
		panic(p.expected("',' or '}'"))
	}
	return object
}

func (p *Parser) readName() string {
	if p.current != "\"" {
		panic(p.expected("name"))
	}
	return p.readStringInternal()
}

func (p *Parser) readNull() JsonValue {
	p.read()
	p.readRequiredChar("u")
	p.readRequiredChar("l")
	p.readRequiredChar("l")
	return jsonNull
}

func (p *Parser) readTrue() JsonValue {
	p.read()
	p.readRequiredChar("r")
	p.readRequiredChar("u")
	p.readRequiredChar("e")
	return jsonTrue
}

func (p *Parser) readFalse() JsonValue {
	p.read()
	p.readRequiredChar("a")
	p.readRequiredChar("l")
	p.readRequiredChar("s")
	p.readRequiredChar("e")
	return jsonFalse
}

func (p *Parser) readRequiredChar(ch string) {
	if !p.readChar(ch) {
		panic(p.expected("'" + ch + "'"))
	}
}

func (p *Parser) readString() JsonValue {
	return &JsonString{string: p.readStringInternal()}
}

func (p *Parser) readStringInternal() string {
	p.read()
	p.startCapture()
	for p.current != "\"" {
		if p.current == "\\" {
			p.pauseCapture()
			p.readEscape()
			p.startCapture()
		} else {
			p.read()
		}
	}
	str := p.endCapture()
	p.read()
	return str
}

func (p *Parser) readEscape() {
	p.read()
	switch p.current {
	case "\"", "/", "\\":
		p.captureBuffer += p.current
	case "b":
		p.captureBuffer += "\b"
	case "f":
		p.captureBuffer += "\f"
	case "n":
		p.captureBuffer += "\n"
	case "r":
		p.captureBuffer += "\r"
	case "t":
		p.captureBuffer += "\t"
	default:
		panic(p.expected("valid escape sequence"))
	}
	p.read()
}

func (p *Parser) readNumber() JsonValue {
	p.startCapture()
	p.readChar("-")
	firstDigit := p.current
	if !p.readDigit() {
		panic(p.expected("digit"))
	}
	if firstDigit != "0" {
		for p.readDigit() {
		}
	}
	p.readFraction()
	p.readExponent()
	return &JsonNumber{string: p.endCapture()}
}

func (p *Parser) readFraction() bool {
	if !p.readChar(".") {
		return false
	}
	if !p.readDigit() {
		panic(p.expected("digit"))
	}
	for p.readDigit() {
	}
	return true
}

func (p *Parser) readExponent() bool {
	if !p.readChar("e") && !p.readChar("E") {
		return false
	}
	if !p.readChar("+") {
		p.readChar("-")
	}
	if !p.readDigit() {
		panic(p.expected("digit"))
	}
	for p.readDigit() {
	}
	return true
}

func (p *Parser) readChar(ch string) bool {
	if p.current != ch {
		return false
	}
	p.read()
	return true
}

func (p *Parser) readDigit() bool {
	if !p.isDigit() {
		return false
	}
	p.read()
	return true
}

func (p *Parser) skipWhiteSpace() {
	for p.isWhiteSpace() {
		p.read()
	}
}

func (p *Parser) read() {
	if p.current == "\n" {
		p.line++
		p.column = 0
	}
	p.index++
	if p.index < len(p.input) {
		p.current = p.input[p.index : p.index+1]
	} else {
		p.current = ""
	}
}

func (p *Parser) startCapture() {
	p.captureStart = p.index
}

// captureEnd returns the index after the last captured character.
func (p *Parser) captureEnd() int {
	if p.isEndOfText() {
		return min(p.index+1, len(p.input))
	}
	return p.index
}

func (p *Parser) pauseCapture() {
	p.captureBuffer += p.input[p.captureStart:p.captureEnd()]
	p.captureStart = -1
}

func (p *Parser) endCapture() string {
	var captured string
	if p.captureBuffer == "" {
		captured = p.input[p.captureStart:p.captureEnd()]
	} else {
		p.captureBuffer += p.input[p.captureStart:p.captureEnd()]
		captured = p.captureBuffer
		p.captureBuffer = ""
	}
	p.captureStart = -1
	return captured
}

func (p *Parser) expected(expected string) *ParseException {
	if p.isEndOfText() {
		return p.error("Unexpected end of input")
	}
	return p.error("Expected " + expected)
}

func (p *Parser) error(message string) *ParseException {
	return &ParseException{message, p.index, p.line, p.column - 1}
}

func (p *Parser) isWhiteSpace() bool {
	return p.current == " " || p.current == "\t" || p.current == "\n" || p.current == "\r"
}

func (p *Parser) isDigit() bool {
	return p.current == "0" ||
		p.current == "1" ||
		p.current == "2" ||
		p.current == "3" ||
		p.current == "4" ||
		p.current == "5" ||
		p.current == "6" ||
		p.current == "7" ||
		p.current == "8" ||
		p.current == "9"
}

func (p *Parser) isEndOfText() bool {
	return p.current == ""
}

type Json struct{}

func (*Json) benchmark() any {
	return newParser(rapBenchmarkMinified).parse()
}

func (*Json) verifyResult(result any) bool {
	value := result.(JsonValue)
	if !value.isObject() {
		return false
	}
	if !value.asObject().get("head").isObject() {
		return false
	}
	if !value.asObject().get("operations").isArray() {
		return false
	}
	return value.asObject().get("operations").asArray().size() == 156
}
