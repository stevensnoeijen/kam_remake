unit KM_RenderBatch;
{$I KaM_Remake.inc}
// Collects vertices on the CPU side and draws them with shaders, as few draw calls as possible
// Replaces glBegin/glVertex/glEnd, texture environment, alpha test, stipple, wide and smooth lines, which GLES does not have
//
// Vertices are transformed by gRenderMatrix.ModelView right away, so changes of it do not split the batch
interface
uses
  dglOpenGL,
  KromOGLUtils,
  KM_RenderMatrix, KM_RenderShaders;

type
  // All of them end up as triangles
  TKMPrimitive = (
    prTriangles,
    prTriangleStrip,
    prPolygon, // GL_POLYGON and GL_TRIANGLE_FAN
    prQuads,
    prQuadStrip,
    prLines,
    prLineStrip,
    prLineLoop,
    prPoints
  );

  TKMBatchVertex = packed record
    X, Y, Z: Single;
    U, V: Single;
    U2, V2: Single;
    Color, Color2: TColor4;
  end;

  TKMRenderBatch = class
  private type
    // What a single draw call has in common
    TKMBatchState = record
      Shader: TKMShaderKind;
      Texture, Texture2: Cardinal;
      AlphaRef: Single;
      BlendSrc, BlendDst: Cardinal;
      IsClippedX, IsClippedY: Boolean;
      ClipLeft, ClipRight, ClipTop, ClipBottom: Integer;
    end;

    TKMLineState = record
      Width: Single;
      IsSmooth: Boolean;
      Factor: Integer;
      Pattern: Word;
      PointSize: Single;
    end;
  private const
    MAX_VERTICES = 3 * 16384; // No need to keep more, GPU could already be busy with them
  private
    fImmediate: Boolean;
    fBatchLevel: Integer; // Nested BeginBatch
    fVBO: Cardinal;
    fViewportWidth, fViewportHeight: Integer;

    fState: TKMBatchState; // To draw the next vertices with
    fBatchState: TKMBatchState; // To draw the collected vertices with
    fVertices: array of TKMBatchVertex; // Triangles in eye space
    fCount: Integer;

    fIsInPrimitive: Boolean;
    fPrimitive: TKMPrimitive;
    fPoints: array of TKMBatchVertex; // Vertices of the current primitive, between BeginPrimitive and EndPrimitive
    fPointsCount: Integer;
    fCurrent: TKMBatchVertex; // Last set attributes

    fLine: TKMLineState;
    fLineStack: array of TKMLineState;
    fLineStackCount: Integer;

    function IsSameState(const A, B: TKMBatchState): Boolean;
    procedure PrepareState(aShader: TKMShaderKind);
    procedure AddVertex(const aVertex: TKMBatchVertex);
    procedure AddTriangle(const A, B, C: TKMBatchVertex);
    procedure AddQuad(const A, B, C, D: TKMBatchVertex);
    procedure AddPoint(const A: TKMBatchVertex);
    procedure SnapLine(var A, B: TKMBatchVertex);
    procedure AddLine(A, B: TKMBatchVertex; var aStippleOffset: Integer);
    procedure AddLineAliased(A, B: TKMBatchVertex);
    procedure AddLineSmooth(A, B: TKMBatchVertex);
    procedure SetClipPart(aFrom, aTo: Single; var aMin, aMax: Integer);
  public
    // Until all of the renderers are ported, primitives have to be drawn immediately to keep the order with those drawn by glBegin/glEnd
    // See BeginBatch
    constructor Create(aImmediate: Boolean);
    destructor Destroy; override;

    // Back to the defaults. Called every frame, since an exception could have left anything behind
    procedure Reset;

    procedure SetViewport(aWidth, aHeight: Integer);

    // Draw everything collected so far. Has to be called before
    //  - changing any OpenGL state directly (stencil, depth, color mask ...)
    //  - drawing directly (f.e. VBO)
    // No need to call it on changing the state with the methods below
    procedure Flush;

    // Section without any glBegin/glEnd in it. Its primitives are collected even when the rest is drawn immediately,
    // which is several times faster. Sections could be nested, the outermost one draws. Use try/finally
    procedure BeginBatch;
    procedure EndBatch;

    // Kind of drawing, replaces BindTexture. Every method that draws has to choose it anew
    procedure UseFlat;
    procedure UseTexture(aTexId: Cardinal); // 0 is the same as UseFlat
    procedure UseAlphaTest(aTexId: Cardinal; aAlphaRef: Single); // Skips pixels with alpha <= aAlphaRef
    procedure UseTeamColor(aTexId, aMaskTexId: Cardinal); // Mask is painted with Color2 and mapped by TexCoord2

    // Replacements for the glBlendFunc, glLineWidth, glEnable(GL_LINE_SMOOTH), glLineStipple, glPointSize
    // They stay in effect until changed again, so set them back when you are done
    procedure BlendFunc(aSrc, aDst: Cardinal);
    procedure BlendFuncDefault;
    property LineWidth: Single read fLine.Width write fLine.Width; // In pixels
    property LineSmooth: Boolean read fLine.IsSmooth write fLine.IsSmooth;
    procedure LineStipple(aFactor: Integer; aPattern: Word); // Pattern $FFFF is a solid line
    property PointSize: Single read fLine.PointSize write fLine.PointSize; // In pixels
    procedure LineStateDefault; // Solid lines 1px wide, not smooth. Points of 1px

    // Replacements for the glPushAttrib(GL_LINE_BIT or GL_POINT_BIT) and glPopAttrib, for the 4 properties above
    procedure PushLineState;
    procedure PopLineState;

    // Replacements for the pairs of glClipPlane, which clip on both sides of an axis. Transformed by the modelview matrix
    procedure SetClipX(aLeft, aRight: Single);
    procedure SetClipY(aTop, aBottom: Single);
    procedure ReleaseClipX;
    procedure ReleaseClipY;

    // Replacements for the glBegin, glColor, glTexCoord, glVertex, glEnd. Color can be set outside of Begin/End too
    procedure BeginPrimitive(aPrimitive: TKMPrimitive);
    procedure Color(aColor: TColor4); overload;
    procedure Color(aR, aG, aB: Single; aA: Single = 1); overload;
    procedure Color2(aColor: TColor4); overload;
    procedure Color2(aR, aG, aB: Single; aA: Single = 1); overload;
    procedure TexCoord(aU, aV: Single);
    procedure TexCoord2(aU, aV: Single);
    procedure Vertex(aX, aY: Single; aZ: Single = 0);
    procedure VertexQuad(aX1, aY1, aX2, aY2, aX3, aY3, aX4, aY4: Single); // glkQuad
    procedure VertexRect(aLeft, aTop, aRight, aBottom: Single); // glkRect
    procedure EndPrimitive;

    // Shortcuts for the most common primitives
    procedure FillRect(aLeft, aTop, aRight, aBottom: Single; aColor: TColor4);
    procedure TextureRect(aLeft, aTop, aRight, aBottom, aU1, aV1, aU2, aV2: Single); // Uses current texture and color
  end;

