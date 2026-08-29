pub const Framebuffer = struct {
    /// array of pixel colors (u32) with size of
    /// `height * stride_pixels`. includes padding each row.
    pixels: []u32,
    /// number of horizontal pixels (without padding)
    width: usize,
    /// number of vertical pixels
    height: usize,
    /// number of `u32` pixel slots to skip over to move from start
    /// of one row to start of next, plus padding.
    /// `stride_pixels = width + padding`
    stride_pixels: usize,

    /// get pointer to start of row y
    pub fn row(self: Framebuffer, y: usize) []u32 {
        return self.pixels[y * self.stride_pixels .. y * self.stride_pixels + self.width];
    }
    /// get pointer to pixel at x, y
    pub fn at(self: Framebuffer, x: usize, y: usize) *u32 {
        return &self.row(y)[x];
    }
};
