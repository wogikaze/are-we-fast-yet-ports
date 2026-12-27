const std = @import("std");
const Allocator = std.mem.Allocator;
const fatal = std.process.fatal;
const mem = @import("mem.zig");
const Vector = @import("som.zig").Vector;

const rap_benchmark_minified = @embedFile("rap.json");

const HashIndexTable = struct {
    hash_table: [32]i32 = @splat(0), // must be a power of two

    fn add(self: *HashIndexTable, name: []const u8, index: usize) void {
        const slot = self.hashSlotFor(name);
        if (index < 0xff) {
            // increment by 1, 0 stands for empty
            self.hash_table[slot] = @intCast((index + 1) & 0xff);
        } else {
            self.hash_table[slot] = 0;
        }
    }

    fn get(self: *const HashIndexTable, name: []const u8) i32 {
        const slot = self.hashSlotFor(name);
        // subtract 1, 0 stands for empty
        return (self.hash_table[slot] & 0xff) - 1;
    }

    fn stringHash(s: []const u8) usize {
        // this is not a proper hash, but sufficient for the benchmark,
        // and very portable!
        return s.len * 1402589;
    }

    fn hashSlotFor(self: *const HashIndexTable, element: []const u8) usize {
        return stringHash(element) & (self.hash_table.len - 1);
    }
};

const JsonValue = union(enum) {
    array: *JsonArray,
    literal: *const JsonLiteral,
    number: *JsonNumber,
    object: *JsonObject,
    string: *JsonString,

    fn isObject(self: JsonValue) bool {
        return self == .object;
    }

    fn isArray(self: JsonValue) bool {
        return self == .array;
    }

    fn asObject(self: JsonValue) *JsonObject {
        return switch (self) {
            .object => |object| object,
            else => fatal("Not an object: {t}", .{self}),
        };
    }

    fn asArray(self: JsonValue) *JsonArray {
        return switch (self) {
            .array => |array| array,
            else => fatal("Not an array: {t}", .{self}),
        };
    }
};

const JsonArray = struct {
    values: Vector(JsonValue) = .empty,

    fn add(self: *JsonArray, gpa: Allocator, value: JsonValue) void {
        self.values.append(gpa, value);
    }

    fn size(self: *const JsonArray) usize {
        return self.values.size();
    }
};

const JsonLiteral = struct {
    value: []const u8,

    const null_: JsonLiteral = .{ .value = "null" };
    const true_: JsonLiteral = .{ .value = "true" };
    const false_: JsonLiteral = .{ .value = "false" };
};

const JsonNumber = struct {
    string: []const u8,
};

const JsonString = struct {
    string: []const u8,
};

const JsonObject = struct {
    names: Vector([]const u8) = .empty,
    values: Vector(JsonValue) = .empty,
    table: HashIndexTable = .{},

    fn add(self: *JsonObject, gpa: Allocator, name: []const u8, value: JsonValue) void {
        self.table.add(name, self.names.size());
        self.names.append(gpa, name);
        self.values.append(gpa, value);
    }

    fn get(self: *const JsonObject, name: []const u8) ?JsonValue {
        return self.values.at(self.indexOf(name));
    }

    fn indexOf(self: *const JsonObject, name: []const u8) usize {
        const index = self.table.get(name);
        if (index != -1) {
            const i: usize = @intCast(index);
            if (self.names.at(i)) |found| {
                if (std.mem.eql(u8, name, found)) return i;
            }
        }
        fatal("not implemented", .{}); // Not needed for benchmark
    }
};