var
  gRenderBatch: TKMRenderBatch;


implementation
uses
  Math,
  KM_Render;


{ TKMRenderBatch }
constructor TKMRenderBatch.Create(aImmediate: Boolean);
begin
  inherited Create;

  fImmediate := aImmediate;

  Reset;

  glGenBuffers(1, @fVBO);
end;


destructor TKMRenderBatch.Destroy;
begin
  glDeleteBuffers(1, @fVBO);

  inherited;
end;


procedure TKMRenderBatch.Reset;
begin
  fCount := 0;
  fPointsCount := 0;
  fIsInPrimitive := False;
  fBatchLevel := 0;
  fLineStackCount := 0;

  fCurrent.Color := $FFFFFFFF;
  fCurrent.Color2 := $FFFFFFFF;
  UseFlat;
  LineStateDefault;
  BlendFuncDefault;
  ReleaseClipX;
  ReleaseClipY;
end;


procedure TKMRenderBatch.SetViewport(aWidth, aHeight: Integer);
begin
  Flush;
  fViewportWidth := aWidth;
  fViewportHeight := aHeight;
end;


function TKMRenderBatch.IsSameState(const A, B: TKMBatchState): Boolean;
begin
  Result := (A.Shader = B.Shader)
        and (A.Texture = B.Texture) and (A.Texture2 = B.Texture2)
        and (A.AlphaRef = B.AlphaRef)
        and (A.BlendSrc = B.BlendSrc) and (A.BlendDst = B.BlendDst)
        and (A.IsClippedX = B.IsClippedX) and (A.IsClippedY = B.IsClippedY)
        and (A.ClipLeft = B.ClipLeft) and (A.ClipRight = B.ClipRight)
        and (A.ClipTop = B.ClipTop) and (A.ClipBottom = B.ClipBottom);
