const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const Random = std.Random;

const compiler = @import("compiler.zig");
const State = compiler.State;
const loader = @import("loader.zig");

exercises: []Exercise,
current_exercise: usize = 0,

pub const Exercise = struct {
    display: [:0]const u8,
    kana: [:0]const u8,
    states: []State,
    current_state: usize = 0,

    pub fn init(
        gpa: Allocator,
        display: [:0]const u8,
        kana: [:0]const u8,
    ) !@This() {
        return .{
            .display = display,
            .kana = kana,
            .states = try compiler.compile(gpa, kana),
        };
    }

    pub fn deinit(self: @This(), gpa: Allocator) void {
        for (self.states) |state| {
            state.deinit(gpa);
        }
        gpa.free(self.states);
    }

    pub fn getState(self: @This()) State {
        return self.states[self.current_state];
    }
};

pub const Level = enum(u8) {
    basic,
    normal,
    expert,

    pub fn toString(self: Level) [:0]const u8 {
        return switch (self) {
            .basic => "BASIC",
            .normal => "NORMAL",
            .expert => "EXPERT",
        };
    }

    pub fn path(comptime self: Level) []const u8 {
        return "res/level/" ++ self.toString() ++ ".zon";
    }
};

pub fn init(gpa: Allocator, io: Io, level: Level, ex_quota: u32) !@This() {
    const data = loader.getData(level);

    const rnd_src: Random.IoSource = .{ .io = io };
    const rnd = rnd_src.interface();

    var indices = try gpa.alloc(usize, data.len);
    defer gpa.free(indices);

    for (indices, 0..) |_, i| {
        indices[i] = i;
    }

    rnd.shuffle(usize, indices);

    const quota = @min(ex_quota, data.len);
    const exercises = try gpa.alloc(Exercise, quota);
    errdefer gpa.free(exercises);

    for (indices[0..quota], 0..) |index, i| {
        const display = data[index][0];
        const kana = data[index][1];
        exercises[i] = try .init(gpa, display, kana);
    }

    return .{ .exercises = exercises };
}

pub fn deinit(self: @This(), gpa: Allocator) void {
    for (self.exercises) |exercise| {
        exercise.deinit(gpa);
    }
    gpa.free(self.exercises);
}

pub fn getExercise(self: @This()) *Exercise {
    return &self.exercises[self.current_exercise];
}

pub fn hasNextExercise(self: *@This()) bool {
    return self.current_exercise < self.exercises.len - 1;
}
