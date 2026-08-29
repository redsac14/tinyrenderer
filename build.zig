const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const translate_c = b.addTranslateC(.{
        .root_source_file = b.path("src/c.h"),
        .target = target,
        .optimize = optimize,
    });
    translate_c.addSystemIncludePath(b.path("vendor/SDL/include"));
    translate_c.linkSystemLibrary("sdl3", .{ .use_pkg_config = .force });

    const exe_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{
            .name = "c",
            .module = translate_c.createModule(),
        }},
    });

    const exe = b.addExecutable(.{
        .name = "tinyrenderer",
        .root_module = exe_mod,
    });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| run_cmd.addArgs(args);

    const run_step = b.step("run", "Run tinyrenderer");
    run_step.dependOn(&run_cmd.step);

    const check_exe = b.addExecutable(.{
        .name = "tinyrenderer",
        .root_module = exe_mod,
    });

    const check_tests = b.addTest(.{
        .root_module = exe_mod,
    });

    const check_step = b.step("check", "Check semantic analysis");
    check_step.dependOn(&check_exe.step);
    check_step.dependOn(&check_tests.step);
}
