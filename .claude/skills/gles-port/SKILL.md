---
name: gles-port
description: Convert fixed-function OpenGL (glBegin/glVertex/glColor/matrix stack) in src/render to GLES2/3-compatible VBO + shader code. Use when touching KM_Render*.pas for the GLES port.
---
# GLES port
GLES has no `glBegin`, matrix stack, texture environment, alpha test, clip planes, stipple or wide/smooth lines. These units replace them, on desktop GL too:

| Unit | Global | What it does |
|---|---|---|
| `KM_RenderBatch.pas` | `gRenderBatch` | Collects vertices and draws them. Use it for everything that was `glBegin/glEnd` |
| `KM_RenderMatrix.pas` | `gRenderMatrix` | Projection and modelview stack on the CPU |
| `KM_RenderShaders.pas` | `gRenderShaders` | All GLSL programs (`TKMShaderKind`), attribute locations. Use it directly only with your own VBO |

`TKMRender` creates and frees them together with the context. `TKMRender.IsGLES` tells the kind of the context.

## Conversion table
| Old | New |
|---|---|
| `glBegin(GL_QUADS)` ... `glEnd` | `gRenderBatch.BeginPrimitive(prQuads)` ... `EndPrimitive` |
| `GL_TRIANGLES`, `GL_TRIANGLE_STRIP`, `GL_POLYGON`/`GL_TRIANGLE_FAN`, `GL_QUAD_STRIP`, `GL_LINES`, `GL_LINE_STRIP`, `GL_LINE_LOOP`, `GL_POINTS` | `prTriangles`, `prTriangleStrip`, `prPolygon`, `prQuadStrip`, `prLines`, `prLineStrip`, `prLineLoop`, `prPoints` |
| `glVertex2f/3f` | `Vertex(x, y[, z])` |
| `glkRect`, `glkQuad` | `VertexRect`, `VertexQuad` |
| `glTexCoord2f` | `TexCoord(u, v)` |
| `glColor4ubv(@c)` | `Color(c)` |
| `glColor4f/3f`, `glColor4ub/3ub` | `Color(r, g, b[, a])` with 0..1, `Color($AABBGGRR)` |
| `TKMRender.BindTexture(0)` | `UseFlat` |
| `TKMRender.BindTexture(id)` | `UseTexture(id)` (also for the alpha-only `tfAlpha8` masks and fonts) |
| flat rectangle, textured rectangle | `FillRect(l, t, r, b, color)`, `TextureRect(l, t, r, b, u1, v1, u2, v2)` |
| sprite + its `Alt` mask drawn over it in the team color | one primitive with `UseTeamColor(Tex.TexID, Alt.TexID)`, `Color` for the sprite, `Color2` for the mask, `TexCoord2` for `Alt` UVs. See `TKMRenderUI.WritePicture` |
| `glEnable(GL_ALPHA_TEST)` + `glAlphaFunc(GL_GREATER, ref)` | `UseAlphaTest(id, ref)`. `GL_ALWAYS, 0` is `UseTexture` |
| `glBlendFunc(a, b)` ... back to `SRC_ALPHA, ONE_MINUS_SRC_ALPHA` | `BlendFunc(a, b)` ... `BlendFuncDefault` |
| `glLineWidth(w)`, `glGetIntegerv(GL_LINE_WIDTH)` | `LineWidth := w`, read `LineWidth` |
| `glEnable/glDisable(GL_LINE_SMOOTH)` | `LineSmooth := True/False` |
| `glLineStipple(f, p)` + `glEnable(GL_LINE_STIPPLE)`, `glDisable` | `LineStipple(f, p)`, `LineStipple(1, $FFFF)` |
| `glPointSize(s)` | `PointSize := s` |
| `glPushAttrib(GL_LINE_BIT)`, `GL_POINT_BIT` ... `glPopAttrib` | `PushLineState` ... `PopLineState` in `finally`. `LineStateDefault` gives solid lines 1px wide |
| `glPushMatrix`, `glPopMatrix`, `glLoadIdentity`, `glTranslatef`, `glScalef`, `glRotatef` | `gRenderMatrix.Push`, `Pop`, `LoadIdentity`, `Translate`, `Scale`, `Rotate` |
| pair of `glClipPlane` on X or Y | `SetClipX(l, r)`, `SetClipY(t, b)`, `ReleaseClipX/Y` |

```pascal
// Before                                   // After
glPushMatrix;                               gRenderMatrix.Push;
glTranslatef(aLeft, aTop, 0);               gRenderMatrix.Translate(aLeft, aTop);
TKMRender.BindTexture(Tex.TexID);           gRenderBatch.UseTexture(Tex.TexID);
glColor4f(1, 1, 1, 1);                      gRenderBatch.Color(icWhite);
glBegin(GL_QUADS);                          gRenderBatch.BeginPrimitive(prQuads);
  glTexCoord2f(u1, v1); glVertex2f(0, 0);     gRenderBatch.TexCoord(u1, v1); gRenderBatch.Vertex(0, 0);
  ...                                         ...
glEnd;                                      gRenderBatch.EndPrimitive;
glPopMatrix;                                gRenderMatrix.Pop;
```

