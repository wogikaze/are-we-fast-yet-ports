// This code is derived from the SOM benchmark, which is itself based on the
// Java version.
//
// Copyright (c) 2015-2016 Stefan Marr <git@stefan-marr.de>
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the 'Software'), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED 'AS IS', WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.

///|
struct HashIndexTable {
  hash_table : FixedArray[Int32]
}

///|
fn string_hash(s : String) -> Int32 {
  // this is not a proper hash, but sufficient for the benchmark,
  // and very portable!
  s.length() * 1402589
}

///|
fn HashIndexTable::HashIndexTable() -> HashIndexTable {
  { hash_table: FixedArray::make(32, 0), } // must be a power of two
}

///|
fn HashIndexTable::add(
  self : HashIndexTable,
  name : String,
  index : Int32,
) -> Unit {
  let slot = self.hash_slot_for(name)
  if index < 0xff {
    // increment by 1, 0 stands for empty
    self.hash_table[slot] = (index + 1) & 0xff
  } else {
    self.hash_table[slot] = 0
  }
}

///|
fn HashIndexTable::get(self : HashIndexTable, name : String) -> Int32 {
  let slot = self.hash_slot_for(name)
  // subtract 1, 0 stands for empty
  (self.hash_table[slot] & 0xff) - 1
}

///|
fn HashIndexTable::hash_slot_for(
  self : HashIndexTable,
  element : String,
) -> Int32 {
  string_hash(element) & (self.hash_table.length() - 1)
}

///|
/// Upstream's JsonValue class hierarchy.
#warnings("-unused_field-unused_constructor")
enum JsonValue {
  JsonArray(values~ : @som.Vector[JsonValue])
  JsonLiteral(value~ : String, null~ : Bool, true_~ : Bool, false_~ : Bool)
  JsonNumber(string~ : String)
  JsonObject(
    names~ : @som.Vector[String],
    values~ : @som.Vector[JsonValue],
    table~ : HashIndexTable,
  )
  JsonString(string~ : String)
}

///|
fn json_literal(value : String) -> JsonValue {
  JsonLiteral(
    value~,
    null=value == "null",
    true_=value == "true",
    false_=value == "false",
  )
}

///|
let json_null : JsonValue = json_literal("null")

///|
let json_true : JsonValue = json_literal("true")

///|
let json_false : JsonValue = json_literal("false")

///|
fn JsonValue::is_object(self : JsonValue) -> Bool {
  self is JsonObject(_)
}

///|
fn JsonValue::is_array(self : JsonValue) -> Bool {
  self is JsonArray(_)
}

///|
/// `JsonArray.add`
fn JsonValue::add_element(self : JsonValue, value : JsonValue) -> Unit {
  guard self is JsonArray(values~) else { fail_with("Not an array") }
  values.append(value)
}

///|
/// `JsonArray.size`
fn JsonValue::array_size(self : JsonValue) -> Int32 {
  guard self is JsonArray(values~) else { fail_with("Not an array") }
  values.size()
}

///|
/// `JsonObject.add`
fn JsonValue::add_member(
  self : JsonValue,
  name : String,
  value : JsonValue,
) -> Unit {
  guard self is JsonObject(names~, values~, table~) else {
    fail_with("Not an object")
  }
  table.add(name, names.size())
  names.append(name)
  values.append(value)
}

///|
/// `JsonObject.get`
fn JsonValue::get(self : JsonValue, name : String) -> JsonValue {
  guard self is JsonObject(names~, values~, table~) else {
    fail_with("Not an object")
  }
  let index = table.get(name)
  if index != -1 && names.at(index) is Some(found) && found == name {
    return values.at(index).unwrap()
  }
  fail_with("not implemented") // Not needed for benchmark
}

///|
suberror ParseException {
  ParseException(
    message~ : String,
    offset~ : Int32,
    line~ : Int32,
    column~ : Int32,
  )
}

///|
struct Parser {
  input : String
  mut index : Int32
  mut line : Int32
  mut capture_start : Int32
  mut column : Int32
  mut current : UInt16?
  mut capture_buffer : String
}

