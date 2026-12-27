use crate::benchmark::Benchmark;
use crate::som::Vector;

const RAP_BENCHMARK_MINIFIED: &str = include_str!("rap.json");

fn string_hash(s: &str) -> i32 {
    // this is not a proper hash, but sufficient for the benchmark,
    // and very portable!
    (s.len() as i32).wrapping_mul(1402589)
}

struct HashIndexTable {
    hash_table: [i32; 32], // must be a power of two
}

impl HashIndexTable {
    fn new() -> Self {
        HashIndexTable {
            hash_table: [0; 32],
        }
    }

    fn add(&mut self, name: &str, index: usize) {
        let slot = self.hash_slot_for(name);
        if index < 0xff {
            // increment by 1, 0 stands for empty
            self.hash_table[slot] = (index as i32 + 1) & 0xff;
        } else {
            self.hash_table[slot] = 0;
        }
    }

    fn get(&self, name: &str) -> i32 {
        let slot = self.hash_slot_for(name);
        // subtract 1, 0 stands for empty
        (self.hash_table[slot] & 0xff) - 1
    }

    fn hash_slot_for(&self, element: &str) -> usize {
        string_hash(element) as usize & (self.hash_table.len() - 1)
    }
}

#[allow(dead_code)] // the benchmark only parses numbers and strings, as upstream
enum JsonValue {
    Array(JsonArray),
    Literal(JsonLiteral),
    Number(String),
    Object(Box<JsonObject>),
    String(String),
}

impl JsonValue {
    fn is_object(&self) -> bool {
        matches!(self, JsonValue::Object(_))
    }

    fn is_array(&self) -> bool {
        matches!(self, JsonValue::Array(_))
    }

    fn as_object(&self) -> &JsonObject {
        match self {
            JsonValue::Object(object) => object,
            _ => panic!("Not an object"),
        }
    }

    fn as_array(&self) -> &JsonArray {
        match self {
            JsonValue::Array(array) => array,
            _ => panic!("Not an array"),
        }
    }
}

enum JsonLiteral {
    Null,
    True,
    False,
}

struct JsonArray {
    values: Vector<JsonValue>,
}

impl JsonArray {
    fn new() -> Self {
        JsonArray {
            values: Vector::new(),
        }
    }

    fn add(&mut self, value: JsonValue) {
        self.values.append(value);
    }

    fn size(&self) -> usize {
        self.values.size()
    }
}

struct JsonObject {
    names: Vector<String>,
    values: Vector<JsonValue>,
    table: HashIndexTable,
}

impl JsonObject {
    fn new() -> Self {
        JsonObject {
            names: Vector::new(),
            values: Vector::new(),
            table: HashIndexTable::new(),
        }
    }

    fn add(&mut self, name: String, value: JsonValue) {
        self.table.add(&name, self.names.size());
        self.names.append(name);
        self.values.append(value);
    }

    fn get(&self, name: &str) -> &JsonValue {
        &self.values.at(self.index_of(name)).expect("no such value")
    }

    fn index_of(&self, name: &str) -> usize {
        let index = self.table.get(name);
        if index != -1 && self.names.at(index as usize).is_some_and(|n| n == name) {
            return index as usize;
        }
        unimplemented!("not needed for benchmark")
    }
}

#[derive(Debug)]
#[allow(dead_code)] // the fields are only read when the error is reported
struct ParseException {
    message: String,
    offset: i32,
    line: i32,
    column: i32,
}

type ParseResult<T> = Result<T, ParseException>;

struct Parser<'a> {
    input: &'a str,
    index: i32,
    line: i32,
    capture_start: i32,
    column: i32,
    current: Option<u8>,
    capture_buffer: String,
}

impl<'a> Parser<'a> {
    fn new(input: &'a str) -> Self {
        Parser {
            input,
            index: -1,
            line: 1,
            capture_start: -1,
            column: 0,
            current: None,
            capture_buffer: String::new(),
        }
    }

