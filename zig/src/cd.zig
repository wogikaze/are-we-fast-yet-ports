const std = @import("std");
const Allocator = std.mem.Allocator;
const mem = @import("mem.zig");
const Vector = @import("som.zig").Vector;

const Vector2D = struct {
    x: f64,
    y: f64,

    fn plus(self: Vector2D, other: Vector2D) Vector2D {
        return .{ .x = self.x + other.x, .y = self.y + other.y };
    }

    fn minus(self: Vector2D, other: Vector2D) Vector2D {
        return .{ .x = self.x - other.x, .y = self.y - other.y };
    }

    fn compareNumbers(a: f64, b: f64) i32 {
        if (a == b) return 0;
        if (a < b) return -1;
        if (a > b) return 1;

        // We say that NaN is smaller than non-NaN.
        if (a == a) return 1;
        return -1;
    }

    fn compareTo(self: Vector2D, other: Vector2D) i32 {
        const result = compareNumbers(self.x, other.x);
        if (result != 0) return result;
        return compareNumbers(self.y, other.y);
    }
};

const Vector3D = struct {
    x: f64,
    y: f64,
    z: f64,

    fn plus(self: Vector3D, other: Vector3D) Vector3D {
        return .{ .x = self.x + other.x, .y = self.y + other.y, .z = self.z + other.z };
    }

    fn minus(self: Vector3D, other: Vector3D) Vector3D {
        return .{ .x = self.x - other.x, .y = self.y - other.y, .z = self.z - other.z };
    }

    fn dot(self: Vector3D, other: Vector3D) f64 {
        return self.x * other.x + self.y * other.y + self.z * other.z;
    }

    fn squaredMagnitude(self: Vector3D) f64 {
        return self.dot(self);
    }

    fn magnitude(self: Vector3D) f64 {
        return @sqrt(self.squaredMagnitude());
    }

    fn times(self: Vector3D, amount: f64) Vector3D {
        return .{ .x = self.x * amount, .y = self.y * amount, .z = self.z * amount };
    }
};