end;


// Has to be called before adding any vertices
procedure TKMRenderBatch.PrepareState(aShader: TKMShaderKind);
var
  state: TKMBatchState;
begin
  state := fState;
  state.Shader := aShader;
  if aShader in [skFlat, skLineSmooth] then
  begin
    state.Texture := 0;
    state.Texture2 := 0;
    state.AlphaRef := 0;
  end;

  if (fCount > 0) and not IsSameState(state, fBatchState) then
    Flush;

  fBatchState := state;
end;


procedure TKMRenderBatch.Flush;
var
  count: Integer;
  hasClip: Boolean;
  clipLeft, clipRight, clipTop, clipBottom: Integer;
begin
  if fCount = 0 then Exit;

  // Reset it right away, since BindTexture flushes the batch too
  count := fCount;
  fCount := 0;

  if fBatchState.Texture <> 0 then
    TKMRender.BindTexture(fBatchState.Texture);
  if fBatchState.Texture2 <> 0 then
  begin
    glActiveTexture(GL_TEXTURE1);
    glBindTexture(GL_TEXTURE_2D, fBatchState.Texture2);
    glActiveTexture(GL_TEXTURE0);
  end;

  glBlendFunc(fBatchState.BlendSrc, fBatchState.BlendDst);

  hasClip := fBatchState.IsClippedX or fBatchState.IsClippedY;
  if hasClip then
  begin
    clipLeft := 0;
    clipRight := fViewportWidth;
    clipTop := 0;
    clipBottom := fViewportHeight;
    if fBatchState.IsClippedX then
    begin
      clipLeft := fBatchState.ClipLeft;
      clipRight := Max(fBatchState.ClipRight, clipLeft);
    end;
    if fBatchState.IsClippedY then
    begin
      clipTop := fBatchState.ClipTop;
      clipBottom := Max(fBatchState.ClipBottom, clipTop);
    end;

    glEnable(GL_SCISSOR_TEST);
    glScissor(clipLeft, fViewportHeight - clipBottom, clipRight - clipLeft, clipBottom - clipTop); // Y axis goes up there
  end;

  // Giving the buffer new data as a whole detaches ("orphans") the old one, so there is no waiting for GPU to finish with it
  glBindBuffer(GL_ARRAY_BUFFER, fVBO);
  glBufferData(GL_ARRAY_BUFFER, count * SizeOf(TKMBatchVertex), @fVertices[0], GL_STREAM_DRAW);

  TKMRenderShaders.EnableAttribute(saPosition,  3, GL_FLOAT,         SizeOf(TKMBatchVertex), 0);
  TKMRenderShaders.EnableAttribute(saTexCoord,  2, GL_FLOAT,         SizeOf(TKMBatchVertex), 12);
  TKMRenderShaders.EnableAttribute(saTexCoord2, 2, GL_FLOAT,         SizeOf(TKMBatchVertex), 20);
  TKMRenderShaders.EnableAttribute(saColor,     4, GL_UNSIGNED_BYTE, SizeOf(TKMBatchVertex), 28);
  TKMRenderShaders.EnableAttribute(saColor2,    4, GL_UNSIGNED_BYTE, SizeOf(TKMBatchVertex), 32);
  gRenderShaders.Use(fBatchState.Shader, gRenderMatrix.Projection, fBatchState.AlphaRef);

  glDrawArrays(GL_TRIANGLES, 0, count);

  // Leave no traces, there could be other ways of drawing next
  gRenderShaders.Unuse;
  TKMRenderShaders.DisableAttribute(saPosition);
  TKMRenderShaders.DisableAttribute(saTexCoord);
  TKMRenderShaders.DisableAttribute(saTexCoord2);
  TKMRenderShaders.DisableAttribute(saColor);
  TKMRenderShaders.DisableAttribute(saColor2);
  glBindBuffer(GL_ARRAY_BUFFER, 0);
  if hasClip then
    glDisable(GL_SCISSOR_TEST);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