    fn parse(&mut self) -> ParseResult<JsonValue> {
        self.read();
        self.skip_white_space();
        let result = self.read_value()?;
        self.skip_white_space();
        if !self.is_end_of_text() {
            return Err(self.error("Unexpected character"));
        }
        Ok(result)
    }

    fn read_value(&mut self) -> ParseResult<JsonValue> {
        match self.current {
            Some(b'n') => self.read_null(),
            Some(b't') => self.read_true(),
            Some(b'f') => self.read_false(),
            Some(b'"') => self.read_string(),
            Some(b'[') => self.read_array(),
            Some(b'{') => self.read_object(),
            Some(b'-' | b'0'..=b'9') => self.read_number(),
            _ => Err(self.expected("value")),
        }
    }

    fn read_array(&mut self) -> ParseResult<JsonValue> {
        self.read();
        let mut array = JsonArray::new();
        self.skip_white_space();
        if self.read_char(b']') {
            return Ok(JsonValue::Array(array));
        }
        loop {
            self.skip_white_space();
            array.add(self.read_value()?);
            self.skip_white_space();
            if !self.read_char(b',') {
                break;
            }
        }
        if !self.read_char(b']') {
            return Err(self.expected("',' or ']'"));
        }
        Ok(JsonValue::Array(array))
    }

    fn read_object(&mut self) -> ParseResult<JsonValue> {
        self.read();
        let mut object = Box::new(JsonObject::new());
        self.skip_white_space();
        if self.read_char(b'}') {
            return Ok(JsonValue::Object(object));
        }
        loop {
            self.skip_white_space();
            let name = self.read_name()?;
            self.skip_white_space();
            if !self.read_char(b':') {
                return Err(self.expected("':'"));
            }
            self.skip_white_space();
            object.add(name, self.read_value()?);
            self.skip_white_space();
            if !self.read_char(b',') {
                break;
            }
        }
        if !self.read_char(b'}') {
            return Err(self.expected("',' or '}'"));
        }
        Ok(JsonValue::Object(object))
    }

    fn read_name(&mut self) -> ParseResult<String> {
        if self.current != Some(b'"') {
            return Err(self.expected("name"));
        }
        self.read_string_internal()
    }

    fn read_null(&mut self) -> ParseResult<JsonValue> {
        self.read();
        self.read_required_char(b'u')?;
        self.read_required_char(b'l')?;
        self.read_required_char(b'l')?;
        Ok(JsonValue::Literal(JsonLiteral::Null))
    }

    fn read_true(&mut self) -> ParseResult<JsonValue> {
        self.read();
        self.read_required_char(b'r')?;
        self.read_required_char(b'u')?;
        self.read_required_char(b'e')?;
        Ok(JsonValue::Literal(JsonLiteral::True))
    }

    fn read_false(&mut self) -> ParseResult<JsonValue> {
        self.read();
        self.read_required_char(b'a')?;
        self.read_required_char(b'l')?;
        self.read_required_char(b's')?;
        self.read_required_char(b'e')?;
        Ok(JsonValue::Literal(JsonLiteral::False))
    }

    fn read_required_char(&mut self, ch: u8) -> ParseResult<()> {
        if !self.read_char(ch) {
            return Err(self.expected(&format!("'{}'", ch as char)));
        }
        Ok(())
    }

    fn read_string(&mut self) -> ParseResult<JsonValue> {
        Ok(JsonValue::String(self.read_string_internal()?))
    }

    fn read_string_internal(&mut self) -> ParseResult<String> {
        self.read();
        self.start_capture();
        while self.current != Some(b'"') {
            if self.current == Some(b'\\') {
                self.pause_capture();
                self.read_escape()?;
                self.start_capture();
            } else {
                self.read();
            }
        }
        let string = self.end_capture();
        self.read();
        Ok(string)
    }

    fn read_escape(&mut self) -> ParseResult<()> {
        self.read();
        let ch = match self.current {
            Some(ch @ (b'"' | b'/' | b'\\')) => ch as char,
            Some(b'b') => '\u{8}',
            Some(b'f') => '\u{c}',
            Some(b'n') => '\n',
            Some(b'r') => '\r',
            Some(b't') => '\t',
            _ => return Err(self.expected("valid escape sequence")),
        };
        self.capture_buffer.push(ch);
        self.read();
        Ok(())
    }