/// `K` needs a method `compareTo`.
fn RedBlackTree(comptime K: type, comptime V: type) type {
    return struct {
        const Self = @This();

        const Color = enum { red, black };

        const Entry = struct {
            key: K,
            value: V,
        };

        const InsertResult = struct {
            is_new_entry: bool,
            new_node: ?*Node,
            old_value: ?V,
        };

        const Node = struct {
            key: K,
            value: V,
            left: ?*Node = null,
            right: ?*Node = null,
            parent: ?*Node = null,
            color: Color = .red,

            fn successor(self: *Node) ?*Node {
                var x = self;
                if (x.right) |right| return treeMinimum(right);

                var y = x.parent;
                while (y) |node| {
                    if (x != node.right) break;
                    x = node;
                    y = node.parent;
                }
                return y;
            }
        };

        root: ?*Node = null,

        fn treeMinimum(x: *Node) *Node {
            var current = x;
            while (current.left) |left| current = left;
            return current;
        }

        fn isRed(node: ?*Node) bool {
            return if (node) |n| n.color == .red else false;
        }

        fn put(self: *Self, gpa: Allocator, key: K, value: V) ?V {
            const insertion_result = self.treeInsert(gpa, key, value);
            if (!insertion_result.is_new_entry) return insertion_result.old_value;

            var x = insertion_result.new_node.?;

            while (x != self.root and x.parent.?.color == .red) {
                if (x.parent == x.parent.?.parent.?.left) {
                    const y = x.parent.?.parent.?.right;
                    if (isRed(y)) {
                        // Case 1
                        x.parent.?.color = .black;
                        y.?.color = .black;
                        x.parent.?.parent.?.color = .red;
                        x = x.parent.?.parent.?;
                    } else {
                        if (x == x.parent.?.right) {
                            // Case 2
                            x = x.parent.?;
                            self.leftRotate(x);
                        }
                        // Case 3
                        x.parent.?.color = .black;
                        x.parent.?.parent.?.color = .red;
                        self.rightRotate(x.parent.?.parent.?);
                    }
                } else {
                    // Same as "then" clause with "right" and "left" exchanged.
                    const y = x.parent.?.parent.?.left;
                    if (isRed(y)) {
                        // Case 1
                        x.parent.?.color = .black;
                        y.?.color = .black;
                        x.parent.?.parent.?.color = .red;
                        x = x.parent.?.parent.?;
                    } else {
                        if (x == x.parent.?.left) {
                            // Case 2
                            x = x.parent.?;
                            self.rightRotate(x);
                        }
                        // Case 3
                        x.parent.?.color = .black;
                        x.parent.?.parent.?.color = .red;
                        self.leftRotate(x.parent.?.parent.?);
                    }
                }
            }

            self.root.?.color = .black;
            return null;
        }

        fn remove(self: *Self, key: K) ?V {
            const z = self.findNode(key) orelse return null;

            // Y is the node to be unlinked from the tree.
            const y = if (z.left == null or z.right == null) z else z.successor().?;

            // X is the child of y which might potentially replace y in the tree. X might be null at
            // this point.
            const x = y.left orelse y.right;
            const x_parent = y.parent;
            if (x) |node| node.parent = y.parent;

            if (y.parent) |parent| {
                if (y == parent.left) parent.left = x else parent.right = x;
            } else {
                self.root = x;
            }

            if (y != z) {
                if (y.color == .black) self.removeFixup(x, x_parent);

                y.parent = z.parent;
                y.color = z.color;
                y.left = z.left;
                y.right = z.right;

                if (z.left) |left| left.parent = y;
                if (z.right) |right| right.parent = y;
                if (z.parent) |parent| {
                    if (parent.left == z) parent.left = y else parent.right = y;
                } else {
                    self.root = y;
                }
            } else if (y.color == .black) {
                self.removeFixup(x, x_parent);
            }

            return z.value;
        }

        fn get(self: *const Self, key: K) ?V {
            const node = self.findNode(key) orelse return null;
            return node.value;
        }

        /// Stands in for upstream's `forEach`.
        fn iterator(self: *const Self) Iterator {
            return .{ .current = if (self.root) |root| treeMinimum(root) else null };
        }

        const Iterator = struct {
            current: ?*Node,

            fn next(it: *Iterator) ?Entry {
                const node = it.current orelse return null;
                it.current = node.successor();
                return .{ .key = node.key, .value = node.value };
            }
        };

        fn findNode(self: *const Self, key: K) ?*Node {
            var current = self.root;
            while (current) |node| {
                const comparison_result = key.compareTo(node.key);
                if (comparison_result == 0) return node;
                current = if (comparison_result < 0) node.left else node.right;
            }
            return null;
        }

        fn treeInsert(self: *Self, gpa: Allocator, key: K, value: V) InsertResult {
            var y: ?*Node = null;
            var x = self.root;
            while (x) |node| {
                y = node;
                const comparison_result = key.compareTo(node.key);
                if (comparison_result < 0) {
                    x = node.left;
                } else if (comparison_result > 0) {
                    x = node.right;
                } else {
                    const old_value = node.value;
                    node.value = value;
                    return .{ .is_new_entry = false, .new_node = null, .old_value = old_value };
                }
            }

            const z = mem.new(gpa, Node{ .key = key, .value = value });
            z.parent = y;
            if (y) |parent| {
                if (key.compareTo(parent.key) < 0) parent.left = z else parent.right = z;
            } else {
                self.root = z;
            }
            return .{ .is_new_entry = true, .new_node = z, .old_value = null };
        }

        fn leftRotate(self: *Self, x: *Node) void {
            const y = x.right.?;

            // Turn y's left subtree into x's right subtree.
            x.right = y.left;
            if (y.left) |left| left.parent = x;

            // Link x's parent to y.
            y.parent = x.parent;
            if (x.parent) |parent| {
                if (x == parent.left) parent.left = y else parent.right = y;
            } else {
                self.root = y;
            }

            // Put x on y's left.
            y.left = x;
            x.parent = y;
        }

        fn rightRotate(self: *Self, y: *Node) void {
            const x = y.left.?;

            // Turn x's right subtree into y's left subtree.
            y.left = x.right;
            if (x.right) |right| right.parent = y;

            // Link y's parent to x;
            x.parent = y.parent;
            if (y.parent) |parent| {
                if (y == parent.left) parent.left = x else parent.right = x;
            } else {
                self.root = x;
            }

            x.right = y;
            y.parent = x;
        }

        fn removeFixup(self: *Self, x_start: ?*Node, x_parent_start: ?*Node) void {
            var x = x_start;
            var x_parent = x_parent_start;
            while (x != self.root and !isRed(x)) {
                const parent = x_parent.?;
                if (x == parent.left) {
                    // Note: the text points out that w cannot be null. The reason is not obvious from
                    // simply looking at the code; it comes about from the properties of the red-black
                    // tree.
                    var w = parent.right.?;
                    if (w.color == .red) {
                        // Case 1
                        w.color = .black;
                        parent.color = .red;
                        self.leftRotate(parent);
                        w = parent.right.?;
                    }
                    if (!isRed(w.left) and !isRed(w.right)) {
                        // Case 2
                        w.color = .red;
                        x = parent;
                        x_parent = parent.parent;
                    } else {
                        if (!isRed(w.right)) {
                            // Case 3
                            w.left.?.color = .black;
                            w.color = .red;
                            self.rightRotate(w);
                            w = parent.right.?;
                        }
                        // Case 4
                        w.color = parent.color;
                        parent.color = .black;
                        if (w.right) |right| right.color = .black;
                        self.leftRotate(parent);
                        x = self.root;
                        x_parent = x.?.parent;
                    }
                } else {
                    // Same as "then" clause with "right" and "left" exchanged.
                    var w = parent.left.?;
                    if (w.color == .red) {
                        // Case 1
                        w.color = .black;
                        parent.color = .red;
                        self.rightRotate(parent);
                        w = parent.left.?;
                    }
                    if (!isRed(w.right) and !isRed(w.left)) {
                        // Case 2
                        w.color = .red;
                        x = parent;
                        x_parent = parent.parent;
                    } else {
                        if (!isRed(w.left)) {
                            // Case 3
                            w.right.?.color = .black;
                            w.color = .red;
                            self.leftRotate(w);
                            w = parent.left.?;
                        }
                        // Case 4
                        w.color = parent.color;
                        parent.color = .black;
                        if (w.left) |left| left.color = .black;
                        self.rightRotate(parent);
                        x = self.root;
                        x_parent = x.?.parent;
                    }
                }
            }
            if (x) |node| node.color = .black;
        }
    };
}