end;


procedure TKMRenderBatch.BeginBatch;
begin
  Inc(fBatchLevel);
end;


procedure TKMRenderBatch.EndBatch;
begin
  Assert(fBatchLevel > 0, 'TKMRenderBatch.EndBatch without BeginBatch');
  Dec(fBatchLevel);

  if fImmediate and (fBatchLevel = 0) then
    Flush;
end;


procedure TKMRenderBatch.UseFlat;
begin
  UseTexture(0);
end;


procedure TKMRenderBatch.UseTexture(aTexId: Cardinal);
begin
  fState.Texture := aTexId;
  fState.Texture2 := 0;
  fState.AlphaRef := 0;

  if aTexId = 0 then
    fState.Shader := skFlat
  else
  if TKMRender.IsMaskTexture(aTexId) then
    fState.Shader := skMask
  else
    fState.Shader := skTexture;
end;


procedure TKMRenderBatch.UseAlphaTest(aTexId: Cardinal; aAlphaRef: Single);
begin
  fState.Texture := aTexId;
  fState.Texture2 := 0;
  fState.AlphaRef := aAlphaRef;
  fState.Shader := skAlphaTest;
end;


procedure TKMRenderBatch.UseTeamColor(aTexId, aMaskTexId: Cardinal);
begin
  fState.Texture := aTexId;
  fState.Texture2 := aMaskTexId;
  fState.AlphaRef := 0;
  fState.Shader := skTeamColor;
end;


procedure TKMRenderBatch.BlendFunc(aSrc, aDst: Cardinal);
begin
  fState.BlendSrc := aSrc;
  fState.BlendDst := aDst;
end;


procedure TKMRenderBatch.BlendFuncDefault;
begin
  BlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
end;


procedure TKMRenderBatch.LineStipple(aFactor: Integer; aPattern: Word);
begin
  fLine.Factor := Max(aFactor, 1);
  fLine.Pattern := aPattern;
end;


procedure TKMRenderBatch.LineStateDefault;
begin
  LineWidth := 1;
  LineSmooth := False;
  LineStipple(1, $FFFF);
  PointSize := 1;
end;


procedure TKMRenderBatch.PushLineState;
begin
  if fLineStackCount = Length(fLineStack) then
    SetLength(fLineStack, fLineStackCount + 16);
  fLineStack[fLineStackCount] := fLine;
  Inc(fLineStackCount);
end;


procedure TKMRenderBatch.PopLineState;
begin
  Assert(fLineStackCount > 0, 'TKMRenderBatch.PopLineState without PushLineState');
  Dec(fLineStackCount);
  fLine := fLineStack[fLineStackCount];
end;


procedure TKMRenderBatch.SetClipPart(aFrom, aTo: Single; var aMin, aMax: Integer);
begin
  // Pixel is visible if its center is
  aMin := Max(Ceil(aFrom - 0.5), 0);
  aMax := Max(Ceil(aTo - 0.5), 0);
end;


procedure TKMRenderBatch.SetClipX(aLeft, aRight: Single);
var
  y, z: Single;