## Rules
- State is sticky, like in OpenGL: choose `UseFlat`/`UseTexture`/... and `Color` before every primitive, and set line, point, blend and clip state back. Lines ignore the texture. Code that needs a certain line state sets all of it between `PushLineState` and `PopLineState`, see `TKMRenderUI.WriteShape`.
- State methods don't draw or flush by themselves. A new draw call starts only when the shader, texture, blending or clipping differs, so sorting by texture still pays off. Colors, matrices and line styles don't split the batch.
- `Vertex` applies the modelview matrix on the CPU right away, the shader gets just the projection. All matrix operations must go through `gRenderMatrix`: it repeats them in OpenGL for code that is not ported yet.
- Call `gRenderBatch.Flush` before touching OpenGL state the batch doesn't know (stencil, depth, color mask, framebuffer), before `glClear` and before your own `glDraw*`. That includes `glEnable/glDisable` of `GL_STENCIL_TEST` and `GL_DEPTH_TEST`.
- `TKMRender.BindTexture` flushes too. A flush with primitives pending resets the blending to the default, unbinds `GL_ARRAY_BUFFER` and leaves program 0. So `BindTexture` can undo an earlier `glBlendFunc` or `BindVBOArray`, depending on what was drawn before. Set blending and VBO *after* `BindTexture`.
- On desktop GL the batch is *immediate*: `EndPrimitive` draws at once, so ported and unported code mix in the right order and units can be ported one by one. On GLES it always collects, so a missing `Flush` can show up only there: check with `--gles` too.
- Primitives can't be nested, `BeginPrimitive` asserts that.
- Unported code draws nothing on GLES (and raises GL errors). Leave no `glBegin`, `glEnable(GL_LINE_*/GL_TEXTURE_2D/GL_ALPHA_TEST)`, `glPushAttrib`, `gl*Pointer` or `glEnableClientState` behind.
- Colors are bytes, so gradients can differ by 1-2 of 255 from `glColor4f`.
- New shader: add a `TKMShaderKind` and its source to `FRAGMENT_SHADERS`. Stick to the common subset of `#version 100` and `#version 110`: `attribute`/`varying`/`texture2D`, float literals with a dot, no `%`, `switch` or `f` suffixes. Alpha-only textures have RGB = 0 in shaders (`skMask`). Compile errors land in the log.

## Performance: BeginBatch/EndBatch
Immediate mode is far slower than `glBegin/glEnd`. Drawing 5000 sprites took (`RenderTest --bench`):

| | `glBegin/glEnd` | immediate | in `BeginBatch` |
|---|---|---|---|
| NVIDIA | 0.5 ms | 14.5 ms | 1.4 ms |
| Mesa llvmpipe | 3.9 ms | 12.6 ms | 4.1 ms |

So as soon as a section has no unported drawing left, wrap it. It then collects on desktop GL too:

```pascal
gRenderBatch.BeginBatch;
try
  for I := 0 to fCount - 1 do
    RenderSprite(...);
finally
  gRenderBatch.EndBatch; // Draws, unless it is nested in another section
end;
```

- Everything called from inside must be ported. A `glBegin` in there is drawn too early, below primitives that were collected before it.
- Wrap loops and whole passes rather than single primitives: sprite list, plans, a whole menu page. Sections can be nested, so a method can have its own one and still take part in the bigger one of its caller.
- `Flush` rules are the same as on GLES, so desktop GL shows a missing `Flush` in a section too.
- Only primitives that follow each other with the same shader, texture, blending and clipping share a draw call. Keep the order that groups them.
- `TKMRender.BeginFrame` resets the batch, in case an exception skipped `EndBatch`, `EndPrimitive` or `PopLineState`.

## Own VBOs (terrain)
Untransformed vertices need the whole matrix. Attributes replace `glVertexPointer`/`glTexCoordPointer`:

```pascal
gRenderBatch.Flush;
TKMRender.BindTexture(texId);
glBlendFunc(...);                                  // Directly, the batch is not involved
BindVBOArray(vatTile);
gRenderShaders.Use(skTexture, gRenderMatrix.MVP);  // Only now, BindTexture could draw the batch with another shader
TKMRenderShaders.EnableAttribute(saPosition, 3, GL_FLOAT, SizeOf(TVertex), 0);
TKMRenderShaders.EnableAttribute(saTexCoord, 2, GL_FLOAT, SizeOf(TVertex), 12);
glVertexAttrib4f(Ord(saColor), 1, 1, 1, 1);        // glColor4f
glDrawElements(...);
TKMRenderShaders.DisableAttribute(saTexCoord);
TKMRenderShaders.DisableAttribute(saPosition);
gRenderShaders.Unuse;
glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
```