const CallSign = struct {
    value: i32,

    fn compareTo(self: *const CallSign, other: *const CallSign) i32 {
        return if (self.value == other.value) 0 else if (self.value < other.value) -1 else 1;
    }
};

const Collision = struct {
    aircraft_a: *const CallSign,
    aircraft_b: *const CallSign,
    position: Vector3D,
};

const min_x = 0.0;
const min_y = 0.0;
const max_x = 1000.0;
const max_y = 1000.0;
const min_z = 0.0;
const max_z = 10.0;
const proximity_radius: f64 = 1.0;
const good_voxel_size: f64 = proximity_radius * 2.0;

const Motion = struct {
    callsign: *const CallSign,
    pos_one: Vector3D,
    pos_two: Vector3D,

    fn delta(self: *const Motion) Vector3D {
        return self.pos_two.minus(self.pos_one);
    }

    fn findIntersection(self: *const Motion, other: *const Motion) ?Vector3D {
        const init1 = self.pos_one;
        const init2 = other.pos_one;
        const vec1 = self.delta();
        const vec2 = other.delta();
        const radius = proximity_radius;

        // this test is not geometrical 3-d intersection test, it takes the fact that the aircraft move
        // into account ; so it is more like a 4d test
        // (it assumes that both of the aircraft have a constant speed over the tested interval)

        // we thus have two points,
        // each of them moving on its line segment at constant speed ; we are looking
        // for times when the distance between these two points is smaller than r

        // vec1 is vector of aircraft 1
        // vec2 is vector of aircraft 2

        // a = (V2 - V1)^T * (V2 - V1)
        const a = vec2.minus(vec1).squaredMagnitude();

        if (a != 0.0) {
            // we are first looking for instances of time when the planes are exactly r from each other
            // at least one plane is moving ; if the planes are moving in parallel,
            // they do not have constant speed

            // if the planes are moving in parallel, then
            //   if the faster starts behind the slower, we can have 2, 1, or 0 solutions
            //   if the faster plane starts in front of the slower, we can have 0 or 1 solutions

            // if the planes are not moving in parallel, then

            // point P1 = I1 + vV1
            // point P2 = I2 + vV2
            //   - looking for v, such that dist(P1,P2) = || P1 - P2 || = r

            // it follows that || P1 - P2 || = sqrt( < P1-P2, P1-P2 > )
            //   0 = -r^2 + < P1 - P2, P1 - P2 >
            //  from properties of dot product
            //   0 = -r^2 + <I1-I2,I1-I2> + v * 2<I1-I2, V1-V2> + v^2 *<V1-V2,V1-V2>
            //   so we calculate a, b, c - and solve the quadratic equation
            //   0 = c + bv + av^2

            // b = 2 * <I1-I2, V1-V2>
            const b = 2.0 * init1.minus(init2).dot(vec1.minus(vec2));

            // c = -r^2 + (I2 - I1)^T * (I2 - I1)
            const c = -radius * radius + init2.minus(init1).squaredMagnitude();

            const discr = b * b - 4.0 * a * c;
            if (discr < 0.0) return null;

            const v1 = (-b - @sqrt(discr)) / (2.0 * a);
            const v2 = (-b + @sqrt(discr)) / (2.0 * a);

            if (v1 <= v2 and
                ((v1 <= 1.0 and 1.0 <= v2) or (v1 <= 0.0 and 0.0 <= v2) or (0.0 <= v1 and v2 <= 1.0)))
            {
                // Pick a good "time" at which to report the collision.
                const v = if (v1 <= 0.0)
                    // The collision started before this frame. Report it at the start of the frame.
                    0.0
                else
                    // The collision started during this frame. Report it at that moment.
                    v1;

                const result1 = init1.plus(vec1.times(v));
                const result2 = init2.plus(vec2.times(v));

                const result = result1.plus(result2).times(0.5);
                if (result.x >= min_x and
                    result.x <= max_x and
                    result.y >= min_y and
                    result.y <= max_y and
                    result.z >= min_z and
                    result.z <= max_z)
                {
                    return result;
                }
            }

            return null;
        }

        // the planes have the same speeds and are moving in parallel (or they are not moving at all)
        // they  thus have the same distance all the time ; we calculate it from the initial point

        // dist = || i2 - i1 || = sqrt(  ( i2 - i1 )^T * ( i2 - i1 ) )
        const dist = init2.minus(init1).magnitude();
        if (dist <= radius) return init1.plus(init2).times(0.5);

        return null;
    }
};