begin
  y := 0;
  z := 0;
  gRenderMatrix.Transform(aLeft, y, z);
  y := 0;
  z := 0;
  gRenderMatrix.Transform(aRight, y, z);

  fState.IsClippedX := True;
  SetClipPart(aLeft, aRight, fState.ClipLeft, fState.ClipRight);
end;


procedure TKMRenderBatch.SetClipY(aTop, aBottom: Single);
var
  x, z: Single;
begin
  x := 0;
  z := 0;
  gRenderMatrix.Transform(x, aTop, z);
  x := 0;
  z := 0;
  gRenderMatrix.Transform(x, aBottom, z);

  fState.IsClippedY := True;
  SetClipPart(aTop, aBottom, fState.ClipTop, fState.ClipBottom);
end;


procedure TKMRenderBatch.ReleaseClipX;
begin
  fState.IsClippedX := False;
  fState.ClipLeft := 0;
  fState.ClipRight := 0;
end;


procedure TKMRenderBatch.ReleaseClipY;
begin
  fState.IsClippedY := False;
  fState.ClipTop := 0;
  fState.ClipBottom := 0;
end;


procedure TKMRenderBatch.AddVertex(const aVertex: TKMBatchVertex);
begin
  if fCount = Length(fVertices) then
    SetLength(fVertices, Max(fCount * 2, 1024));

  fVertices[fCount] := aVertex;
  Inc(fCount);
end;


procedure TKMRenderBatch.AddTriangle(const A, B, C: TKMBatchVertex);
begin
  AddVertex(A);
  AddVertex(B);
  AddVertex(C);
end;


// Vertices go around the quad
procedure TKMRenderBatch.AddQuad(const A, B, C, D: TKMBatchVertex);
begin
  AddTriangle(A, B, D);
  AddTriangle(B, C, D);
end;


const
  // OpenGL has its own rules for points and lines with edges going right through the centers of pixels (very common in UI).
  // Move them slightly to get the same pixels, and not to depend on rounding errors
  NUDGE = 1 / 64;
  // Precision of coordinates that GPUs have. Slanted lines must not be moved by more than that, or else they get other pixels
  SUBPIXEL = 1 / 256;


procedure TKMRenderBatch.AddPoint(const A: TKMBatchVertex);
var
  size: Single;
  v: array [0..3] of TKMBatchVertex;
  I: Integer;
begin
  size := Max(Round(fLine.PointSize), 1) / 2;
  for I := 0 to 3 do
    v[I] := A;
  v[0].X := A.X - size + NUDGE; v[0].Y := A.Y - size - NUDGE;
  v[1].X := A.X + size + NUDGE; v[1].Y := A.Y - size - NUDGE;
  v[2].X := A.X + size + NUDGE; v[2].Y := A.Y + size - NUDGE;
  v[3].X := A.X - size + NUDGE; v[3].Y := A.Y + size - NUDGE;
  AddQuad(v[0], v[1], v[2], v[3]);
end;


function MixVertex(const A, B: TKMBatchVertex; aPos: Single): TKMBatchVertex;
var
  I: Integer;
  cA, cB, cRes: PByte;
begin
  Result := A;
  Result.X := A.X + (B.X - A.X) * aPos;
  Result.Y := A.Y + (B.Y - A.Y) * aPos;
  Result.Z := A.Z + (B.Z - A.Z) * aPos;

  if A.Color = B.Color then Exit;

  cA := @A.Color;
  cB := @B.Color;
  cRes := @Result.Color;
  for I := 0 to 3 do
  begin
    cRes^ := Round(cA^ + (cB^ - cA^) * aPos);
    Inc(cA);
    Inc(cB);
    Inc(cRes);
  end;
end;