const Parser = struct {
    const Error = error{ParseException};

    gpa: Allocator,
    input: []const u8,
    /// Wraps around to 0 on the first read, upstream starts at -1.
    index: usize = std.math.maxInt(usize),
    line: i32 = 1,
    column: i32 = 0,
    capture_start: usize = 0,
    capture_buffer: []const u8 = "",
    /// null at the end of the text
    current: ?u8 = null,

    fn parse(self: *Parser) Error!JsonValue {
        self.read();
        self.skipWhiteSpace();
        const result = try self.readValue();
        self.skipWhiteSpace();
        if (!self.isEndOfText()) return self.fail("Unexpected character");
        return result;
    }

    fn readValue(self: *Parser) Error!JsonValue {
        const current = self.current orelse return self.expected("value");
        return switch (current) {
            'n' => self.readNull(),
            't' => self.readTrue(),
            'f' => self.readFalse(),
            '"' => self.readString(),
            '[' => self.readArray(),
            '{' => self.readObject(),
            '-', '0'...'9' => self.readNumber(),
            else => self.expected("value"),
        };
    }

    fn readArray(self: *Parser) Error!JsonValue {
        self.read();
        const array = mem.new(self.gpa, JsonArray{});
        self.skipWhiteSpace();
        if (self.readChar(']')) return .{ .array = array };
        while (true) {
            self.skipWhiteSpace();
            array.add(self.gpa, try self.readValue());
            self.skipWhiteSpace();
            if (!self.readChar(',')) break;
        }
        if (!self.readChar(']')) return self.expected("',' or ']'");
        return .{ .array = array };
    }

    fn readObject(self: *Parser) Error!JsonValue {
        self.read();
        const object = mem.new(self.gpa, JsonObject{});
        self.skipWhiteSpace();
        if (self.readChar('}')) return .{ .object = object };
        while (true) {
            self.skipWhiteSpace();
            const name = try self.readName();
            self.skipWhiteSpace();
            if (!self.readChar(':')) return self.expected("':'");
            self.skipWhiteSpace();
            object.add(self.gpa, name, try self.readValue());
            self.skipWhiteSpace();
            if (!self.readChar(',')) break;
        }
        if (!self.readChar('}')) return self.expected("',' or '}'");
        return .{ .object = object };
    }

    fn readName(self: *Parser) Error![]const u8 {
        if (self.current != '"') return self.expected("name");
        return self.readStringInternal();
    }

    fn readNull(self: *Parser) Error!JsonValue {
        self.read();
        try self.readRequiredChar('u');
        try self.readRequiredChar('l');
        try self.readRequiredChar('l');
        return .{ .literal = &JsonLiteral.null_ };
    }

    fn readTrue(self: *Parser) Error!JsonValue {
        self.read();
        try self.readRequiredChar('r');
        try self.readRequiredChar('u');
        try self.readRequiredChar('e');
        return .{ .literal = &JsonLiteral.true_ };
    }

    fn readFalse(self: *Parser) Error!JsonValue {
        self.read();
        try self.readRequiredChar('a');
        try self.readRequiredChar('l');
        try self.readRequiredChar('s');
        try self.readRequiredChar('e');
        return .{ .literal = &JsonLiteral.false_ };
    }

    fn readRequiredChar(self: *Parser, ch: u8) Error!void {
        if (!self.readChar(ch)) return self.expected(&.{ '\'', ch, '\'' });
    }

    fn readString(self: *Parser) Error!JsonValue {
        const string = try self.readStringInternal();
        return .{ .string = mem.new(self.gpa, JsonString{ .string = string }) };
    }

    fn readStringInternal(self: *Parser) Error![]const u8 {
        self.read();
        self.startCapture();
        while (self.current != '"') {
            // Upstream never leaves this loop on an unterminated string.
            const current = self.current orelse return self.expected("'\"'");
            if (current == '\\') {
                self.pauseCapture();
                try self.readEscape();
                self.startCapture();
            } else {
                self.read();
            }
        }
        const string = self.endCapture();
        self.read();
        return string;
    }

    fn readEscape(self: *Parser) Error!void {
        self.read();
        const current = self.current orelse return self.expected("valid escape sequence");
        const char: u8 = switch (current) {
            '"', '/', '\\' => current,
            'b' => 0x08,
            'f' => 0x0c,
            'n' => '\n',
            'r' => '\r',
            't' => '\t',
            else => return self.expected("valid escape sequence"),
        };
        self.appendToBuffer(&.{char});
        self.read();
    }

    fn readNumber(self: *Parser) Error!JsonValue {
        self.startCapture();
        _ = self.readChar('-');
        const first_digit = self.current;
        if (!self.readDigit()) return self.expected("digit");
        if (first_digit != '0') {
            while (self.readDigit()) {}
        }
        _ = try self.readFraction();
        _ = try self.readExponent();
        return .{ .number = mem.new(self.gpa, JsonNumber{ .string = self.endCapture() }) };
    }

    fn readFraction(self: *Parser) Error!bool {
        if (!self.readChar('.')) return false;
        if (!self.readDigit()) return self.expected("digit");
        while (self.readDigit()) {}
        return true;
    }

    fn readExponent(self: *Parser) Error!bool {
        if (!self.readChar('e') and !self.readChar('E')) return false;
        if (!self.readChar('+')) _ = self.readChar('-');
        if (!self.readDigit()) return self.expected("digit");
        while (self.readDigit()) {}
        return true;
    }

    fn readChar(self: *Parser, ch: u8) bool {
        if (self.current != ch) return false;
        self.read();
        return true;
    }

    fn readDigit(self: *Parser) bool {
        if (!self.isDigit()) return false;
        self.read();
        return true;
    }

    fn skipWhiteSpace(self: *Parser) void {
        while (self.isWhiteSpace()) self.read();
    }

    fn read(self: *Parser) void {
        if (self.current == '\n') {
            self.line += 1;
            self.column = 0;
        }
        self.index +%= 1;
        self.current = if (self.index < self.input.len) self.input[self.index] else null;
    }

    fn startCapture(self: *Parser) void {
        self.capture_start = self.index;
    }

    /// The text from the start of the capture up to the current character.
    fn captured(self: *const Parser) []const u8 {
        return self.input[self.capture_start..@min(self.index, self.input.len)];
    }

    fn pauseCapture(self: *Parser) void {
        self.appendToBuffer(self.captured());
    }

    fn endCapture(self: *Parser) []const u8 {
        if (self.capture_buffer.len == 0) {
            return self.gpa.dupe(u8, self.captured()) catch mem.outOfMemory();
        }
        self.appendToBuffer(self.captured());
        const result = self.capture_buffer;
        self.capture_buffer = "";
        return result;
    }

    fn appendToBuffer(self: *Parser, text: []const u8) void {
        self.capture_buffer =
            std.mem.concat(self.gpa, u8, &.{ self.capture_buffer, text }) catch mem.outOfMemory();
    }

    fn expected(self: *const Parser, what: []const u8) Error {
        if (self.isEndOfText()) return self.fail("Unexpected end of input");
        std.log.err("Expected {s} at {d}:{d}", .{ what, self.line, self.column - 1 });
        return error.ParseException;
    }

    fn fail(self: *const Parser, message: []const u8) Error {
        std.log.err("{s} at {d}:{d}", .{ message, self.line, self.column - 1 });
        return error.ParseException;
    }

    fn isWhiteSpace(self: *const Parser) bool {
        const current = self.current orelse return false;
        return switch (current) {
            ' ', '\t', '\n', '\r' => true,
            else => false,
        };
    }

    fn isDigit(self: *const Parser) bool {
        const current = self.current orelse return false;
        return switch (current) {
            '0'...'9' => true,
            else => false,
        };
    }

    fn isEndOfText(self: *const Parser) bool {
        return self.current == null;
    }
};

pub const Json = struct {
    arena: std.heap.ArenaAllocator,

    pub fn init() Json {
        return .{ .arena = mem.newArena() };
    }

    pub fn benchmark(self: *Json) JsonValue {
        _ = self.arena.reset(.retain_capacity);
        var parser: Parser = .{ .gpa = self.arena.allocator(), .input = rap_benchmark_minified };
        return parser.parse() catch fatal("the benchmark text does not parse", .{});
    }

    pub fn verifyResult(_: *Json, result: JsonValue) bool {
        if (!result.isObject()) return false;
        if (!result.asObject().get("head").?.isObject()) return false;
        if (!result.asObject().get("operations").?.isArray()) return false;
        return result.asObject().get("operations").?.asArray().size() == 156;
    }
};
