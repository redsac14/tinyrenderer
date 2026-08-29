const std = @import("std");
const sdl = @import("sdl.zig");

pub fn main() !void {
    const fb = try sdl.init("tinyrenderer", 1280, 720);
    defer sdl.deinit();

    while (true) {
        if (sdl.quit()) break;

        for (0..fb.width) |x| {
            for (0..50) |y| {
                fb.at(x, y).* = 0xFFFF00AA;
            }
        }

        try sdl.present(fb);
    }
}

test {
    std.testing.refAllDecls(sdl);
}