// Move the ends of an aliased line along it to the border between two pixels, so that it has the same pixels as in OpenGL
// Pixels there have a diamond in them: |x| + |y| < 0.5 from the center. Line draws a pixel when it leaves the diamond.
// Width of the line does not matter. Hence lines that go on from where the previous one ended neither draw the pixel twice nor leave a gap
procedure TKMRenderBatch.SnapLine(var A, B: TKMBatchVertex);

  procedure RoundToSubpixel(var aValue: Single);
  begin
    aValue := Round(aValue / SUBPIXEL) * SUBPIXEL;
  end;

  function GetBorder(aMajor, aMinor, aNudge: Single; aDir: TValueSign): Single;
  var
    center, passed: Single;
  begin
    center := Floor(aMajor) + 0.5;
    passed := (aMajor - center) * aDir;
    if (passed > 0) and (passed + Abs(aMinor - Floor(aMinor + aNudge) - 0.5) >= 0.5) then
      Result := center + aDir / 2
    else
      Result := center - aDir / 2;
  end;

var
  dx, dy, border: Single;
begin
  RoundToSubpixel(A.X);
  RoundToSubpixel(A.Y);
  RoundToSubpixel(B.X);
  RoundToSubpixel(B.Y);

  dx := B.X - A.X;
  dy := B.Y - A.Y;
  if (dx = 0) and (dy = 0) then Exit;

  if Abs(dx) >= Abs(dy) then
  begin
    border := GetBorder(A.X, A.Y, SUBPIXEL / 2, Sign(dx));
    A.Y := A.Y + (border - A.X) * dy / dx;
    A.X := border;
    border := GetBorder(B.X, B.Y, SUBPIXEL / 2, Sign(dx));
    B.Y := B.Y + (border - B.X) * dy / dx;
    B.X := border;
  end
  else
  begin
    border := GetBorder(A.Y, A.X, -SUBPIXEL / 2, Sign(dy));
    A.X := A.X + (border - A.Y) * dx / dy;
    A.Y := border;
    border := GetBorder(B.Y, B.X, -SUBPIXEL / 2, Sign(dy));
    B.X := B.X + (border - B.Y) * dx / dy;
    B.Y := border;
  end;
end;


// Eye space is the same as pixels in rm2D, that is where the line width and stipple are measured
// aStippleOffset - pixels of the pattern used by the previous segments
procedure TKMRenderBatch.AddLine(A, B: TKMBatchVertex; var aStippleOffset: Integer);

  procedure AddSegment(const aFrom, aTo: TKMBatchVertex);
  begin
    if fLine.IsSmooth then
      AddLineSmooth(aFrom, aTo)
    else
      AddLineAliased(aFrom, aTo);
  end;

  function IsBitSet(aPixel: Integer): Boolean;
  begin
    Result := fLine.Pattern and (1 shl ((aStippleOffset + aPixel) div fLine.Factor mod 16)) <> 0;
  end;

var
  len: Single;
  I, start, pixels: Integer;
begin
  // OpenGL counts pixels along the longer axis
  len := Max(Abs(B.X - A.X), Abs(B.Y - A.Y));
  if len = 0 then Exit;

  if not fLine.IsSmooth then
  begin
    SnapLine(A, B);
    len := Max(Abs(B.X - A.X), Abs(B.Y - A.Y));
    if len = 0 then Exit;
  end;

  if fLine.Pattern = $FFFF then
  begin
    AddSegment(A, B);
    Exit;
  end;

  // Draw every run of the set bits as a separate line
  pixels := Ceil(len - NUDGE);
  I := 0;
  while I < pixels do
  begin
    start := I;
    while (I < pixels) and IsBitSet(I) do
      Inc(I);
    if I > start then
      AddSegment(MixVertex(A, B, start / len), MixVertex(A, B, Min(I / len, 1)));
    while (I < pixels) and not IsBitSet(I) do
      Inc(I);
  end;
  Inc(aStippleOffset, pixels);
end;


// Covers the same pixels as OpenGL does with GL_LINES. Ends are on the borders between pixels, see SnapLine
// Lines that are closer to horizontal ones have their width measured vertically, others horizontally
procedure TKMRenderBatch.AddLineAliased(A, B: TKMBatchVertex);
var
  width: Single;
  A2, B2: TKMBatchVertex;
