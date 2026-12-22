package main

import "gpu"
import "vendor:sdl3"

FRAMES_IN_FLIGHT      :: 2
ALPHA_TO_COVERAGE_BUG :: true

main :: proc()
{
	_ = sdl3.Init({.VIDEO})
	defer sdl3.Quit()

	window := sdl3.CreateWindow("VK_EXT_extended_dynamic_state3 AlphaToCoverage Bug", 800, 600, {.VULKAN})
	defer sdl3.DestroyWindow(window)

	_ = gpu.init(validation = true)
	defer gpu.cleanup()

	gpu.swapchain_create_from_sdl(window, FRAMES_IN_FLIGHT)

	g.vs_opaque = gpu.shader_create(#load("shaders/opaque.vert.spv", []u32), .Vertex)
	defer gpu.shader_destroy(g.vs_opaque)
	g.fs_opaque = gpu.shader_create(#load("shaders/opaque.frag.spv", []u32), .Fragment)
	defer gpu.shader_destroy(g.fs_opaque)

	g.vs_alpha = gpu.shader_create(#load("shaders/alpha.vert.spv", []u32), .Vertex)
	defer gpu.shader_destroy(g.vs_alpha)
	g.fs_alpha = gpu.shader_create(#load("shaders/alpha.frag.spv", []u32), .Fragment)
	defer gpu.shader_destroy(g.fs_alpha)

	g.frame_sem = gpu.semaphore_create()
	defer gpu.semaphore_destroy(g.frame_sem)
	g.next_frame = 1

	loop: for {
		if g.next_frame > FRAMES_IN_FLIGHT {
			gpu.semaphore_wait(g.frame_sem, g.next_frame - FRAMES_IN_FLIGHT)
		}

		for e: sdl3.Event; sdl3.PollEvent(&e); {
			#partial switch e.type {
			case .QUIT, .WINDOW_CLOSE_REQUESTED:
				break loop
			}
		}

		swapchain := gpu.swapchain_acquire_next()
		if swapchain == {} { continue }

		when ALPHA_TO_COVERAGE_BUG {
			single_cmd_buffer(swapchain)
		} else {
			separate_cmd_buffers(swapchain)
		}

		gpu.swapchain_present(.Main, g.frame_sem, g.next_frame)
		g.next_frame += 1
	}

	gpu.wait_idle()
}

single_cmd_buffer :: proc(swapchain: gpu.Texture)
{
	cmd := gpu.commands_begin(.Main)
	defer {
		gpu.cmd_add_signal_semaphore(cmd, g.frame_sem, g.next_frame)
		gpu.queue_submit(.Main, {cmd})
	}

	gpu.cmd_begin_render_pass(cmd, {
		color_attachments = {
			{
				texture     = swapchain,
				load_op     = .Clear,
				clear_color = {0.06, 0.07, 0.08, 1.0},
			},
		},
	})
	defer gpu.cmd_end_render_pass(cmd)

	{
		gpu.cmd_set_shaders(cmd, g.vs_opaque, g.fs_opaque)
		gpu.cmd_draw(cmd, {}, {}, 3)
	}

	{
		gpu.cmd_set_shaders(cmd, g.vs_alpha, g.fs_alpha)
		gpu.cmd_set_raster_state(cmd, {cull_mode = .None, alpha_to_coverage = false})
		gpu.cmd_set_blend_state(cmd, {
			enable           = true,
			color_op         = .Add,
			src_color_factor = .Src_Alpha,
			dst_color_factor = .One_Minus_Src_Alpha,
			alpha_op         = .Add,
			src_alpha_factor = .One,
			dst_alpha_factor = .One_Minus_Src_Alpha,
			color_write_mask = gpu.Color_Components_All,
		})
		gpu.cmd_draw(cmd, {}, {}, 3)
	}
}

separate_cmd_buffers :: proc(swapchain: gpu.Texture)
{
	cmd1 := gpu.commands_begin(.Main)
	{
		gpu.cmd_begin_render_pass(cmd1, {
			color_attachments = {
				{
					texture     = swapchain,
					load_op     = .Clear,
					clear_color = {0.06, 0.07, 0.08, 1.0},
				},
			},
		})
		defer gpu.cmd_end_render_pass(cmd1)

		gpu.cmd_set_shaders(cmd1, g.vs_opaque, g.fs_opaque)
		gpu.cmd_draw(cmd1, {}, {}, 3)
	}

	cmd2 := gpu.commands_begin(.Main)
	{
		gpu.cmd_barrier(cmd2, .Raster_Color_Out, .Raster_Color_Out)
		gpu.cmd_begin_render_pass(cmd2, {
			color_attachments = {
				{
					texture = swapchain,
					load_op = .Load,
				},
			},
		})
		defer gpu.cmd_end_render_pass(cmd2)

		gpu.cmd_set_shaders(cmd2, g.vs_alpha, g.fs_alpha)
		gpu.cmd_set_raster_state(cmd2, {cull_mode = .None, alpha_to_coverage = false})
		gpu.cmd_set_blend_state(cmd2, {
			enable           = true,
			color_op         = .Add,
			src_color_factor = .Src_Alpha,
			dst_color_factor = .One_Minus_Src_Alpha,
			alpha_op         = .Add,
			src_alpha_factor = .One,
			dst_alpha_factor = .One_Minus_Src_Alpha,
			color_write_mask = gpu.Color_Components_All,
		})
		gpu.cmd_draw(cmd2, {}, {}, 3)
	}

	gpu.cmd_add_signal_semaphore(cmd2, g.frame_sem, g.next_frame)
	gpu.queue_submit(.Main, {cmd1, cmd2})
}

g: struct {
	vs_opaque, fs_opaque: gpu.Shader,
	vs_alpha, fs_alpha:   gpu.Shader,

	frame_sem:  gpu.Semaphore,
	next_frame: u64,
}