///|
fn Parser::Parser(string : String) -> Parser {
  {
    input: string,
    index: -1,
    line: 1,
    capture_start: -1,
    column: 0,
    current: None,
    capture_buffer: "",
  }
}

///|
fn Parser::parse(self : Parser) -> JsonValue raise ParseException {
  self.read()
  self.skip_white_space()
  let result = self.read_value()
  self.skip_white_space()
  if !self.is_end_of_text() {
    raise self.error("Unexpected character")
  }
  result
}

///|
fn Parser::read_value(self : Parser) -> JsonValue raise ParseException {
  match self.current {
    Some('n') => self.read_null()
    Some('t') => self.read_true()
    Some('f') => self.read_false()
    Some('"') => self.read_string()
    Some('[') => self.read_array()
    Some('{') => self.read_object()
    Some('-' | '0'..<='9') => self.read_number()
    _ => raise self.expected("value")
  }
}

///|
fn Parser::read_array(self : Parser) -> JsonValue raise ParseException {
  self.read()
  let array = JsonArray(values=@som.Vector())
  self.skip_white_space()
  if self.read_char(']') {
    return array
  }
  while true {
    self.skip_white_space()
    array.add_element(self.read_value())
    self.skip_white_space()
    if !self.read_char(',') {
      break
    }
  }
  if !self.read_char(']') {
    raise self.expected("',' or ']'")
  }
  array
}

///|
fn Parser::read_object(self : Parser) -> JsonValue raise ParseException {
  self.read()
  let object = JsonObject(
    names=@som.Vector(),
    values=@som.Vector(),
    table=HashIndexTable(),
  )
  self.skip_white_space()
  if self.read_char('}') {
    return object
  }
  while true {
    self.skip_white_space()
    let name = self.read_name()
    self.skip_white_space()
    if !self.read_char(':') {
      raise self.expected("':'")
    }
    self.skip_white_space()
    object.add_member(name, self.read_value())
    self.skip_white_space()
    if !self.read_char(',') {
      break
    }
  }
  if !self.read_char('}') {
    raise self.expected("',' or '}'")
  }
  object
}

///|
fn Parser::read_name(self : Parser) -> String raise ParseException {
  if !(self.current is Some('"')) {
    raise self.expected("name")
  }
  self.read_string_internal()
}

///|
fn Parser::read_null(self : Parser) -> JsonValue raise ParseException {
  self.read()
  self.read_required_char('u')
  self.read_required_char('l')
  self.read_required_char('l')
  json_null
}

///|
fn Parser::read_true(self : Parser) -> JsonValue raise ParseException {
  self.read()
  self.read_required_char('r')
  self.read_required_char('u')
  self.read_required_char('e')
  json_true
}

///|
fn Parser::read_false(self : Parser) -> JsonValue raise ParseException {
  self.read()
  self.read_required_char('a')
  self.read_required_char('l')
  self.read_required_char('s')
  self.read_required_char('e')
  json_false
}

///|
fn Parser::read_required_char(
  self : Parser,
  ch : UInt16,
) -> Unit raise ParseException {
  if !self.read_char(ch) {
    raise self.expected("'\{ch.unsafe_to_char()}'")
  }
}

///|
fn Parser::read_string(self : Parser) -> JsonValue raise ParseException {
  JsonString(string=self.read_string_internal())
}

///|
fn Parser::read_string_internal(self : Parser) -> String raise ParseException {
  self.read()
  self.start_capture()
  while !(self.current is Some('"')) {
    if self.current is Some('\\') {
      self.pause_capture()
      self.read_escape()
      self.start_capture()
    } else {
      self.read()
    }
  }
  let string = self.end_capture()
  self.read()
  string
}

///|
fn Parser::read_escape(self : Parser) -> Unit raise ParseException {
  self.read()
  self.capture_buffer += match self.current {
    Some('"') => "\""
    Some('/') => "/"
    Some('\\') => "\\"
    Some('b') => "\b"
    Some('f') => "\u{0c}"
    Some('n') => "\n"
    Some('r') => "\r"
    Some('t') => "\t"
    _ => raise self.expected("valid escape sequence")
  }
  self.read()
}

