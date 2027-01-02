program RenderTest;
// Checks that TKMRenderBatch draws the same pixels as glBegin/glEnd did, and that OpenGL ES draws the same as the desktop OpenGL
//   RenderTest           desktop OpenGL: compares the batch with glBegin/glEnd and saves the pixels of the batch to RenderTest.ref
//   RenderTest --gles    OpenGL ES 3 (--gles=2 for OpenGL ES 2): compares the batch with RenderTest.ref
//   RenderTest --bench   measures the time it takes to draw sprites instead, can be used together with --gles
// Build and run all of them with Utils/RenderTest/run.sh. It does not need the game data nor a display
{$I ..\..\KaM_Remake.inc}
uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  SysUtils, Classes, Math,
  SDL2, dglOpenGL, KromOGLUtils,
  KM_Defaults, KM_Log, KM_RenderTypes, KM_RenderControl, KM_Render,
  KM_RenderBatch, KM_RenderMatrix, KM_RenderShaders, KM_RenderUI;

const
  SIZE = 256; // Of the picture
  TEX_SIZE = 32;
  ROUNDING = 2; // Colors are rounded several times on their way

type
  TKMPixels = array [0..SIZE * SIZE - 1] of Cardinal;
  // Something a case draws in two ways
  TKMDrawMode = (dmLegacy, dmBatch);
  TKMDrawProc = procedure(aMode: TKMDrawMode);

var
  Reference: TMemoryStream;
  FailedCount: Integer;
  TexColor, TexAlpha, TexMask, TexSprite, TexBuild: Cardinal;


procedure MakeTextures;
var
  I, K: Integer;
  color, alpha, mask: array [0..TEX_SIZE - 1, 0..TEX_SIZE - 1] of Cardinal;

  // OpenGL ES 2 has more bits for the tfRGB5A1. Use only those colors that do not need them
  function ToByte(aValue: Integer): Cardinal;
  begin
    Result := Round(aValue * 255 / 31);
  end;

begin
  for I := 0 to TEX_SIZE - 1 do
    for K := 0 to TEX_SIZE - 1 do
    begin
      color[I, K] := ToByte(K) or ToByte(I) shl 8 or ToByte(I xor K) shl 16;
      alpha[I, K] := color[I, K] or Cardinal((I + K) * 255 div (TEX_SIZE * 2 - 2)) shl 24;
      mask[I, K] := $00FFFFFF or Cardinal(K * 255 div (TEX_SIZE - 1)) shl 24;
      // Cut the corner off, as most of the sprites have transparent parts
      if I + K > 8 then
        color[I, K] := color[I, K] or $FF000000;
    end;

  TexColor := TKMRender.GenTexture(TEX_SIZE, TEX_SIZE, @color, tfRGB5A1, ftNearest, ftNearest);
  TexAlpha := TKMRender.GenTexture(TEX_SIZE, TEX_SIZE, @alpha, tfRGBA8, ftNearest, ftNearest);
  TexMask := TKMRender.GenTexture(TEX_SIZE, TEX_SIZE, @mask, tfAlpha8, ftNearest, ftNearest);
end;


// Body of a sprite with its shadow below, and a mask for the construction of a house: the lower the row, the sooner it is built
procedure MakeSprites;
var
  I, K: Integer;
  sprite, build: array [0..TEX_SIZE - 1, 0..TEX_SIZE - 1] of Cardinal;
  shadow: Single;
begin
  for I := 0 to TEX_SIZE - 1 do
    for K := 0 to TEX_SIZE - 1 do
    begin
      shadow := 1 - Sqr((K - 15.5) / 15) - Sqr((I - 25.5) / 6);
      if (I in [3..24]) and (K in [6..25]) then
        sprite[I, K] := $FF000000 or Cardinal(K * 8) or Cardinal(I * 8) shl 8 or Cardinal(I xor K) shl 19
      else
        sprite[I, K] := Cardinal(Round(Max(shadow, 0) * 160)) shl 24;
      build[I, K] := $00FFFFFF or Cardinal(I * 7 + (I xor K) mod 8) shl 24;
    end;

  TexSprite := TKMRender.GenTexture(TEX_SIZE, TEX_SIZE, @sprite[0, 0], tfRGBA8, ftNearest, ftNearest);
  TexBuild := TKMRender.GenTexture(TEX_SIZE, TEX_SIZE, @build[0, 0], tfAlpha8, ftNearest, ftNearest);
end;


procedure LegacyTextureRect(aTexId: Cardinal; aLeft, aTop, aRight, aBottom: Single);
begin
  TKMRender.BindTexture(aTexId);
  glBegin(GL_QUADS);
    glTexCoord2f(0, 0); glVertex2f(aLeft,  aTop);
    glTexCoord2f(1, 0); glVertex2f(aRight, aTop);
    glTexCoord2f(1, 1); glVertex2f(aRight, aBottom);
    glTexCoord2f(0, 1); glVertex2f(aLeft,  aBottom);
  glEnd;
end;


