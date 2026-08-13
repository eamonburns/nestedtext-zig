const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

pub const Line = struct {
    type: Type,
    /// Slice of entire line, including leading space and line break sequence.
    data: []const u8,
    /// Number of ASCII spaces at the beginning of the line.
    indent: usize,
    /// Index of the tag.
    tag_idx: usize,
    /// Index of the first character in the line break sequence (CRLF, CR, or LF).
    linebreak_idx: usize,

    pub const Type = enum {
        /// `#` is the first non-ASCII-space character on the line.
        ///
        /// `tag` points to the `#`
        comment,
        /// Empty, or consists of only ASCII space.
        ///
        /// `tag` points to the start of the line break sequence.
        blank,
        /// `-` is the first non-ASCII-space character on the line, followed
        /// immediately by an ASCII space or line break.
        list_item,
        /// Line starts with a key, optional whitespace, and then a `:`
        /// followed immediately by an ASCII space or line break.
        dictionary_item,
        /// `>` is the first non-ASCII-space character on the line, followed
        /// immediately by an ASCII space or line break.
        string_item,
        /// `:` is the first non-ASCII-space character on the line, followed
        /// immediately by an ASCII space or line break.
        key_item,
        /// `[` or `{` is the first non-ASCII-space character on the line.
        ///
        /// `tag` points to the `[` or `{`.
        inline_item,
    };
};

pub const LineParser = struct {
    source: []const u8,
    idx: usize,

    pub fn init(source: []const u8) LineParser {
        return .{
            .source = source,
            .idx = 0,
        };
    }

    pub fn parseLine(p: *LineParser) !Line {
        const State = enum {
            start,
            comment,
            string_item_start,
            string_item,
            list_item_start,
            list_item,
            inline_item,
        };

        const line_source = p.source[p.idx..];
        var i: usize = 0;
        var indent: usize = 0;
        state: switch (State.start) {
            .start => switch (line_source[i]) {
                ' ' => {
                    indent += 1;
                    i += 1;
                    continue :state .start;
                },
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .blank,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = i,
                        .linebreak_idx = i,
                    };
                },
                '#' => {
                    i += 1;
                    continue :state .comment;
                },
                '>' => {
                    i += 1;
                    continue :state .string_item_start;
                },
                '-' => {
                    i += 1;
                    continue :state .list_item_start;
                },
                '[', '{' => {
                    i += 1;
                    continue :state .inline_item;
                },
                else => |c| {
                    std.debug.print("TODO: character {c}\n", .{c});
                    return error.TODO;
                },
            },
            .comment => switch (line_source[i]) {
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .comment,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = indent,
                        .linebreak_idx = i,
                    };
                },
                else => {
                    i += 1;
                    continue :state .comment;
                },
            },
            .string_item_start => switch (line_source[i]) {
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .string_item,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = indent,
                        .linebreak_idx = i,
                    };
                },
                ' ' => {
                    i += 1;
                    continue :state .string_item;
                },
                else => {
                    std.debug.print("String item is invalid: line started with `>` that was not followed by space or line break\n", .{});
                    return error.InvalidStringItem;
                },
            },
            .string_item => switch (line_source[i]) {
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .string_item,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = indent,
                        .linebreak_idx = i,
                    };
                },
                else => {
                    i += 1;
                    continue :state .string_item;
                },
            },
            .list_item_start => switch (line_source[i]) {
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .list_item,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = indent,
                        .linebreak_idx = i,
                    };
                },
                ' ' => {
                    i += 1;
                    continue :state .list_item;
                },
                else => {
                    std.debug.print("List item is invalid: line started with `-` that was not followed by space or line break\n", .{});
                    return error.InvalidStringItem;
                },
            },
            .list_item => switch (line_source[i]) {
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .list_item,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = indent,
                        .linebreak_idx = i,
                    };
                },
                else => {
                    i += 1;
                    continue :state .list_item;
                },
            },
            .inline_item => switch (line_source[i]) {
                '\r', '\n' => {
                    const linebreak_len = lineBreakLen(line_source[i..]);
                    const line_len = i + linebreak_len;

                    p.idx += line_len;
                    return .{
                        .type = .inline_item,
                        .data = line_source[0..line_len],
                        .indent = indent,
                        .tag_idx = indent,
                        .linebreak_idx = i,
                    };
                },
                else => {
                    i += 1;
                    continue :state .inline_item;
                },
            },
        }
    }

    pub fn peekLine(p: *LineParser) !Line {
        const saved = p.*;
        defer p.* = saved;
        return p.parseLine();
    }
};

test LineParser {
    var p: LineParser = .init(
        // Blank line with indent and CRLF
        "  \r\n" ++
            // Comment with LF
            "# Testing\n" ++
            // Blank line with no indent and CR
            "\r" ++
            // List item
            "- hi\n",

        // TODO: Comment, end of source with no trailing line break
        // "# test",
    );
    try std.testing.expectEqualDeep(
        Line{
            .type = .blank,
            .data = "  \r\n",
            .indent = 2,
            .tag_idx = 2,
            .linebreak_idx = 2,
        },
        try p.parseLine(),
    );

    try std.testing.expectEqualDeep(
        Line{
            .type = .comment,
            .data = "# Testing\n",
            .indent = 0,
            .tag_idx = 0,
            .linebreak_idx = 9,
        },
        try p.parseLine(),
    );

    try std.testing.expectEqualDeep(
        Line{
            .type = .blank,
            .data = "\r",
            .indent = 0,
            .tag_idx = 0,
            .linebreak_idx = 0,
        },
        try p.parseLine(),
    );

    try std.testing.expectEqualDeep(
        Line{
            .type = .list_item,
            .data = "- hi\n",
            .indent = 0,
            .tag_idx = 0,
            .linebreak_idx = 4,
        },
        try p.parseLine(),
    );

    // TODO:
    // try std.testing.expectEqualDeep(
    //     Line{
    //         .type = .comment,
    //         .data = "# test",
    //         .indent = 0,
    //         .tag_idx = 0,
    //         .linebreak_idx = 6,
    //     },
    //     try p.parseLine(),
    // );
}

/// Get the length of the line break sequence at the start of source.
/// Sequence can be "\r\n", "\n", or "\r"
///
/// Asserts that the first character is '\r' or '\n'
fn lineBreakLen(source: []const u8) usize {
    if (std.mem.startsWith(u8, source, "\n")) return 1;
    if (std.mem.startsWith(u8, source, "\r\n")) return 2;
    if (std.mem.startsWith(u8, source, "\r")) return 1;
    unreachable; // This should never be called if the first character is not \r or \n
}

pub const Value = union(enum) {
    string: []const u8,
    list: List,
    dictionary: Dictionary,

    pub const List = std.ArrayList(Value);
    pub const Dictionary = std.array_hash_map.String(Value);
};

pub fn parse(gpa: Allocator, arena: Allocator, source: []const u8) !Value {
    var p: LineParser = .init(source);

    var contexts: std.ArrayList(struct {
        value: Value,
        indent: usize,
    }) = .initCapacity(gpa, 1);
    defer contexts.deinit(gpa);

    while (p.idx < p.source.len) {
        const line = try p.parseLine();
        switch (line.type) {
            .blank, .comment => {},
        }
    }
}

pub const Parser = struct {
    gpa: Allocator,
    arena: Allocator,
    line_parser: LineParser,

    pub fn init(gpa: Allocator, arena: Allocator, line_parser: LineParser) Parser {
        return .{
            .gpa = gpa,
            .arena = arena,
            .line_parser = line_parser,
        };
    }

    pub fn parseRoot(p: *Parser) !Value {}
};