begin
  width := Max(Round(fLine.Width), 1);
  if Abs(B.X - A.X) >= Abs(B.Y - A.Y) then
  begin
    A.Y := A.Y - width / 2 + SUBPIXEL;
    B.Y := B.Y - width / 2 + SUBPIXEL;
    A2 := A;
    B2 := B;
    A2.Y := A.Y + width;
    B2.Y := B.Y + width;
  end
  else
  begin
    A.X := A.X - width / 2 - SUBPIXEL;
    B.X := B.X - width / 2 - SUBPIXEL;
    A2 := A;
    B2 := B;
    A2.X := A.X + width;
    B2.X := B.X + width;
  end;

  AddQuad(A, B, B2, A2);
end;


procedure TKMRenderBatch.AddLineSmooth(A, B: TKMBatchVertex);
var
  dx, dy, len, side: Single;
  A2, B2: TKMBatchVertex;
begin
  dx := B.X - A.X;
  dy := B.Y - A.Y;
  len := Sqrt(Sqr(dx) + Sqr(dy));
  dx := dx / len;
  dy := dy / len;

  // Line is half a pixel bigger on all sides, shader fades it out there
  side := fLine.Width / 2 + 0.5;
  A.X := A.X - dx / 2;
  A.Y := A.Y - dy / 2;
  B.X := B.X + dx / 2;
  B.Y := B.Y + dy / 2;

  A.U := -side;
  A.V := fLine.Width / 2;
  A.U2 := -0.5;
  A.V2 := len;
  B.U := A.U;
  B.V := A.V;
  B.U2 := len + 0.5;
  B.V2 := A.V2;
  A2 := A;
  B2 := B;
  A2.U := side;
  B2.U := side;

  A.X := A.X + dy * side;
  A.Y := A.Y - dx * side;
  B.X := B.X + dy * side;
  B.Y := B.Y - dx * side;
  A2.X := A2.X - dy * side;
  A2.Y := A2.Y + dx * side;
  B2.X := B2.X - dy * side;
  B2.Y := B2.Y + dx * side;

  AddQuad(A, B, B2, A2);
end;


procedure TKMRenderBatch.BeginPrimitive(aPrimitive: TKMPrimitive);
begin
  Assert(not fIsInPrimitive, 'TKMRenderBatch.BeginPrimitive before EndPrimitive of the previous one');
  fIsInPrimitive := True;
  fPrimitive := aPrimitive;
  fPointsCount := 0;
end;


function ToColor4(aR, aG, aB, aA: Single): TColor4;

  function ToByte(aValue: Single): Cardinal;
  begin
    Result := Round(EnsureRange(aValue, 0, 1) * 255);
  end;

begin
  Result := ToByte(aR) or (ToByte(aG) shl 8) or (ToByte(aB) shl 16) or (ToByte(aA) shl 24);
end;


procedure TKMRenderBatch.Color(aColor: TColor4);
begin
  fCurrent.Color := aColor;
end;


procedure TKMRenderBatch.Color(aR, aG, aB: Single; aA: Single = 1);
begin
  fCurrent.Color := ToColor4(aR, aG, aB, aA);
end;


procedure TKMRenderBatch.Color2(aColor: TColor4);
begin
  fCurrent.Color2 := aColor;
end;


procedure TKMRenderBatch.Color2(aR, aG, aB: Single; aA: Single = 1);
begin
  fCurrent.Color2 := ToColor4(aR, aG, aB, aA);
end;


procedure TKMRenderBatch.TexCoord(aU, aV: Single);
begin
  fCurrent.U := aU;
  fCurrent.V := aV;
end;


procedure TKMRenderBatch.TexCoord2(aU, aV: Single);
begin
  fCurrent.U2 := aU;
  fCurrent.V2 := aV;
end;


procedure TKMRenderBatch.Vertex(aX, aY: Single; aZ: Single = 0);
begin
  if fPointsCount = Length(fPoints) then
    SetLength(fPoints, Max(fPointsCount * 2, 256));

  gRenderMatrix.Transform(aX, aY, aZ);
  fCurrent.X := aX;
  fCurrent.Y := aY;
  fCurrent.Z := aZ;
  fPoints[fPointsCount] := fCurrent;
  Inc(fPointsCount);