const VoxelMap = RedBlackTree(Vector2D, *Vector(*Motion));

fn isInVoxel(voxel: Vector2D, motion: *const Motion) bool {
    if (voxel.x > max_x or voxel.x < min_x or voxel.y > max_y or voxel.y < min_y) return false;

    const init = motion.pos_one;
    const fin = motion.pos_two;

    const v_s = good_voxel_size;
    const r = proximity_radius / 2.0;

    const v_x = voxel.x;
    const x0 = init.x;
    const xv = fin.x - init.x;

    const v_y = voxel.y;
    const y0 = init.y;
    const yv = fin.y - init.y;

    var low_x = (v_x - r - x0) / xv;
    var high_x = (v_x + v_s + r - x0) / xv;

    if (xv < 0.0) {
        const tmp = low_x;
        low_x = high_x;
        high_x = tmp;
    }

    var low_y = (v_y - r - y0) / yv;
    var high_y = (v_y + v_s + r - y0) / yv;

    if (yv < 0.0) {
        const tmp = low_y;
        low_y = high_y;
        high_y = tmp;
    }

    return ((xv == 0.0 and v_x <= x0 + r and x0 - r <= v_x + v_s) or // no motion in x
        (low_x <= 1.0 and 1.0 <= high_x) or
        (low_x <= 0.0 and 0.0 <= high_x) or
        (0.0 <= low_x and high_x <= 1.0)) and
        ((yv == 0.0 and v_y <= y0 + r and y0 - r <= v_y + v_s) or // no motion in y
            (low_y <= 1.0 and 1.0 <= high_y) or
            (low_y <= 0.0 and 0.0 <= high_y) or
            (0.0 <= low_y and high_y <= 1.0)) and
        (xv == 0.0 or
            yv == 0.0 or // no motion in x or y or both
            (low_y <= high_x and high_x <= high_y) or
            (low_y <= low_x and low_x <= high_y) or
            (low_x <= low_y and high_y <= high_x));
}