///|
fn Parser::read_number(self : Parser) -> JsonValue raise ParseException {
  self.start_capture()
  self.read_char('-') |> ignore
  let first_digit = self.current
  if !self.read_digit() {
    raise self.expected("digit")
  }
  if !(first_digit is Some('0')) {
    while self.read_digit() {

    }
  }
  self.read_fraction() |> ignore
  self.read_exponent() |> ignore
  JsonNumber(string=self.end_capture())
}

///|
fn Parser::read_fraction(self : Parser) -> Bool raise ParseException {
  if !self.read_char('.') {
    return false
  }
  if !self.read_digit() {
    raise self.expected("digit")
  }
  while self.read_digit() {

  }
  true
}

///|
fn Parser::read_exponent(self : Parser) -> Bool raise ParseException {
  if !self.read_char('e') && !self.read_char('E') {
    return false
  }
  if !self.read_char('+') {
    self.read_char('-') |> ignore
  }
  if !self.read_digit() {
    raise self.expected("digit")
  }
  while self.read_digit() {

  }
  true
}

///|
fn Parser::read_char(self : Parser, ch : UInt16) -> Bool {
  guard self.current is Some(current) && current == ch else { return false }
  self.read()
  true
}

///|
fn Parser::read_digit(self : Parser) -> Bool {
  if !self.is_digit() {
    return false
  }
  self.read()
  true
}

///|
fn Parser::skip_white_space(self : Parser) -> Unit {
  while self.is_white_space() {
    self.read()
  }
}

///|
fn Parser::read(self : Parser) -> Unit {
  if self.current is Some('\n') {
    self.line += 1
    self.column = 0
  }
  self.index += 1
  if self.index < self.input.length() {
    self.current = Some(self.input[self.index])
  } else {
    self.current = None
  }
}

///|
fn Parser::start_capture(self : Parser) -> Unit {
  self.capture_start = self.index
}

///|
fn Parser::captured(self : Parser) -> String {
  let end = if self.current is None { self.index } else { self.index - 1 }
  self.input[self.capture_start:end + 1].to_owned()
}

///|
fn Parser::pause_capture(self : Parser) -> Unit {
  self.capture_buffer += self.captured()
  self.capture_start = -1
}

///|
fn Parser::end_capture(self : Parser) -> String {
  let captured = if self.capture_buffer is "" {
    self.captured()
  } else {
    self.capture_buffer += self.captured()
    let captured = self.capture_buffer
    self.capture_buffer = ""
    captured
  }
  self.capture_start = -1
  captured
}

///|
fn Parser::expected(self : Parser, expected : String) -> ParseException {
  if self.is_end_of_text() {
    return self.error("Unexpected end of input")
  }
  self.error("Expected \{expected}")
}

///|
fn Parser::error(self : Parser, message : String) -> ParseException {
  ParseException(
    message~,
    offset=self.index,
    line=self.line,
    column=self.column - 1,
  )
}

///|
fn Parser::is_white_space(self : Parser) -> Bool {
  self.current is Some(' ' | '\t' | '\n' | '\r')
}

///|
fn Parser::is_digit(self : Parser) -> Bool {
  self.current is Some('0'..<='9')
}

///|
fn Parser::is_end_of_text(self : Parser) -> Bool {
  self.current is None
}

///|
struct Json {}

///|
fn Json::Json() -> Json {
  Json::{ }
}

///|
fn Json::benchmark(_self : Json) -> JsonValue {
  Parser(rap_benchmark_minified).parse() catch {
    ParseException(message~, offset~, line~, column~) =>
      fail_with("\{message} at \{line}:\{column} (offset \{offset})")
  }
}

///|
fn Json::verify_result(_self : Json, result : JsonValue) -> Bool {
  if !result.is_object() {
    return false
  }
  if !result.get("head").is_object() {
    return false
  }
  if !result.get("operations").is_array() {
    return false
  }
  result.get("operations").array_size() == 156
}

///|
impl Benchmark for Json with fn run_once(self) {
  self.verify_result(self.benchmark())
}