procedure DrawFlat(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glBegin(GL_QUADS);
      glColor4ub(255, 0, 0, 255);  glkRect(10, 10, 100, 60);
      glColor4ub(0, 255, 0, 128);  glkRect(50, 30, 200, 90);
      glColor4ub(0, 80, 255, 64);  glkQuad(20, 120, 230, 100, 200, 240, 60, 200);
    glEnd;
  end
  else
  begin
    gRenderBatch.FillRect(10, 10, 100, 60, $FF0000FF);
    gRenderBatch.FillRect(50, 30, 200, 90, $8000FF00);
    gRenderBatch.Color($40FF5000);
    gRenderBatch.BeginPrimitive(prQuads);
      gRenderBatch.VertexQuad(20, 120, 230, 100, 200, 240, 60, 200);
    gRenderBatch.EndPrimitive;
  end;
end;


procedure DrawGradients(aMode: TKMDrawMode);
const
  COLORS: array [0..5] of TColor4 = ($FF0000FF, $FF00FF00, $80FF0000, $FFFFFFFF, $00FF00FF, $FF00FFFF);
  PRIMITIVE_GL: array [0..4] of Cardinal = (GL_QUADS, GL_QUAD_STRIP, GL_POLYGON, GL_TRIANGLES, GL_TRIANGLE_STRIP);
  PRIMITIVE: array [0..4] of TKMPrimitive = (prQuads, prQuadStrip, prPolygon, prTriangles, prTriangleStrip);
  // Order of vertices of a strip and of a polygon
  X: array [Boolean, 0..5] of Single = ((5, 5, 60, 55, 115, 115), (5, 60, 115, 115, 60, 5));
  Y: array [Boolean, 0..5] of Single = ((5, 65, 15, 75, 5, 65), (15, 5, 15, 65, 75, 65));

  // Drivers are free to choose the diagonal they split quads along. It is not visible as long as the gradient is even
  function GetColor(aPrimitive: TKMPrimitive; aIndex: Integer; aX, aY: Single): TColor4;
  begin
    if aPrimitive in [prQuads, prQuadStrip] then
      Result := $FF000000 or Cardinal(Round(aX * 2)) or Cardinal(Round(aY * 2)) shl 8
    else
      Result := COLORS[aIndex];
  end;

var
  I, K, last: Integer;
  isAround: Boolean;
  color: TColor4;
begin
  if aMode = dmLegacy then
    TKMRender.BindTexture(0)
  else
    gRenderBatch.UseFlat;

  for I := 0 to High(PRIMITIVE) do
  begin
    isAround := PRIMITIVE[I] in [prQuads, prPolygon];
    last := IfThen(PRIMITIVE[I] = prQuads, 3, 5);

    gRenderMatrix.Push;
    gRenderMatrix.Translate(I mod 2 * 128, I div 2 * 85);
    if aMode = dmLegacy then
    begin
      glBegin(PRIMITIVE_GL[I]);
      for K := 0 to last do
      begin
        color := GetColor(PRIMITIVE[I], K, X[isAround, K], Y[isAround, K]);
        glColor4ubv(@color);
        glVertex2f(X[isAround, K], Y[isAround, K]);
      end;
      glEnd;
    end
    else
    begin
      gRenderBatch.BeginPrimitive(PRIMITIVE[I]);
      for K := 0 to last do
      begin
        gRenderBatch.Color(GetColor(PRIMITIVE[I], K, X[isAround, K], Y[isAround, K]));
        gRenderBatch.Vertex(X[isAround, K], Y[isAround, K]);
      end;
      gRenderBatch.EndPrimitive;
    end;
    gRenderMatrix.Pop;
  end;
end;


// Same matrix operations as TKMRenderPool has
procedure DrawTransformed(aMode: TKMDrawMode);
begin
  gRenderMatrix.Push;
    gRenderMatrix.Translate(SIZE / 2, SIZE / 2);
    gRenderMatrix.Scale(1.5, 1.5, 1 / 256);
    gRenderMatrix.Translate(-20, 10, -5);
    gRenderMatrix.Rotate(15, 1, 0, 0);
    gRenderMatrix.Rotate(30, 0, 0, 1);

    if aMode = dmLegacy then
    begin
      glColor4f(1, 1, 1, 1);
      LegacyTextureRect(TexColor, -40, -40, 40, 40);
    end
    else
    begin
      gRenderBatch.UseTexture(TexColor);
      gRenderBatch.Color(icWhite);
      gRenderBatch.TextureRect(-40, -40, 40, 40, 0, 0, 1, 1);
    end;
  gRenderMatrix.Pop;
end;


procedure DrawTextured(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    glColor4f(1, 1, 1, 1);          LegacyTextureRect(TexColor, 10, 10, 42, 42);
    glColor4f(1, 1, 1, 1);          LegacyTextureRect(TexAlpha, 60, 10, 188, 138);
    glColor4f(0.33, 0.33, 0.33, 1); LegacyTextureRect(TexColor, 10, 60, 42, 92);
    glColor4f(1, 0.5, 0, 0.5);      LegacyTextureRect(TexColor, 100, 100, 228, 228);
  end
  else
  begin
    gRenderBatch.UseTexture(TexColor);
    gRenderBatch.Color(1, 1, 1);          gRenderBatch.TextureRect(10, 10, 42, 42, 0, 0, 1, 1);
    gRenderBatch.UseTexture(TexAlpha);
    gRenderBatch.Color(1, 1, 1);          gRenderBatch.TextureRect(60, 10, 188, 138, 0, 0, 1, 1);
    gRenderBatch.UseTexture(TexColor);
    gRenderBatch.Color(0.33, 0.33, 0.33); gRenderBatch.TextureRect(10, 60, 42, 92, 0, 0, 1, 1);
    gRenderBatch.Color(1, 0.5, 0, 0.5);   gRenderBatch.TextureRect(100, 100, 228, 228, 0, 0, 1, 1);
  end;
end;


procedure DrawMask(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    glColor4ub(255, 128, 0, 255); LegacyTextureRect(TexMask, 10, 10, 138, 138);
    glColor4ub(0, 200, 90, 100);  LegacyTextureRect(TexMask, 100, 100, 228, 228);
  end
  else
  begin
    gRenderBatch.UseTexture(TexMask);
    gRenderBatch.Color($FF0080FF); gRenderBatch.TextureRect(10, 10, 138, 138, 0, 0, 1, 1);
    gRenderBatch.Color($645AC800); gRenderBatch.TextureRect(100, 100, 228, 228, 0, 0, 1, 1);
  end;
end;


procedure DrawAlphaTest(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    glEnable(GL_ALPHA_TEST);
    glColor4f(1, 1, 1, 1);
    glAlphaFunc(GL_GREATER, 0.45); LegacyTextureRect(TexAlpha, 10, 10, 138, 138);
    glAlphaFunc(GL_GREATER, 0);   LegacyTextureRect(TexColor, 100, 100, 228, 228);
    glDisable(GL_ALPHA_TEST);
  end
  else
  begin
    gRenderBatch.Color(icWhite);
    gRenderBatch.UseAlphaTest(TexAlpha, 0.45); gRenderBatch.TextureRect(10, 10, 138, 138, 0, 0, 1, 1);
    gRenderBatch.UseAlphaTest(TexColor, 0);   gRenderBatch.TextureRect(100, 100, 228, 228, 0, 0, 1, 1);
  end;
end;


procedure DrawTeamColor(aMode: TKMDrawMode);

  procedure DrawPair(aTexId: Cardinal; aLeft, aTop, aRight, aBottom: Integer; aColor, aTeamColor: TColor4);
  begin
    if aMode = dmLegacy then
    begin
      glColor4ubv(@aColor);     LegacyTextureRect(aTexId, aLeft, aTop, aRight, aBottom);
      glColor4ubv(@aTeamColor); LegacyTextureRect(TexMask, aLeft, aTop, aRight, aBottom);
    end
    else
    begin
      gRenderBatch.UseTeamColor(aTexId, TexMask);
      gRenderBatch.Color(aColor);
      gRenderBatch.Color2(aTeamColor);
      gRenderBatch.BeginPrimitive(prQuads);
        gRenderBatch.TexCoord(0, 0); gRenderBatch.TexCoord2(0, 0); gRenderBatch.Vertex(aLeft,  aTop);
        gRenderBatch.TexCoord(1, 0); gRenderBatch.TexCoord2(1, 0); gRenderBatch.Vertex(aRight, aTop);
        gRenderBatch.TexCoord(1, 1); gRenderBatch.TexCoord2(1, 1); gRenderBatch.Vertex(aRight, aBottom);
        gRenderBatch.TexCoord(0, 1); gRenderBatch.TexCoord2(0, 1); gRenderBatch.Vertex(aLeft,  aBottom);
      gRenderBatch.EndPrimitive;
    end;
  end;

begin
  DrawPair(TexColor, 10, 10, 138, 138, $FFFFFFFF, $FF0000FF);
  DrawPair(TexAlpha, 100, 100, 228, 228, $FFFFFFFF, $FF00FFFF);
  DrawPair(TexAlpha, 150, 10, 214, 74, $80A0A0A0, $80FF8000);
end;


procedure DrawBlending(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    glColor4f(0.6, 0.6, 0.6, 1);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE);  LegacyTextureRect(TexColor, 10, 10, 138, 138);
    glBlendFunc(GL_SRC_ALPHA, GL_ZERO); LegacyTextureRect(TexColor, 100, 100, 228, 228);
    glBlendFunc(GL_DST_COLOR, GL_ONE);  LegacyTextureRect(0, 60, 60, 200, 200);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  end
  else
  begin
    gRenderBatch.Color(0.6, 0.6, 0.6);
    gRenderBatch.UseTexture(TexColor);
    gRenderBatch.BlendFunc(GL_SRC_ALPHA, GL_ONE);  gRenderBatch.TextureRect(10, 10, 138, 138, 0, 0, 1, 1);
    gRenderBatch.BlendFunc(GL_SRC_ALPHA, GL_ZERO); gRenderBatch.TextureRect(100, 100, 228, 228, 0, 0, 1, 1);
    gRenderBatch.UseFlat;
    gRenderBatch.BlendFunc(GL_DST_COLOR, GL_ONE);  gRenderBatch.TextureRect(60, 60, 200, 200, 0, 0, 1, 1);
    gRenderBatch.BlendFuncDefault;
  end;
end;


procedure DrawClipped(aMode: TKMDrawMode);

  procedure SetPlane(aIndex: Integer; A, B, D: Double);
  var
    plane: array [0..3] of Double;
  begin
    plane[0] := A;
    plane[1] := B;
    plane[2] := 0;
    plane[3] := D;
    glEnable(GL_CLIP_PLANE0 + aIndex);
    glClipPlane(GL_CLIP_PLANE0 + aIndex, @plane);
  end;

var
  I: Integer;
begin
  gRenderMatrix.Push;
  gRenderMatrix.Translate(10, 20);
  if aMode = dmLegacy then
  begin
    glColor4f(1, 1, 1, 1);
    LegacyTextureRect(TexColor, 130, 5, 194, 69);
    SetPlane(0, 1, 0, -30);  // X >= 30
    SetPlane(1, -1, 0, 150); // X <= 150
    LegacyTextureRect(TexColor, 0, 0, 128, 128);
    SetPlane(2, 0, 1, -100); // Y >= 100
    SetPlane(3, 0, -1, 170); // Y <= 170
    LegacyTextureRect(TexColor, 60, 60, 188, 188);
    for I := 0 to 3 do
      glDisable(GL_CLIP_PLANE0 + I);
    LegacyTextureRect(TexColor, 190, 190, 222, 222);
  end
  else
  begin
    gRenderBatch.UseTexture(TexColor);
    gRenderBatch.Color(icWhite);
    gRenderBatch.TextureRect(130, 5, 194, 69, 0, 0, 1, 1);
    TKMRenderUI.SetupClipX(30, 150);
    gRenderBatch.TextureRect(0, 0, 128, 128, 0, 0, 1, 1);
    TKMRenderUI.SetupClipY(100, 170);
    gRenderBatch.TextureRect(60, 60, 188, 188, 0, 0, 1, 1);
    TKMRenderUI.ReleaseClipX;
    TKMRenderUI.ReleaseClipY;
    gRenderBatch.TextureRect(190, 190, 222, 222, 0, 0, 1, 1);
  end;
  gRenderMatrix.Pop;
end;


// Lines in all of the directions
procedure DrawStar(aMode: TKMDrawMode; aX, aY, aRadius: Single);
const
  DIR: array [0..11, 0..1] of Single = (
    (1, 0), (1, 0.25), (1, 0.7), (0.7, 1), (0.25, 1), (0, 1), (-0.3, 1), (-1, 0.8), (-1, 0), (-1, -0.4), (0, -1), (0.6, -1));
var
  I: Integer;
begin
  if aMode = dmLegacy then
    glBegin(GL_LINES)
  else
    gRenderBatch.BeginPrimitive(prLines);

  for I := 0 to High(DIR) do
    if aMode = dmLegacy then
    begin
      glVertex2f(aX + DIR[I, 0] * 5,       aY + DIR[I, 1] * 5);
      glVertex2f(aX + DIR[I, 0] * aRadius, aY + DIR[I, 1] * aRadius);
    end
    else
    begin
      gRenderBatch.Vertex(aX + DIR[I, 0] * 5,       aY + DIR[I, 1] * 5);
      gRenderBatch.Vertex(aX + DIR[I, 0] * aRadius, aY + DIR[I, 1] * aRadius);
    end;

  if aMode = dmLegacy then
    glEnd
  else
    gRenderBatch.EndPrimitive;
end;


procedure DrawLines(aMode: TKMDrawMode);
var
  I: Integer;
begin
  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glColor4ub(255, 220, 0, 160);
  end
  else
    gRenderBatch.Color($A000DCFF);

  for I := 0 to 3 do
  begin
    if aMode = dmLegacy then
      glLineWidth(I + 1)
    else
      gRenderBatch.LineWidth := I + 1;

    DrawStar(aMode, 64.5 + I mod 2 * 128, 64.5 + I div 2 * 128, 50);
  end;

  if aMode = dmLegacy then
    glLineWidth(1)
  else
    gRenderBatch.LineWidth := 1;
end;


// Outlines the way UI and debug layers have them, both through the centers and through the corners of pixels
procedure DrawOutlines(aMode: TKMDrawMode);
var
  I, width: Integer;
  shift: Single;
begin
  if aMode = dmLegacy then
    TKMRender.BindTexture(0);

  for I := 0 to 7 do
  begin
    width := I div 2 + 1;
    shift := I mod 2 / 2;
    gRenderMatrix.Push;
    gRenderMatrix.Translate(I mod 4 * 64, I div 4 * 64);
    if aMode = dmLegacy then
    begin
      glLineWidth(width);
      glColor4ub(255, 255, 255, 128);
      glBegin(GL_LINE_LOOP);
        glkRect(10 + shift, 10 + shift, 50 + shift, 40 + shift);
      glEnd;
      glBegin(GL_LINE_STRIP);
        glVertex2f(15 + shift, 15 + shift);
        glVertex2f(30 + shift, 15 + shift);
        glVertex2f(40 + shift, 30 + shift);
      glEnd;
    end
    else
    begin
      gRenderBatch.LineWidth := width;
      gRenderBatch.Color($80FFFFFF);
      gRenderBatch.BeginPrimitive(prLineLoop);
        gRenderBatch.VertexRect(10 + shift, 10 + shift, 50 + shift, 40 + shift);
      gRenderBatch.EndPrimitive;
      gRenderBatch.BeginPrimitive(prLineStrip);
        gRenderBatch.Vertex(15 + shift, 15 + shift);
        gRenderBatch.Vertex(30 + shift, 15 + shift);
        gRenderBatch.Vertex(40 + shift, 30 + shift);
      gRenderBatch.EndPrimitive;
    end;
    gRenderMatrix.Pop;
  end;

  if aMode = dmLegacy then
    glLineWidth(1)
  else
    gRenderBatch.LineWidth := 1;
end;


procedure DrawStippled(aMode: TKMDrawMode);
const
  FACTOR: array [0..3] of Integer = (1, 2, 3, 4);
  PATTERN: array [0..3] of Word = ($AAAA, $5555, $0F0F, $F87C);
var
  I: Integer;
begin
  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glColor4ub(0, 255, 255, 255);
    glEnable(GL_LINE_STIPPLE);
  end
  else
    gRenderBatch.Color($FFFFFF00);

  for I := 0 to 3 do
  begin
    if aMode = dmLegacy then
      glLineStipple(FACTOR[I], PATTERN[I])
    else
      gRenderBatch.LineStipple(FACTOR[I], PATTERN[I]);

    gRenderMatrix.Push;
    gRenderMatrix.Translate(I mod 2 * 128, I div 2 * 128);
    if aMode = dmLegacy then
    begin
      glBegin(GL_LINES);
        glVertex2f(5.5, 5.5);    glVertex2f(120.5, 5.5);
        glVertex2f(120.5, 10.5); glVertex2f(5.5, 10.5);
        glVertex2f(5.5, 15.5);   glVertex2f(100.5, 45.5);
      glEnd;
      glBegin(GL_LINE_LOOP);
        glkRect(10.5, 60.5, 103.5, 115.5);
      glEnd;
    end
    else
    begin
      gRenderBatch.BeginPrimitive(prLines);
        gRenderBatch.Vertex(5.5, 5.5);    gRenderBatch.Vertex(120.5, 5.5);
        gRenderBatch.Vertex(120.5, 10.5); gRenderBatch.Vertex(5.5, 10.5);
        gRenderBatch.Vertex(5.5, 15.5);   gRenderBatch.Vertex(100.5, 45.5);
      gRenderBatch.EndPrimitive;
      gRenderBatch.BeginPrimitive(prLineLoop);
        gRenderBatch.VertexRect(10.5, 60.5, 103.5, 115.5);
      gRenderBatch.EndPrimitive;
    end;
    gRenderMatrix.Pop;
  end;

  if aMode = dmLegacy then
    glDisable(GL_LINE_STIPPLE)
  else
    gRenderBatch.LineStipple(1, $FFFF);
end;


procedure DrawSmoothLines(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glEnable(GL_LINE_SMOOTH);
    glLineWidth(3);
    glColor4ub(255, 255, 255, 255);
  end
  else
  begin
    gRenderBatch.LineSmooth := True;
    gRenderBatch.LineWidth := 3;
    gRenderBatch.Color(icWhite);
  end;

  DrawStar(aMode, 128, 128, 110);

  if aMode = dmLegacy then
  begin
    glLineWidth(1);
    glDisable(GL_LINE_SMOOTH);
  end
  else
  begin
    gRenderBatch.LineWidth := 1;
    gRenderBatch.LineSmooth := False;
  end;
end;


procedure DrawPoints(aMode: TKMDrawMode);
var
  I, K: Integer;
begin
  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glColor4ub(255, 0, 128, 200);
  end
  else
  begin
    gRenderBatch.UseFlat;
    gRenderBatch.Color($C88000FF);
  end;

  for I := 1 to 6 do
    if aMode = dmLegacy then
    begin
      glPointSize(I);
      glBegin(GL_POINTS);
      for K := 1 to 10 do
        glVertex2f(K * 20 + 0.5, I * 20 + 0.5);
      glEnd;
    end
    else
    begin
      gRenderBatch.PointSize := I;
      gRenderBatch.BeginPrimitive(prPoints);
      for K := 1 to 10 do
        gRenderBatch.Vertex(K * 20 + 0.5, I * 20 + 0.5);
      gRenderBatch.EndPrimitive;
    end;

  if aMode = dmLegacy then
    glPointSize(1)
  else
    gRenderBatch.PointSize := 1;
end;


// WriteShape has its own line state and must not touch that of the caller. Outline is optional
procedure DrawShapes(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glColor4ub(255, 128, 0, 128);
    glBegin(GL_QUADS);
      glkRect(20, 20, 120, 90);
      glkRect(60, 60, 200, 160);
    glEnd;
    glColor4ub(255, 255, 255, 255);
    glBegin(GL_LINE_LOOP);
      glkRect(20.5, 20.5, 119.5, 89.5);
    glEnd;

    glLineWidth(3);
    glLineStipple(2, $0F0F);
    glEnable(GL_LINE_STIPPLE);
    glBegin(GL_LINES);
      glVertex2f(10.5, 200.5); glVertex2f(230.5, 200.5);
    glEnd;
    glDisable(GL_LINE_STIPPLE);
    glLineWidth(1);
  end
  else
  begin
    gRenderBatch.PushLineState;
    try
      gRenderBatch.LineWidth := 3;
      gRenderBatch.LineSmooth := True;
      gRenderBatch.LineStipple(2, $0F0F);

      TKMRenderUI.WriteShape(60, 60, 140, 100, $800080FF);
      TKMRenderUI.WriteShape(20, 20, 100, 70, $800080FF, icWhite);

      gRenderBatch.LineSmooth := False;
      gRenderBatch.Color(icWhite);
      gRenderBatch.BeginPrimitive(prLines);
        gRenderBatch.Vertex(10.5, 200.5); gRenderBatch.Vertex(230.5, 200.5);
      gRenderBatch.EndPrimitive;
    finally
      gRenderBatch.PopLineState;
    end;
  end;
end;


// Primitives of different kinds on top of each other, sprites come last just like the batch has to draw them
procedure DrawOrder(aMode: TKMDrawMode);
var
  I: Integer;
begin
  for I := 0 to 9 do
    if aMode = dmLegacy then
    begin
      glColor4ub(255, 255, 255, 255);
      LegacyTextureRect(TexColor, I * 15, I * 15, I * 15 + 64, I * 15 + 64);
      TKMRender.BindTexture(0);
      glColor4ub(0, 0, 255, 100);
      glBegin(GL_QUADS);
        glkRect(I * 15 + 40, I * 15 + 10, I * 15 + 100, I * 15 + 50);
      glEnd;
      glColor4ub(255, 200, 0, 255);
      LegacyTextureRect(TexMask, I * 15 + 20, I * 15 + 20, I * 15 + 52, I * 15 + 52);
    end
    else
    begin
      gRenderBatch.UseTexture(TexColor);
      gRenderBatch.Color(icWhite);
      gRenderBatch.TextureRect(I * 15, I * 15, I * 15 + 64, I * 15 + 64, 0, 0, 1, 1);
      gRenderBatch.FillRect(I * 15 + 40, I * 15 + 10, I * 15 + 100, I * 15 + 50, $64FF0000);
      gRenderBatch.UseTexture(TexMask);
      gRenderBatch.Color($FF00C8FF);
      gRenderBatch.TextureRect(I * 15 + 20, I * 15 + 20, I * 15 + 52, I * 15 + 52, 0, 0, 1, 1);
    end;
end;


// Vertices of its own in a VBO and an index buffer, drawn with the shaders directly. That is how TKMRenderTerrain should do it
procedure DrawOwnVBO(aMode: TKMDrawMode);
type
  TVertex = packed record
    X, Y, Z, U, V: Single;
  end;
const
  VERTICES: array [0..3] of TVertex = (
    (X: 0; Y: 0; Z: 0; U: 0; V: 0), (X: 4; Y: 0; Z: 0; U: 1; V: 0), (X: 4; Y: 4; Z: 0; U: 1; V: 1), (X: 0; Y: 4; Z: 0; U: 0; V: 1));
  INDICES: array [0..5] of Word = (0, 1, 3, 1, 2, 3);
var
  vtx, ind: Cardinal;
begin
  gRenderMatrix.Push;
  gRenderMatrix.Translate(40, 30);
  gRenderMatrix.Scale(40, 40, 1);

  glGenBuffers(1, @vtx);
  glGenBuffers(1, @ind);
  TKMRender.BindTexture(TexColor); // Draws the batch too

  glBindBuffer(GL_ARRAY_BUFFER, vtx);
  glBufferData(GL_ARRAY_BUFFER, SizeOf(VERTICES), @VERTICES, GL_STREAM_DRAW);
  glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, ind);
  glBufferData(GL_ELEMENT_ARRAY_BUFFER, SizeOf(INDICES), @INDICES, GL_STREAM_DRAW);

  if aMode = dmLegacy then
  begin
    glColor4f(1, 1, 0.5, 1);
    glEnableClientState(GL_VERTEX_ARRAY);
    glEnableClientState(GL_TEXTURE_COORD_ARRAY);
    glVertexPointer(3, GL_FLOAT, SizeOf(TVertex), nil);
    glTexCoordPointer(2, GL_FLOAT, SizeOf(TVertex), Pointer(12));
    glDrawElements(GL_TRIANGLES, Length(INDICES), GL_UNSIGNED_SHORT, nil);
    glDisableClientState(GL_TEXTURE_COORD_ARRAY);
    glDisableClientState(GL_VERTEX_ARRAY);
  end
  else
  begin
    gRenderShaders.Use(skTexture, gRenderMatrix.MVP);
    TKMRenderShaders.EnableAttribute(saPosition, 3, GL_FLOAT, SizeOf(TVertex), 0);
    TKMRenderShaders.EnableAttribute(saTexCoord, 2, GL_FLOAT, SizeOf(TVertex), 12);
    glVertexAttrib4f(Ord(saColor), 1, 1, 0.5, 1); // Same for all vertices
    glDrawElements(GL_TRIANGLES, Length(INDICES), GL_UNSIGNED_SHORT, nil);
    TKMRenderShaders.DisableAttribute(saTexCoord);
    TKMRenderShaders.DisableAttribute(saPosition);
    gRenderShaders.Unuse;
  end;

  glBindBuffer(GL_ARRAY_BUFFER, 0);
  glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0);
  glDeleteBuffers(1, @vtx);
  glDeleteBuffers(1, @ind);
  gRenderMatrix.Pop;
end;


// Transformation of the map, see TKMRenderPool.ApplyTransform. Sprites are placed in tiles after it
procedure PushMapTransform(aZoom: Single);
begin
  gRenderMatrix.Push;
  gRenderMatrix.Scale(aZoom * CELL_SIZE_PX, aZoom * CELL_SIZE_PX, 1 / 256);
  gRenderMatrix.Translate(0, 0, -3);
end;


// Lower-left corner at aX;aY. Takes the texture from aTexId and the mask from aMaskId, aMaskId = 0 is a sprite without the team color
procedure DrawMapSprite(aMode: TKMDrawMode; aTexId, aMaskId: Cardinal; aX, aY: Single; aColor, aTeamColor: TColor4);
const
  W = TEX_SIZE / CELL_SIZE_PX;
begin
  if aMode = dmLegacy then
  begin
    glColor4ubv(@aColor);
    LegacyTextureRect(aTexId, aX, aY - W, aX + W, aY);
    if aMaskId = 0 then Exit;
    glColor4ubv(@aTeamColor);
    LegacyTextureRect(aMaskId, aX, aY - W, aX + W, aY);
  end
  else
  begin
    if aMaskId <> 0 then
      gRenderBatch.UseTeamColor(aTexId, aMaskId)
    else
      gRenderBatch.UseTexture(aTexId);
    gRenderBatch.Color(aColor);
    gRenderBatch.Color2(aTeamColor);
    gRenderBatch.BeginPrimitive(prQuads);
      gRenderBatch.TexCoord(0, 1); gRenderBatch.TexCoord2(0, 1); gRenderBatch.Vertex(aX,     aY);
      gRenderBatch.TexCoord(1, 1); gRenderBatch.TexCoord2(1, 1); gRenderBatch.Vertex(aX + W, aY);
      gRenderBatch.TexCoord(1, 0); gRenderBatch.TexCoord2(1, 0); gRenderBatch.Vertex(aX + W, aY - W);
      gRenderBatch.TexCoord(0, 0); gRenderBatch.TexCoord2(0, 0); gRenderBatch.Vertex(aX,     aY - W);
    gRenderBatch.EndPrimitive;
  end;
end;


// Overlapping units and trees with shadows, in the team colors, in the order of TKMRenderList. Last ones are highlighted
procedure DrawMapSprites(aMode: TKMDrawMode);
const
  TEAM: array [0..3] of TColor4 = ($FF0707FF, $FF07FFFF, $FFFFB000, $00000000);
var
  I, K: Integer;
  color: TColor4;
begin
  PushMapTransform(1);
  for I := 0 to 8 do
    for K := 0 to 9 do
    begin
      color := icWhite;
      if I = 8 then
        color := $FF1616FF; // DELETE_COLOR
      if (I + K) mod 4 = 3 then
      begin
        // Without a mask. TKMRenderPool.RenderSprite keeps the mask of the previous sprite and hides it with a transparent color
        if (aMode = dmLegacy) or Odd(I) then
          DrawMapSprite(aMode, TexAlpha, 0, K * 0.55 + 0.1, I * 0.6 + 1, color, 0)
        else
          DrawMapSprite(aMode, TexAlpha, TexMask, K * 0.55 + 0.1, I * 0.6 + 1, color, 0);
      end
      else
        DrawMapSprite(aMode, TexSprite, TexMask, K * 0.55 + 0.1, I * 0.6 + 1, color, TEAM[(I + K) mod 4]);
    end;
  gRenderMatrix.Pop;

  PushMapTransform(2);
  DrawMapSprite(aMode, TexSprite, TexMask, 1.2, 2, icWhite, TEAM[0]);
  gRenderMatrix.Pop;
end;


// Same as TKMRenderPool.RenderSpriteAlphaTest: wooden part is hidden below the stone one, both are built up to some point
procedure DrawConstruction(aMode: TKMDrawMode);

  procedure DrawMask(aX, aY, aProgress: Single);
  begin
    if aMode = dmLegacy then
    begin
      glEnable(GL_ALPHA_TEST);
      glAlphaFunc(GL_GREATER, 1 - aProgress);
      DrawMapSprite(aMode, TexBuild, 0, aX, aY, icWhite, 0);
      glDisable(GL_ALPHA_TEST);
      glAlphaFunc(GL_ALWAYS, 0);
    end
    else
    begin
      gRenderBatch.UseAlphaTest(TexBuild, 1 - aProgress);
      gRenderBatch.Color(icWhite);
      gRenderBatch.TextureRect(aX, aY - TEX_SIZE / CELL_SIZE_PX, aX + TEX_SIZE / CELL_SIZE_PX, aY, 0, 0, 1, 1);
      gRenderBatch.Flush;
    end;
  end;

  procedure DrawStep(aTexId: Cardinal; aX, aY, aProgress: Single; aX2: Single = 0; aY2: Single = 0; aProgress2: Single = 0);
  begin
    gRenderBatch.Flush;
    glClear(GL_STENCIL_BUFFER_BIT);
    glEnable(GL_STENCIL_TEST);
    glStencilFunc(GL_ALWAYS, 1, 1);
    glStencilOp(GL_REPLACE, GL_REPLACE, GL_REPLACE);
    glColorMask(False, False, False, False);
    DrawMask(aX, aY, aProgress);
    if aProgress2 > 0 then
    begin
      glStencilOp(GL_DECR, GL_DECR, GL_DECR);
      DrawMask(aX2, aY2, aProgress2);
    end;

    glStencilFunc(GL_EQUAL, 1, 1);
    glStencilOp(GL_KEEP, GL_KEEP, GL_KEEP);
    glColorMask(True, True, True, True);
    DrawMapSprite(aMode, aTexId, 0, aX, aY, icWhite, 0);
    gRenderBatch.Flush;
    glDisable(GL_STENCIL_TEST);
  end;

var
  I: Integer;
  x, y, progress: Single;
begin
  PushMapTransform(1);
  for I := 0 to 11 do
  begin
    x := I mod 4 * 1.5 + 0.2;
    y := I div 4 * 1.8 + 1.2;
    progress := (I mod 6 + 0.77) / 6;

    DrawMapSprite(aMode, TexAlpha, 0, x + 0.3, y, icWhite, 0); // Has to be below
    if I < 6 then
      DrawStep(TexAlpha, x, y, progress)
    else
    begin
      DrawStep(TexColor, x, y, 1, x + 0.1, y - 0.1, progress);
      DrawStep(TexSprite, x + 0.1, y - 0.1, progress);
    end;
    DrawMapSprite(aMode, TexSprite, TexMask, x + 0.5, y + 0.3, icWhite, $FF0707FF); // Has to be on top and whole
  end;
  gRenderMatrix.Pop;
end;


// Outline of the selected house, the way TKMRenderPool.RenderHouseOutline draws it. Line of the UI that comes next is thin again
procedure DrawSelection(aMode: TKMDrawMode);
const
  X: array [0..7] of Single = (1, 4, 4, 5, 5, 2, 2, 1);
  Y: array [0..7] of Single = (1, 1.1, 2.1, 2, 4, 4.1, 3, 3.2);
  ZOOM = 1.25;
var
  I: Integer;
begin
  if aMode = dmLegacy then
  begin
    glPushAttrib(GL_LINE_BIT or GL_POINT_BIT);
    glLineWidth(ZOOM * 2);
    glEnable(GL_LINE_SMOOTH);
    TKMRender.BindTexture(0);
    glColor4ub(0, 255, 255, 255);
  end
  else
  begin
    gRenderBatch.PushLineState;
    gRenderBatch.LineWidth := ZOOM * 2;
    gRenderBatch.LineSmooth := True;
    gRenderBatch.Color(icCyan);
  end;

  PushMapTransform(ZOOM);
  if aMode = dmLegacy then
  begin
    glBegin(GL_LINE_LOOP);
    for I := 0 to High(X) do
      glVertex2f(X[I], Y[I]);
    glEnd;
  end
  else
  begin
    gRenderBatch.BeginPrimitive(prLineLoop);
    for I := 0 to High(X) do
      gRenderBatch.Vertex(X[I], Y[I]);
    gRenderBatch.EndPrimitive;
  end;
  gRenderMatrix.Pop;

  if aMode = dmLegacy then
  begin
    glPopAttrib;
    glBegin(GL_LINES);
      glVertex2f(10.5, 240.5); glVertex2f(240.5, 240.5);
    glEnd;
  end
  else
  begin
    gRenderBatch.PopLineState;
    gRenderBatch.BeginPrimitive(prLines);
      gRenderBatch.Vertex(10.5, 240.5); gRenderBatch.Vertex(240.5, 240.5);
    gRenderBatch.EndPrimitive;
  end;
end;


procedure Draw(aProc: TKMDrawProc; aMode: TKMDrawMode; out aPixels: TKMPixels);
var
  error: Cardinal;
begin
  glClearColor(0.3, 0.4, 0.5, 1);
  glClear(GL_COLOR_BUFFER_BIT);
  gRender.SetRenderMode(rm2D);

  aProc(aMode);
  gRenderBatch.Flush;

  glReadPixels(0, 0, SIZE, SIZE, GL_RGBA, GL_UNSIGNED_BYTE, @aPixels);

  error := glGetError;
  if error <> 0 then
    raise Exception.Create('OpenGL error $' + IntToHex(error, 4));
end;


procedure SavePicture(const aName: string; const aPixels: TKMPixels);
var
  surface: PSDL_Surface;
begin
  surface := SDL_CreateRGBSurfaceFrom(@aPixels, SIZE, SIZE, 32, SIZE * 4, $FF, $FF00, $FF0000, 0);
  SDL_SaveBMP(surface, PAnsiChar(AnsiString(ExtractFilePath(ParamStr(0)) + aName + '.bmp')));
  SDL_FreeSurface(surface);
end;


// aMaxDiff   - allowed difference of any of the RGB channels. Alpha of the picture is not used for anything
// aMaxPixels - allowed number of pixels that differ more than that
procedure Compare(const aName: string; const aExpected, aActual: TKMPixels; aMaxDiff, aMaxPixels: Integer);
var
  I, K, diff, maxDiff, count: Integer;
  status: string;
begin
  maxDiff := 0;
  count := 0;
  for I := 0 to High(aExpected) do
  begin
    diff := 0;
    for K := 0 to 2 do
      diff := Max(diff, Abs(Integer(aExpected[I] shr (K * 8) and $FF) - Integer(aActual[I] shr (K * 8) and $FF)));
    maxDiff := Max(maxDiff, diff);
    if diff > aMaxDiff then
      Inc(count);
  end;

  if count <= aMaxPixels then
    status := 'ok'
  else
  begin
    status := 'FAILED, see the pictures next to the executable';
    Inc(FailedCount);
    SavePicture(aName + ' expected', aExpected);
    SavePicture(aName + ' actual', aActual);
  end;
  Writeln(Format('  %-21s max difference %3d, %4d pixels over %2d: %s', [aName, maxDiff, count, aMaxDiff, status]));
end;


// Desktop OpenGL draws both ways, there is only one in OpenGL ES
// aMaxDiff, aMaxPixels - for what glBegin/glEnd draws differently, depending on the driver
procedure Check(const aName: string; aProc: TKMDrawProc; aMaxDiff: Integer = ROUNDING; aMaxPixels: Integer = 0);
var
  expected, actual, collected: TKMPixels;
begin
  if TKMRender.IsGLES then
    Reference.ReadBuffer(expected, SizeOf(expected))
  else
    Draw(aProc, dmLegacy, expected);

  Draw(aProc, dmBatch, actual);

  if TKMRender.IsGLES then
    Compare(aName, expected, actual, ROUNDING, 0)
  else
  begin
    Reference.WriteBuffer(actual, SizeOf(actual));
    Compare(aName, expected, actual, aMaxDiff, aMaxPixels);

    // Drawing all at once must not change anything
    gRenderBatch.BeginBatch;
    try
      Draw(aProc, dmBatch, collected);
    finally
      gRenderBatch.EndBatch;
    end;
    Compare(aName + ', batched', actual, collected, 0, 0);
  end;
end;


// Forgotten EndPrimitive must not go unnoticed, but must not break the next frame either
procedure CheckNesting;
var
  isDetected: Boolean;
begin
  isDetected := False;
  gRenderBatch.BeginPrimitive(prQuads);
  try
    gRenderBatch.BeginPrimitive(prLines);
  except
    on EAssertionFailed do
      isDetected := True;
  end;

  gRenderBatch.Reset;
  gRenderBatch.BeginPrimitive(prQuads);
  gRenderBatch.EndPrimitive;

  if not isDetected then
    Inc(FailedCount);
  Writeln('  Nested primitives are detected: ', BoolToStr(isDetected, 'ok', 'FAILED'));
end;


procedure CheckAll;
begin
  Check('Flat', DrawFlat);
  Check('Gradients', DrawGradients);
  Check('Transformed', DrawTransformed);
  Check('Textured', DrawTextured);
  Check('Mask', DrawMask);
  Check('Alpha test', DrawAlphaTest);
  Check('Team color', DrawTeamColor);
  Check('Blending', DrawBlending);
  Check('Clipped', DrawClipped);
  // Mesa places some pixels of the slanted lines differently, NVIDIA has no differences
  Check('Lines', DrawLines, ROUNDING, 150);
  Check('Outlines', DrawOutlines, ROUNDING, 30);
  Check('Stippled', DrawStippled, ROUNDING, 10);
  Check('Smooth lines', DrawSmoothLines, 80); // Every driver has its own smoothing
  Check('Points', DrawPoints);
  Check('Shapes', DrawShapes);
  Check('Order', DrawOrder);
  Check('Own VBO', DrawOwnVBO);
  Check('Map sprites', DrawMapSprites);
  Check('Construction', DrawConstruction);
  Check('Selection', DrawSelection, 80); // Smooth lines
  CheckNesting;
end;


// Sprites of the same texture, the way they are drawn in the game: each one sets everything it needs
procedure Benchmark(const aName: string; aMode: TKMDrawMode; aCollect: Boolean);
const
  FRAMES = 30;
  SPRITES = 5000;
var
  I, K, x, y: Integer;
  startTime: QWord;
begin
  startTime := 0;
  for I := -3 to FRAMES - 1 do // First ones are to warm up
  begin
    if I = 0 then
    begin
      glFinish;
      startTime := GetTickCount64;
    end;

    glClear(GL_COLOR_BUFFER_BIT);
    if aCollect then
      gRenderBatch.BeginBatch;
    for K := 0 to SPRITES - 1 do
    begin
      x := K * 7 mod SIZE;
      y := K * 13 mod SIZE;
      if aMode = dmLegacy then
      begin
        glColor4f(1, 1, 1, 1);
        LegacyTextureRect(TexColor, x, y, x + 8, y + 8);
      end
      else
      begin
        gRenderBatch.UseTexture(TexColor);
        gRenderBatch.Color(icWhite);
        gRenderBatch.TextureRect(x, y, x + 8, y + 8, 0, 0, 1, 1);
      end;
    end;
    if aCollect then
      gRenderBatch.EndBatch;
    gRenderBatch.Flush;
  end;
  glFinish;

  Writeln(Format('  %-16s %6.2f ms for %d sprites', [aName, (GetTickCount64 - startTime) / FRAMES, SPRITES]));
end;


procedure BenchmarkAll;
begin
  gRender.SetRenderMode(rm2D);
  if not TKMRender.IsGLES then
  begin
    Benchmark('glBegin/glEnd', dmLegacy, False);
    Benchmark('Batch, immediate', dmBatch, False);
  end;
  Benchmark('Batch, collected', dmBatch, True);
end;


procedure RunAll;
var
  isBenchmark: Boolean;
  referencePath: string;
  window: TKMRenderControl;
  target, texture, stencil: Cardinal;
begin
  referencePath := ExtractFilePath(ParamStr(0)) + 'RenderTest.ref';

  window := TKMRenderControl.Create;
  gRender := TKMRender.Create(window, SIZE, SIZE, False);
  Reference := TMemoryStream.Create;
  try
    Writeln(gRender.RendererVersion);
    isBenchmark := FindCmdLineSwitch('-bench');
    if TKMRender.IsGLES and not isBenchmark then
      Reference.LoadFromFile(referencePath);

    // Pixels of a hidden window are undefined, so draw to a texture
    texture := TKMRender.GenTexture(SIZE, SIZE, nil, tfRGBA8, ftNearest, ftNearest);
    glGenFramebuffers(1, @target);
    glBindFramebuffer(GL_FRAMEBUFFER, target);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture, 0);
    glGenRenderbuffers(1, @stencil);
    glBindRenderbuffer(GL_RENDERBUFFER, stencil);
    glRenderbufferStorage(GL_RENDERBUFFER, GL_STENCIL_INDEX8, SIZE, SIZE);
    glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_STENCIL_ATTACHMENT, GL_RENDERBUFFER, stencil);
    if glCheckFramebufferStatus(GL_FRAMEBUFFER) <> GL_FRAMEBUFFER_COMPLETE then
      raise Exception.Create('Can''t draw to a texture');

    MakeTextures;
    MakeSprites;

    if isBenchmark then
      BenchmarkAll
    else
      CheckAll;

    glDeleteFramebuffers(1, @target);
    glDeleteRenderbuffers(1, @stencil);
    if not TKMRender.IsGLES and not isBenchmark then
      Reference.SaveToFile(referencePath);
  finally
    Reference.Free;
    FreeAndNil(gRender);
    window.Free;
  end;
end;


begin
  // C libraries do not expect the exceptions that Pascal enables
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);

  try
    gLog := TKMLog.Create(ExtractFilePath(ParamStr(0)) + 'RenderTest.log');
    if SDL_Init(SDL_INIT_VIDEO) <> 0 then
      raise Exception.Create('Can''t init SDL: ' + string(SDL_GetError));
    RunAll;
    SDL_Quit;
    FreeAndNil(gLog);
  except
    on E: Exception do
    begin
      Writeln(E.ClassName + ': ' + E.Message);
      Halt(2);
    end;
  end;

  if FailedCount > 0 then
  begin
    Writeln(FailedCount, ' failed');
    Halt(1);
  end;
end.