fn putIntoMap(gpa: Allocator, voxel_map: *VoxelMap, voxel: Vector2D, motion: *Motion) void {
    const vec = voxel_map.get(voxel) orelse vec: {
        const vec = mem.new(gpa, Vector(*Motion).empty);
        _ = voxel_map.put(gpa, voxel, vec);
        break :vec vec;
    };
    vec.append(gpa, motion);
}

const horizontal: Vector2D = .{ .x = good_voxel_size, .y = 0.0 };
const vertical: Vector2D = .{ .x = 0.0, .y = good_voxel_size };

fn recurse(
    gpa: Allocator,
    voxel_map: *VoxelMap,
    seen: *RedBlackTree(Vector2D, bool),
    next_voxel: Vector2D,
    motion: *Motion,
) void {
    if (!isInVoxel(next_voxel, motion)) return;
    if (seen.put(gpa, next_voxel, true) != null) return;

    putIntoMap(gpa, voxel_map, next_voxel, motion);

    recurse(gpa, voxel_map, seen, next_voxel.minus(horizontal), motion);
    recurse(gpa, voxel_map, seen, next_voxel.plus(horizontal), motion);
    recurse(gpa, voxel_map, seen, next_voxel.minus(vertical), motion);
    recurse(gpa, voxel_map, seen, next_voxel.plus(vertical), motion);
    recurse(gpa, voxel_map, seen, next_voxel.minus(horizontal).minus(vertical), motion);
    recurse(gpa, voxel_map, seen, next_voxel.minus(horizontal).plus(vertical), motion);
    recurse(gpa, voxel_map, seen, next_voxel.plus(horizontal).minus(vertical), motion);
    recurse(gpa, voxel_map, seen, next_voxel.plus(horizontal).plus(vertical), motion);
}

fn voxelHash(position: Vector3D) Vector2D {
    const x_div: i32 = @intFromFloat(position.x / good_voxel_size);
    const y_div: i32 = @intFromFloat(position.y / good_voxel_size);

    var result: Vector2D = .{
        .x = good_voxel_size * @as(f64, @floatFromInt(x_div)),
        .y = good_voxel_size * @as(f64, @floatFromInt(y_div)),
    };

    if (position.x < 0.0) result.x -= good_voxel_size;
    if (position.y < 0.0) result.y -= good_voxel_size;
    return result;
}

fn drawMotionOnVoxelMap(gpa: Allocator, voxel_map: *VoxelMap, motion: *Motion) void {
    var seen: RedBlackTree(Vector2D, bool) = .{};
    recurse(gpa, voxel_map, &seen, voxelHash(motion.pos_one), motion);
}

fn reduceCollisionSet(gpa: Allocator, motions: *const Vector(*Motion)) Vector(*Vector(*Motion)) {
    var voxel_map: VoxelMap = .{};
    var motions_it = motions.iterator();
    while (motions_it.next()) |motion| drawMotionOnVoxelMap(gpa, &voxel_map, motion);

    var result: Vector(*Vector(*Motion)) = .empty;
    var it = voxel_map.iterator();
    while (it.next()) |e| {
        if (e.value.size() > 1) result.append(gpa, e.value);
    }
    return result;
}