`DrawOwnVBO` in `Utils/RenderTest/RenderTest.lpr` does exactly this.

Keep this order: texture, then blending and VBO. `TKMRenderTerrain.DoAnimations` (`KM_RenderTerrain.pas:744-752`) has the order to avoid: `glBlendFunc` and `BindVBOArray(vatAnimTile)` come before `BindTexture`. With primitives pending, that flush unbinds the VBO again, and `glVertexPointer` takes its offsets for memory addresses. `DoTiles` and `DoTilesLayers` bind the VBO too early as well, `DoLighting`, `DoShadows` and `RenderFOW` set the blending too early.

## Notes per ticket
- **All**: finish with `BeginBatch`/`EndBatch` around the ported sections and compare the frame time with the old one.
- **#10 RenderUI**: done, take it as an example. `TKMGameApp.Render` and `TKMGame.Render` wrap the whole UI in `BeginBatch`/`EndBatch`. Clip planes are gone (`gl_ClipVertex` too), so `TKMRenderUI.SetupClipX/Y` affects batched primitives only. The debug cursor draws `TKMRenderAux.Line` inside that section, which works only because it starts with `BindTexture` (a flush).
- **#11 RenderPool**: the scene transform is in `gRenderMatrix` already. `SetDefaultRenderParams` sets smooth lines `Zoom * 2` wide and points of `Zoom * 5`: port it together with #13, or set both the old and the new state until then. `TKMRenderPool.Render` must restore it, as its `glPushAttrib(GL_LINE_BIT or GL_POINT_BIT)` does now: `PushLineState` before `SetDefaultRenderParams`, `PopLineState` in `finally`. Otherwise the UI drawn on top gets wide smooth lines. Wrap `fRenderList.Render` in `BeginBatch`/`EndBatch`, it has thousands of sprites. House construction: `Flush` before every `glStencil*`/`glColorMask`/`glClear` and before `glEnable/glDisable(GL_STENCIL_TEST)`, `UseAlphaTest(Alt.TexID, 1 - progress)` for the mask. Depth test needs Z of `Vertex(x, y, z)`, and a `Flush` before each `glEnable/glDisable(GL_DEPTH_TEST)`. Toggles are in `KM_RenderPool.pas`: depth at 307, 318 and 417, stencil at 1269 and 1342.
- **#12 RenderTerrain and Render**: indices are `GL_UNSIGNED_INT`, which GLES2 has only with `OES_element_index_uint` (GLES3 always). Light and shadow use a single texture coordinate: `EnableAttribute(saTexCoord, 1, ...)` leaves V at 0. `RenderBrightness` is still `glBegin`.
- **#13 RenderAux**: thickness -1 means the line width of the caller, so change only `LineWidth` between `PushLineState` and `PopLineState`, not the whole state. `glPrint`/`glRasterPos` (raster fonts) has no replacement in the batch, use the text of `TKMRenderUI` or keep it for desktop GL only.
- **#14**: when nothing uses fixed-function GL anymore, delete `Utils/RenderTest/LegacyRenderUI.pas` with the legacy side of the tests, and drop `aMirrorToGL`, `aImmediate` with `BeginBatch`/`EndBatch` (always collect) and the fixed-function setup in `TKMRender.Create`. `TKMRenderQuery` needs timer queries, which GLES lacks.

## Verify
- `./KaM_Remake_SDL2 --gles` runs on GLES 3 (falls back to 2), `--gles=2` on GLES 2. The log has the version. Drivers may give a newer version: `MESA_GLES_VERSION_OVERRIDE=2.0` forces plain GLES 2 on Mesa. Add `SDL_VIDEO_X11_FORCE_EGL=1` to create the context the way Android does.
- `Utils/RenderTest/run.sh` compares the batch with `glBegin/glEnd`, and GLES with desktop GL, pixel by pixel. No display or game data needed. Run it after touching the batch, matrices or shaders, and add a case for anything new. Failed cases are saved as `.bmp` files next to the executable (`lib/rendertest/`). Every case also runs inside `BeginBatch`. Methods of `TKMRenderUI` are compared with the code from before the port (`LegacyRenderUI.pas`), their cases are in `UICases.inc`. `RenderTest --bench` measures the speed.
- `MESA_DEBUG=1` prints GL errors, among others for calls that GLES doesn't have.
- Compare screenshots of the game before and after on desktop GL, then with `--gles`. Set the brightness to 0 for that: its overlay is not ported (#12), and the default of 1 makes desktop GL 5% brighter.
