---
name: gles-port
description: Convert fixed-function OpenGL (glBegin/glVertex/glColor/matrix stack) in src/render to GLES2/3-compatible VBO + shader code. Use when touching KM_Render*.pas for the GLES port.
---
# GLES port pattern
- Reference: `src/render/KM_RenderTerrain.pas`, which already builds vertex arrays and uploads them to VBOs.
- Replace `glBegin/glVertex/glTexCoord/glColor/glEnd` with appends into a CPU vertex batch (pos, uv, rgba), then one `glBufferData` + `glDrawArrays` per batch. Keep batching by texture to save draw calls.
- Replace the matrix stack (`glPushMatrix/glTranslate/glScale/glOrtho`) with a CPU matrix and a `uMVP` uniform.
- Swap `GL_QUADS` for two triangles. `GL_LINES` stays, but `glLineWidth` >1 is unreliable on GLES.
- Don't use `glAlphaFunc`: do the alpha test as `discard` in the fragment shader. Don't use texture env modes: put team-color blending in the shader.
- Shaders must compile both as `#version 100` (GLES2) and on desktop GL. Keep them in one place (e.g. `KM_RenderShaders.pas`).
- Verify on Linux with a GLES context (SDL_GL_CONTEXT_PROFILE_ES) and compare screenshots against the old path.