const CollisionDetector = struct {
    /// Holds the nodes of `state`, which live across frames.
    gpa: Allocator,
    state: RedBlackTree(*const CallSign, Vector3D) = .{},

    /// Everything that dies with the frame is allocated with `frame_gpa`.
    fn handleNewFrame(
        self: *CollisionDetector,
        frame_gpa: Allocator,
        frame: *const Vector(*Aircraft),
    ) Vector(*Collision) {
        var motions: Vector(*Motion) = .empty;
        var seen: RedBlackTree(*const CallSign, bool) = .{};

        var frame_it = frame.iterator();
        while (frame_it.next()) |aircraft| {
            const old_position = self.state.put(self.gpa, aircraft.callsign, aircraft.position);
            const new_position = aircraft.position;
            _ = seen.put(frame_gpa, aircraft.callsign, true);

            motions.append(frame_gpa, mem.new(frame_gpa, Motion{
                .callsign = aircraft.callsign,
                // Treat newly introduced aircraft as if they were stationary.
                .pos_one = old_position orelse new_position,
                .pos_two = new_position,
            }));
        }

        // Remove aircraft that are no longer present.
        var to_remove: Vector(*const CallSign) = .empty;
        var state_it = self.state.iterator();
        while (state_it.next()) |e| {
            if (seen.get(e.key) == null) to_remove.append(frame_gpa, e.key);
        }

        var remove_it = to_remove.iterator();
        while (remove_it.next()) |e| _ = self.state.remove(e);

        const all_reduced = reduceCollisionSet(frame_gpa, &motions);
        var collisions: Vector(*Collision) = .empty;

        var reduced_it = all_reduced.iterator();
        while (reduced_it.next()) |reduced| {
            for (0..reduced.size()) |i| {
                const motion1 = reduced.at(i).?;
                for (i + 1..reduced.size()) |j| {
                    const motion2 = reduced.at(j).?;
                    if (motion1.findIntersection(motion2)) |collision| {
                        collisions.append(frame_gpa, mem.new(frame_gpa, Collision{
                            .aircraft_a = motion1.callsign,
                            .aircraft_b = motion2.callsign,
                            .position = collision,
                        }));
                    }
                }
            }
        }

        return collisions;
    }
};

const Aircraft = struct {
    callsign: *const CallSign,
    position: Vector3D,
};

const Simulator = struct {
    aircraft: Vector(*const CallSign) = .empty,

    fn init(gpa: Allocator, num_aircraft: i32) Simulator {
        var self: Simulator = .{};
        var i: i32 = 0;
        while (i < num_aircraft) : (i += 1) {
            self.aircraft.append(gpa, mem.new(gpa, CallSign{ .value = i }));
        }
        return self;
    }

    fn simulate(self: *const Simulator, gpa: Allocator, time: f64) Vector(*Aircraft) {
        var frame: Vector(*Aircraft) = .empty;
        var i: usize = 0;
        while (i < self.aircraft.size()) : (i += 2) {
            const row: f64 = @floatFromInt(i * 3);
            frame.append(gpa, mem.new(gpa, Aircraft{
                .callsign = self.aircraft.at(i).?,
                .position = .{ .x = time, .y = @cos(time) * 2.0 + row, .z = 10.0 },
            }));
            frame.append(gpa, mem.new(gpa, Aircraft{
                .callsign = self.aircraft.at(i + 1).?,
                .position = .{ .x = time, .y = @sin(time) * 2.0 + row, .z = 10.0 },
            }));
        }
        return frame;
    }
};

pub const CD = struct {
    pub fn init() CD {
        return .{};
    }

    pub fn innerBenchmarkLoop(_: *CD, inner_iterations: i32) bool {
        return verifyResult(cd(inner_iterations), inner_iterations);
    }

    fn cd(num_aircrafts: i32) usize {
        var arena = mem.newArena();
        defer arena.deinit();
        var frame_arena = mem.newArena();
        defer frame_arena.deinit();

        const num_frames = 200;
        const simulator: Simulator = .init(arena.allocator(), num_aircrafts);
        var detector: CollisionDetector = .{ .gpa = arena.allocator() };

        var actual_collisions: usize = 0;
        var i: i32 = 0;
        while (i < num_frames) : (i += 1) {
            const time = @as(f64, @floatFromInt(i)) / 10.0;
            const frame = simulator.simulate(frame_arena.allocator(), time);
            const collisions = detector.handleNewFrame(frame_arena.allocator(), &frame);
            actual_collisions += collisions.size();
            _ = frame_arena.reset(.retain_capacity);
        }
        return actual_collisions;
    }

    fn verifyResult(actual_collisions: usize, num_aircrafts: i32) bool {
        return actual_collisions == @as(usize, switch (num_aircrafts) {
            1000 => 14484,
            500 => 14484,
            250 => 10830,
            200 => 8655,
            100 => 4305,
            10 => 390,
            2 => 42,
            else => {
                std.log.err("No verification result for {d} found", .{num_aircrafts});
                std.log.err("Result is: {d}", .{actual_collisions});
                return false;
            },
        });
    }
};