    fn read_number(&mut self) -> ParseResult<JsonValue> {
        self.start_capture();
        self.read_char(b'-');
        let first_digit = self.current;
        if !self.read_digit() {
            return Err(self.expected("digit"));
        }
        if first_digit != Some(b'0') {
            while self.read_digit() {}
        }
        self.read_fraction()?;
        self.read_exponent()?;
        Ok(JsonValue::Number(self.end_capture()))
    }

    fn read_fraction(&mut self) -> ParseResult<bool> {
        if !self.read_char(b'.') {
            return Ok(false);
        }
        if !self.read_digit() {
            return Err(self.expected("digit"));
        }
        while self.read_digit() {}
        Ok(true)
    }

    fn read_exponent(&mut self) -> ParseResult<bool> {
        if !self.read_char(b'e') && !self.read_char(b'E') {
            return Ok(false);
        }
        if !self.read_char(b'+') {
            self.read_char(b'-');
        }
        if !self.read_digit() {
            return Err(self.expected("digit"));
        }
        while self.read_digit() {}
        Ok(true)
    }

    fn read_char(&mut self, ch: u8) -> bool {
        if self.current != Some(ch) {
            return false;
        }
        self.read();
        true
    }

    fn read_digit(&mut self) -> bool {
        if !self.is_digit() {
            return false;
        }
        self.read();
        true
    }

    fn skip_white_space(&mut self) {
        while self.is_white_space() {
            self.read();
        }
    }

    fn read(&mut self) {
        if self.current == Some(b'\n') {
            self.line += 1;
            self.column = 0;
        }
        self.index += 1;
        self.current = self.input.as_bytes().get(self.index as usize).copied();
    }

    fn start_capture(&mut self) {
        self.capture_start = self.index;
    }

    /// The input from the start of the capture up to the current character.
    fn captured_input(&self) -> &'a str {
        let end = if self.current.is_none() {
            self.index
        } else {
            self.index - 1
        };
        let end = (end + 1).min(self.input.len() as i32);
        &self.input[self.capture_start as usize..end as usize]
    }

    fn pause_capture(&mut self) {
        let captured = self.captured_input();
        self.capture_buffer.push_str(captured);
        self.capture_start = -1;
    }

    fn end_capture(&mut self) -> String {
        let input = self.captured_input();
        let captured = if self.capture_buffer.is_empty() {
            input.to_string()
        } else {
            self.capture_buffer.push_str(input);
            std::mem::take(&mut self.capture_buffer)
        };
        self.capture_start = -1;
        captured
    }

    fn expected(&self, expected: &str) -> ParseException {
        if self.is_end_of_text() {
            return self.error("Unexpected end of input");
        }
        self.error(&format!("Expected {expected}"))
    }

    fn error(&self, message: &str) -> ParseException {
        let column = self.column - 1;
        ParseException {
            message: format!("{message} at {}:{column}", self.line),
            offset: self.index,
            line: self.line,
            column,
        }
    }

    fn is_white_space(&self) -> bool {
        matches!(self.current, Some(b' ' | b'\t' | b'\n' | b'\r'))
    }

    fn is_digit(&self) -> bool {
        matches!(self.current, Some(b'0'..=b'9'))
    }

    fn is_end_of_text(&self) -> bool {
        self.current.is_none()
    }
}

pub struct Json;

/// Keeps the type of the parsed document private to this module.
pub struct Document(JsonValue);

impl Benchmark for Json {
    type Output = Document;

    fn benchmark(&mut self) -> Document {
        Document(Parser::new(RAP_BENCHMARK_MINIFIED).parse().unwrap())
    }

    fn verify_result(&self, Document(result): Document) -> bool {
        if !result.is_object() {
            return false;
        }
        if !result.as_object().get("head").is_object() {
            return false;
        }
        if !result.as_object().get("operations").is_array() {
            return false;
        }
        result.as_object().get("operations").as_array().size() == 156
    }
}
