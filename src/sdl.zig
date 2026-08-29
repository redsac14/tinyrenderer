const std = @import("std");
const Framebuffer = @import("framebuffer.zig").Framebuffer;
const c = @import("c");

pub const Error = error{ InitFailed, RenderFailed };

var window: *c.SDL_Window = undefined;
var renderer: *c.SDL_Renderer = undefined;
var texture: ?*c.SDL_Texture = undefined;

var pixels: []u32 = &.{};

var gpa = std.heap.DebugAllocator(.{}).init;
const allocator = gpa.allocator();

pub fn resize_framebuffer() !Framebuffer {
    var w: c_int = 0;
    var h: c_int = 0;
    if (!c.SDL_GetWindowSizeInPixels(window, &w, &h)) {
        std.log.err("GetWindowSizeInPixels failed: {s}", .{ c.SDL_GetError() });
        return Error.InitFailed;
    }
    const fb_width: usize = @intCast(w);
    const fb_height: usize = @intCast(h);

    const padding = 5; // random number because why not
    const fb_stride_pixels: usize = fb_width + padding;
    const pixels_len = fb_stride_pixels * fb_height;

    pixels = try allocator.realloc(pixels, pixels_len);

    if (texture) |tex| {
        c.SDL_DestroyTexture(tex);
    }
    texture = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_XRGB8888, c.SDL_TEXTUREACCESS_STREAMING, w, h) orelse {
        std.log.err("CreateTexture failed: {s}", .{ c.SDL_GetError() });
        return Error.InitFailed;
    };
    return .{
        .pixels = pixels[0..pixels_len],
        .width = fb_width,
        .height = fb_height,
        .stride_pixels = fb_stride_pixels,
    };
}

pub fn init(title: [*c]const u8, w: i32, h: i32) !Framebuffer {
    if (!c.SDL_Init(c.SDL_INIT_VIDEO)) {
        std.log.err("Init VIDEO failed: {s}", .{c.SDL_GetError()});
        return Error.InitFailed;
    }

    window = c.SDL_CreateWindow(title, w, h, c.SDL_WINDOW_RESIZABLE) orelse {
        std.log.err("CreateWindow failed: {s}", .{c.SDL_GetError()});
        return Error.InitFailed;
    };
    errdefer c.SDL_DestroyWindow(window);

    renderer = c.SDL_CreateRenderer(window, "software") orelse {
        std.log.err("CreateRenderer failed: {s}", .{c.SDL_GetError()});
        return Error.InitFailed;
    };
    errdefer c.SDL_DestroyRenderer(renderer);

    if (!c.SDL_SetRenderVSync(renderer, 0)) {
        std.log.err("SetRenderVsync '0' failed: {s}", .{ c.SDL_GetError() });
        return Error.InitFailed;
    }

    return resize_framebuffer();
}

pub fn deinit() void {
    allocator.free(pixels);
    std.debug.assert(gpa.deinit() == .ok);

    c.SDL_DestroyTexture(texture);
    c.SDL_DestroyRenderer(renderer);
    c.SDL_DestroyWindow(window);

    c.SDL_Quit();
}

pub fn quit() bool {
    var event: c.SDL_Event = undefined;
    while (c.SDL_PollEvent(&event)) {
        if (event.type == c.SDL_EVENT_QUIT)
            return true;
    }

    return false;
}

pub fn present(fb: Framebuffer) !void {
    if (texture == null) {
        std.log.err("Texture not initialized: Call init() first", .{});
        return Error.InitFailed;
    }
    if (@as(u32, @intCast(texture.?.w)) != fb.width or @as(u32, @intCast(texture.?.h)) != fb.height) {
        std.log.err("Invalid texture size", .{});
        return Error.InitFailed;
    }

    var texture_pixels_raw: ?*anyopaque = null;
    var texture_pitch_bytes_raw: c_int = 0;

    if (!c.SDL_LockTexture(texture, null, &texture_pixels_raw, &texture_pitch_bytes_raw)) {
        std.log.err("LockTexture failed: {s}", .{ c.SDL_GetError() });
        return error.LockTextureFailed;
    }
    // convert to u32
    const texture_pixels: [*]u32 = @ptrCast(@alignCast(texture_pixels_raw.?));
    // convert to u32 and divide by @sizeOf(u32) to get in pixels instead of bytes
    const texture_stride_pixels: usize = @intCast(@divExact(texture_pitch_bytes_raw, @sizeOf(u32)));

    // copy only visible pixels and make sure both slices are same length for memcpy
    const copy_len = fb.width;

    for (0..fb.height) |y| {
        const src_start = y * fb.stride_pixels;
        const src_end = src_start + copy_len;

        const dst_start = y * texture_stride_pixels;
        const dst_end = dst_start + copy_len;

        @memcpy(
            texture_pixels[dst_start..dst_end],
            fb.pixels[src_start..src_end]
        );
    }

    c.SDL_UnlockTexture(texture);

    if (!c.SDL_RenderTexture(renderer, texture, null, null)) {
        std.log.err("RenderTexture failed: {s}", .{ c.SDL_GetError() });
        return Error.RenderFailed;
    }

    if (!c.SDL_RenderPresent(renderer)) {
        std.log.err("RenderPresent failed: {s}", .{ c.SDL_GetError() });
        return Error.RenderFailed;
    }
}
