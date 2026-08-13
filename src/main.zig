const std = @import("std");
const Io = std.Io;

const nt = @import("nestedtext");

pub fn main(init: std.process.Init) !void {
    const stdin_file: Io.File = .stdin();
    var stdin_buf: [1024]u8 = undefined;
    var stdin_reader = stdin_file.reader(init.io, &stdin_buf);

    const source = try stdin_reader.interface.allocRemaining(init.gpa, .unlimited);
    defer init.gpa.free(source);

    var p: nt.Parser = .init(source);

    while (p.idx < p.source.len) {
        const line = try p.parseLine();
        std.debug.print("{any}\n", .{line});
    }
}
