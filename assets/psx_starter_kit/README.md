# PSX post-processing for Dopusk

Source: user-provided Godot-PSX-Starter-kit-main.zip, archive commit 2c46cae313e8f93729f0bc33108883da8b4f63bd (2021). Copyright DruidCZ, MIT; see LICENSE.

Included: original psxdither.png and the adapted pp_band-dither shader algorithm. Original shader credits https://github.com/WittyCognomen/godot-psx-shaders-demo/blob/master/shaders/psx_dither_post.shader.

The original PPstack uses Godot 3 ViewportContainer/Viewport and legacy shader/material APIs. scenes/effects/pp_stack.tscn is a compact Godot 4 adaptation using an explicit hint_screen_texture sampler and a fullscreen CanvasLayer. Added screen pixel quantization replaces the original stack's viewport shrink. Scene rendering is sampled before the OperatorUI canvas, so screen controls retain their resolution and receive input normally.

This integration uses pixelization, color quantization and ordered dithering. The archive's demonstration maps, FPS controller, debug menu, blur, LCD, VHS, film grain and mesh vertex shaders are not part of this integration.

Settings on PSXPostProcess in main.tscn:
- Enabled: apply/hide the effect on startup.
- Pixel Size: pixel block width, default 2.
- Color Depth: quantization divisions per color channel, default 15.
- Dithering: toggle the ordered pattern.
- Preserve Reading: disabled by default, so paper and CRT retain the same pixel size as the room. When enabled, use one-pixel sampling when reading the paper or CRT; color quantization and dithering remain active.

Validated on Godot 4.7.2 Mobile/Vulkan on PC. Aurora GPU support and performance remain unverified.