end;


procedure TKMRenderBatch.VertexQuad(aX1, aY1, aX2, aY2, aX3, aY3, aX4, aY4: Single);
begin
  Vertex(aX1, aY1);
  Vertex(aX2, aY2);
  Vertex(aX3, aY3);
  Vertex(aX4, aY4);
end;


procedure TKMRenderBatch.VertexRect(aLeft, aTop, aRight, aBottom: Single);
begin
  VertexQuad(aLeft, aTop, aRight, aTop, aRight, aBottom, aLeft, aBottom);
end;


procedure TKMRenderBatch.EndPrimitive;
var
  I, stippleOffset: Integer;
begin
  Assert(fIsInPrimitive, 'TKMRenderBatch.EndPrimitive without BeginPrimitive');
  fIsInPrimitive := False;
  if fPointsCount = 0 then Exit;

  if fPrimitive in [prLines, prLineStrip, prLineLoop] then
  begin
    // There are no textured lines in the game
    if fLine.IsSmooth then
      PrepareState(skLineSmooth)
    else
      PrepareState(skFlat);
  end
  else
    PrepareState(fState.Shader);

  stippleOffset := 0;
  case fPrimitive of
    prTriangles:      for I := 0 to fPointsCount div 3 - 1 do
                        AddTriangle(fPoints[I*3], fPoints[I*3 + 1], fPoints[I*3 + 2]);
    prTriangleStrip:  for I := 0 to fPointsCount - 3 do
                        AddTriangle(fPoints[I], fPoints[I + 1], fPoints[I + 2]);
    prPolygon:        for I := 1 to fPointsCount - 2 do
                        AddTriangle(fPoints[0], fPoints[I], fPoints[I + 1]);
    prQuads:          for I := 0 to fPointsCount div 4 - 1 do
                        AddQuad(fPoints[I*4], fPoints[I*4 + 1], fPoints[I*4 + 2], fPoints[I*4 + 3]);
    prQuadStrip:      for I := 0 to fPointsCount div 2 - 2 do
                        AddQuad(fPoints[I*2], fPoints[I*2 + 1], fPoints[I*2 + 3], fPoints[I*2 + 2]);
    prLines:          for I := 0 to fPointsCount div 2 - 1 do
                      begin
                        stippleOffset := 0; // Pattern starts anew for every line, but goes on along the strips
                        AddLine(fPoints[I*2], fPoints[I*2 + 1], stippleOffset);
                      end;
    prLineStrip,
    prLineLoop:       begin
                        for I := 0 to fPointsCount - 2 do
                          AddLine(fPoints[I], fPoints[I + 1], stippleOffset);
                        if fPrimitive = prLineLoop then
                          AddLine(fPoints[fPointsCount - 1], fPoints[0], stippleOffset);
                      end;
    prPoints:         for I := 0 to fPointsCount - 1 do
                        AddPoint(fPoints[I]);
  end;
  fPointsCount := 0;

  if (fImmediate and (fBatchLevel = 0)) or (fCount >= MAX_VERTICES) then
    Flush;
end;


procedure TKMRenderBatch.FillRect(aLeft, aTop, aRight, aBottom: Single; aColor: TColor4);
begin
  UseFlat;
  Color(aColor);
  BeginPrimitive(prQuads);
    VertexRect(aLeft, aTop, aRight, aBottom);
  EndPrimitive;
end;


procedure TKMRenderBatch.TextureRect(aLeft, aTop, aRight, aBottom, aU1, aV1, aU2, aV2: Single);
begin
  BeginPrimitive(prQuads);
    TexCoord(aU1, aV1); Vertex(aLeft,  aTop);
    TexCoord(aU2, aV1); Vertex(aRight, aTop);
    TexCoord(aU2, aV2); Vertex(aRight, aBottom);
    TexCoord(aU1, aV2); Vertex(aLeft,  aBottom);
  EndPrimitive;
end;


end.
