unit KM_RenderUI;
{$I KaM_Remake.inc}
interface
uses
  {$IFDEF WDC}
  Generics.Collections,
  {$ENDIF}
  {$IFDEF FPC}
  Generics.Collections,
  {$ENDIF}
  KromOGLUtils,
  KM_Defaults, KM_CommonTypes, KM_Points, KM_ResTypes,
  KM_RenderTypes,
  KM_ResFonts;

type
  TKMAnchors = (anLeft, anTop, anRight, anBottom);
  TKMAnchorsSet = set of TKMAnchors;
  TKMButtonStateSet = set of (bsOver, bsDown, bsDisabled);
  TKMButtonStyle = (bsMenu, bsGame); //Menu buttons are metal, game buttons are stone
  TKMTextAlign = (taLeft, taCenter, taRight);
  TKMTextVAlign = (tvaNone, tvaTop, tvaMiddle, tvaBottom);

  TKMPointDesc = record
    P: TKMPoint;
    Desc: string;
  end;

  TKMRenderUI = class
  private
    {$IFDEF WDC}
    class var
      fClipXStack: TStack<TKMRangeInt>;
      fClipYStack: TStack<TKMRangeInt>;
    {$ENDIF}
    class procedure ApplyClipX (X1,X2: SmallInt);
    class procedure ApplyClipY (Y1,Y2: SmallInt);
    class procedure WriteBarShadow(aWidth, aHeight: SmallInt);
  public
    class procedure SetupClipX (X1,X2: SmallInt);
    class procedure SetupClipY (Y1,Y2: SmallInt);
    class procedure ReleaseClipX;
    class procedure ReleaseClipY;

    class procedure Write3DButton  (aLeft, aTop, aWidth, aHeight: SmallInt; aRX: TRXType; aID: Word; aFlagColor: TColor4;
      aState: TKMButtonStateSet; aStyle: TKMButtonStyle; aImageEnabled: Boolean = True);

    class procedure WriteBevel(aLeft, aTop, aWidth, aHeight: SmallInt;
                               aEdgeAlpha: Single = BEVEL_EDGE_ALPHA_DEF; aBackAlpha: Single = BEVEL_BACK_ALPHA_DEF); overload;
    class procedure WriteBevel(aLeft, aTop, aWidth, aHeight: SmallInt; const aColor: TKMColor3f;
                               aEdgeAlpha: Single = BEVEL_EDGE_ALPHA_DEF; aBackAlpha: Single = BEVEL_BACK_ALPHA_DEF); overload;

    class procedure WritePercentBar(aLeft, aTop, aWidth, aHeight: SmallInt; aPos: Single; aSeam: Single;
      aMainColor: Cardinal = icBarColorGreen; aAddColor: Cardinal = icBarColorBlue);
    class procedure WriteReplayBar (aLeft, aTop, aWidth, aHeight: SmallInt; aPos, aPeacetime, aMaxValue: Integer; aMarks: TList<Integer>; aPattern: Word; aHighlightedMark: Integer = -1);
    class procedure WritePicture   (aLeft, aTop, aWidth, aHeight: SmallInt; aAnchors: TKMAnchorsSet; aRX: TRXType; aID: Word;
      aEnabled: Boolean = True; aColor: TColor4 = $FFFF00FF; aLightness: Single = 0);
    class procedure WritePlot      (aLeft, aTop, aWidth, aHeight: SmallInt; aValues: TKMCardinalArray; aMaxValue: Cardinal;
      aColor: TColor4; aLineWidth: Byte);
    class procedure WriteOutline   (aLeft, aTop, aWidth, aHeight, aLineWidth: SmallInt; Col: TColor4);
    class procedure WriteShape     (aLeft, aTop, aWidth, aHeight: SmallInt; Col: TColor4; Outline: TColor4 = $00000000);
    class procedure WritePolyShape (aPoints: TKMPointArray; aColor: TColor4); overload;
    class procedure WritePolyShape (aPoints: TKMPointFArray; aColor: TColor4); overload;
//    class procedure WritePolyShape (aPoints: TKMPointFArray; aColor: TKMColor4f); overload;
    class procedure WriteLine      (aFromX, aFromY, aToX, aToY: Single; aCol: TColor4; aPattern: Word = $FFFF; aLineWidth: Integer = -1);
    class procedure WriteText      (aLeft, aTop, aWidth: SmallInt; aText: UnicodeString; aFont: TKMFont; aAlign: TKMTextAlign;
      aColor: TColor4 = $FFFFFFFF; aIgnoreMarkup: Boolean = False; aShowMarkup: Boolean = False;
      aShowEolSymbol: Boolean = False; aTabWidth: Integer = FONT_TAB_WIDTH);
    class procedure WriteTextInShape(const aText: string; X,Y: SmallInt; aLineColor, aTextColor: Cardinal; aShapeColor1: Cardinal = $80000000; aText2: string = ''; aShapeColor2: Cardinal = 0; aTextColor2: Cardinal = 0);
    class procedure WriteTexture   (aLeft, aTop, aWidth, aHeight: SmallInt; const aTexture: TTexture; aCol: TColor4);
    class procedure WriteCircle    (aCenterX, aCenterY: SmallInt; aRadius: Byte; aFillColor: TColor4);
    class procedure WriteShadow    (aLeft, aTop, aWidth, aHeight: SmallInt; aBlur: Byte; aCol: TColor4);
  end;


implementation
uses
  Math, StrUtils, SysUtils,
  dglOpenGL,
  KM_RenderBatch, KM_RenderMatrix,
  KM_Resource, KM_ResSprites;


{ TKMRenderUI }
class procedure TKMRenderUI.ApplyClipX(X1,X2: SmallInt);
begin
  gRenderBatch.SetClipX(X1, X2);
end;


class procedure TKMRenderUI.ApplyClipY(Y1,Y2: SmallInt);
begin
  gRenderBatch.SetClipY(Y1, Y2);
end;


class procedure TKMRenderUI.SetupClipX(X1,X2: SmallInt);
var
  P: TKMRangeInt;
begin
  {$IFDEF WDC}
  if fClipXStack.Count > 0 then
  begin
    P := fClipXStack.Peek;
    ApplyClipX(Max(P.Min, X1), Min(P.Max, X2)); //Make clip areas intersection
  end else
    ApplyClipX(X1,X2);
  fClipXStack.Push(KMRange(X1, X2));
  {$ELSE}
  ApplyClipX(X1,X2);
  {$ENDIF}
end;


class procedure TKMRenderUI.SetupClipY(Y1,Y2: SmallInt);
var
  P: TKMRangeInt;
begin
  {$IFDEF WDC}
  if fClipYStack.Count > 0 then
  begin
    P := fClipYStack.Peek;
    ApplyClipY(Max(P.Min, Y1), Min(P.Max, Y2)); //Make clip areas intersection
  end else
    ApplyClipY(Y1,Y2);
  fClipYStack.Push(KMRange(Y1, Y2));
  {$ELSE}
  ApplyClipY(Y1,Y2);
  {$ENDIF}
end;


//Separate release of clipping along each axis
class procedure TKMRenderUI.ReleaseClipX;
var
  P: TKMRangeInt;
begin
  {$IFDEF WDC}
  if fClipXStack.Count <> 0 then
  begin
    gRenderBatch.ReleaseClipX;
    fClipXStack.Pop;
    if fClipXStack.Count <> 0 then
    begin
      P := fClipXStack.Peek;
      ApplyClipX(P.Min, P.Max);
    end;
  end else
  {$ENDIF}
    gRenderBatch.ReleaseClipX;
end;


//Separate release of clipping along each axis
class procedure TKMRenderUI.ReleaseClipY;
var
  P: TKMRangeInt;
begin
  {$IFDEF WDC}
  if fClipYStack.Count <> 0 then
  begin
    gRenderBatch.ReleaseClipY;
    fClipYStack.Pop;
    if fClipYStack.Count <> 0 then
    begin
      P := fClipYStack.Peek;
      ApplyClipY(P.Min, P.Max);
    end;
  end else
  {$ENDIF}
    gRenderBatch.ReleaseClipY;
end;


class procedure TKMRenderUI.Write3DButton(aLeft, aTop, aWidth, aHeight: SmallInt; aRX: TRXType; aID: Word; aFlagColor: TColor4; aState: TKMButtonStateSet; aStyle: TKMButtonStyle; aImageEnabled: Boolean = True);
var
  down: Byte;
  chamfer: Byte;
  A, B: TKMPointF;
  insetX, insetY: Single;
  c1, c2: Byte;
  backRX: TRXType;
  backID: Word;
begin
  if aStyle = bsMenu then
  begin
    backRX := rxGuiMain;
    backID := 9; //GuiMain-3 is a metal background used in main menu
  end else
  begin
    backRX := rxGui;
    backID := 402; //Gui-402 is a stone background
  end;

  down := Byte(bsDown in aState);

  with gGFXData[backRX, backID] do
  with gGFXData[backRX, backID].Tex do
  if PxWidth * PxHeight <> 0 then //Make sure data was loaded properly
  begin
    A.X := u1 + (u2 - u1) * (aLeft - down) / 2 / PxWidth;
    B.X := u1 + (u2 - u1) * (aLeft + aWidth - down) / 2 / PxWidth;
    A.Y := v1 + (v2 - v1) * (aTop - down) / 2 / PxHeight;
    B.Y := v1 + (v2 - v1) * (aTop + aHeight - down) / 2 / PxHeight;
    A.X := A.X - (u2 - u1) * ((aLeft + aWidth div 2) div PxWidth) / 2;
    B.X := B.X - (u2 - u1) * ((aLeft + aWidth div 2) div PxWidth) / 2;
    A.Y := A.Y - (v2 - v1) * ((aTop + aHeight div 2) div PxHeight) / 2;
    B.Y := B.Y - (v2 - v1) * ((aTop + aHeight div 2) div PxHeight) / 2;
    A.X := EnsureRange(A.X, u1, u2);
    B.X := EnsureRange(B.X, u1, u2);
    A.Y := EnsureRange(A.Y, v1, v2);
    B.Y := EnsureRange(B.Y, v1, v2);
  end;

  gRenderMatrix.Push;
  try
    gRenderMatrix.Translate(aLeft, aTop);

      //Background
      gRenderBatch.UseTexture(gGFXData[backRX, backID].Tex.TexID);
      gRenderBatch.Color(icWhite);
      gRenderBatch.TextureRect(0, 0, aWidth, aHeight, A.X, A.Y, B.X, B.Y);

      //Render beveled edges
      gRenderBatch.UseFlat;

      c1 := 1 - down;
      c2 := down;
      chamfer := 2 + Byte(Min(aWidth, aHeight) > 25);

      gRenderMatrix.Push;
      try
        //Scale to save on XY+/-Inset coordinates calculations
        gRenderMatrix.Scale(aWidth, aHeight, 0);
        insetX := chamfer / aWidth;
        insetY := chamfer / aHeight;
        gRenderBatch.BeginPrimitive(prQuads);
          gRenderBatch.Color(c1, c1, c1, 0.7); gRenderBatch.VertexQuad(0, 0, 1,        0,        1-insetX, 0+insetY, 0+insetX, 0+insetY);
          gRenderBatch.Color(c1, c1, c1, 0.6); gRenderBatch.VertexQuad(0, 0, 0+insetX, 0+insetY, 0+insetX, 1-insetY, 0,        1       );
          gRenderBatch.Color(c2, c2, c2, 0.5); gRenderBatch.VertexQuad(1, 0, 1,        1,        1-insetX, 1-insetY, 1-insetX, 0+insetY);
          gRenderBatch.Color(c2, c2, c2, 0.4); gRenderBatch.VertexQuad(0, 1, 0+insetX, 1-insetY, 1-insetX, 1-insetY, 1,        1       );
        gRenderBatch.EndPrimitive;
      finally
        gRenderMatrix.Pop;
      end;

    //Render a pic ontop
    if aID <> 0 then
      WritePicture(down, down, aWidth, aHeight, [], aRX, aID, aImageEnabled, aFlagColor);

    //Render MouseOver highlight
    if bsOver in aState then
      gRenderBatch.FillRect(0, 0, aWidth, aHeight, $26FFFFFF);

    //Render darklight when Disabled
    if bsDisabled in aState then
      gRenderBatch.FillRect(0, 0, aWidth, aHeight, $80000000);
  finally
    gRenderMatrix.Pop;
  end;
end;


class procedure TKMRenderUI.WriteBevel(aLeft, aTop, aWidth, aHeight: SmallInt;
                                       aEdgeAlpha: Single = BEVEL_EDGE_ALPHA_DEF; aBackAlpha: Single = BEVEL_BACK_ALPHA_DEF);
begin
  WriteBevel(aLeft, aTop, aWidth, aHeight, COLOR3F_BLACK, aEdgeAlpha, aBackAlpha);
end;


class procedure TKMRenderUI.WriteBevel(aLeft, aTop, aWidth, aHeight: SmallInt; const aColor: TKMColor3f;
                                       aEdgeAlpha: Single = BEVEL_EDGE_ALPHA_DEF; aBackAlpha: Single = BEVEL_BACK_ALPHA_DEF);
begin
  if (aWidth < 0) or (aHeight < 0) then Exit;

  gRenderMatrix.Push;
  gRenderBatch.PushLineState;
  try
    gRenderMatrix.Translate(aLeft, aTop);
    gRenderBatch.LineStateDefault;

    //Background
    gRenderBatch.UseFlat;
    gRenderBatch.Color(aColor.R, aColor.G, aColor.B, aBackAlpha);
    gRenderBatch.BeginPrimitive(prQuads);
      gRenderBatch.VertexRect(1, 1, aWidth-1, aHeight-1);
    gRenderBatch.EndPrimitive;

    //2 Thin outlines rendered on top of background to avoid inset calculations
    if aEdgeAlpha > 0 then
    begin
      //Bright edge
      gRenderBatch.BlendFunc(GL_DST_COLOR, GL_ONE);
      gRenderBatch.Color(0.75 * aEdgeAlpha, 0.75 * aEdgeAlpha, 0.75 * aEdgeAlpha);
      gRenderBatch.BeginPrimitive(prLineStrip);
        gRenderBatch.Vertex(aWidth-0.5, 0.5);
        gRenderBatch.Vertex(aWidth-0.5, aHeight-0.5);
        gRenderBatch.Vertex(0.5, aHeight-0.5);
      gRenderBatch.EndPrimitive;
      gRenderBatch.BlendFuncDefault;

      //Dark edge
      gRenderBatch.Color(0, 0, 0, aEdgeAlpha);
      gRenderBatch.BeginPrimitive(prLineStrip);
        gRenderBatch.Vertex(0.5, aHeight-0.5);
        gRenderBatch.Vertex(0.5, 0.5);
        gRenderBatch.Vertex(aWidth-0.5, 0.5);
      gRenderBatch.EndPrimitive;
    end;
  finally
    gRenderBatch.PopLineState;
    gRenderMatrix.Pop;
  end;
end;


//Lines on top and left of the bar
class procedure TKMRenderUI.WriteBarShadow(aWidth, aHeight: SmallInt);
begin
  gRenderBatch.PushLineState;
  try
    gRenderBatch.LineStateDefault;
    gRenderBatch.Color($80000000); //Set semi-transparent black
    gRenderBatch.BeginPrimitive(prLineStrip); //List vertices, order is important
      gRenderBatch.Vertex(1.5, aHeight-1.5);
      gRenderBatch.Vertex(1.5, 1.5);
      gRenderBatch.Vertex(aWidth-1.5, 1.5);
      gRenderBatch.Vertex(aWidth-1.5, 2.5);
      gRenderBatch.Vertex(2.5, 2.5);
      gRenderBatch.Vertex(2.5, aHeight-1.5);
    gRenderBatch.EndPrimitive;
  finally
    gRenderBatch.PopLineState;
  end;
end;


class procedure TKMRenderUI.WritePercentBar(aLeft,aTop,aWidth,aHeight: SmallInt; aPos: Single; aSeam: Single;
                                            aMainColor: Cardinal = icBarColorGreen; aAddColor: Cardinal = icBarColorBlue);
var
  barWidth: Word;
begin
  gRenderMatrix.Push;
  try
    gRenderMatrix.Translate(aLeft, aTop);

    WriteBevel(0, 0, aWidth, aHeight);

    //At least 2px wide to show up from under the shadow
    barWidth := Round((aWidth - 2) * aPos) + 2;
    gRenderBatch.FillRect(1, 1, barWidth-1, aHeight-1, aMainColor);

    if (aSeam > 0) then
    begin
      //At least 2px wide to show up from under the shadow
      barWidth := Round((aWidth - 2) * Min(aPos, aSeam)) + 2;
      gRenderBatch.FillRect(1, 1, barWidth-1, aHeight-1, aAddColor);

      //Skip the seam if it matches high border
      if (aSeam < 1) then
        WriteOutline(Round(aSeam * (aWidth - 2)) + 1, 1, 1, aHeight-2, 1, $FFFFFFFF);
    end;

    //Draw shadow on top and left of the bar, just like real one
    WriteBarShadow(aWidth, aHeight);
  finally
    gRenderMatrix.Pop;
  end;
end;


class procedure TKMRenderUI.WriteReplayBar(aLeft, aTop, aWidth, aHeight: SmallInt; aPos, aPeacetime, aMaxValue: Integer;
                                           aMarks: TList<Integer>; aPattern: Word; aHighlightedMark: Integer = -1);
const
  BAR_COLOR_GREEN: TColor4 = $FF00AA26;
  BAR_COLOR_BLUE: TColor4 = $FFBBAA00;

  function GetPos(aValue: Integer): Word;
  begin
    //At least 2px wide to show up from under the shadow
    Result := Min( High(Word), Round((aWidth - 2) * (Max(0, aValue - 1)/ aMaxValue)) + 2);  //-1 just to draw 1st tick in a better way...
  end;

  procedure WriteWideLine(aX: Word; aColor: Cardinal; aPattern: Word = $FFFF);
  begin
    if InRange(aX, 0, aWidth) then  //Dont allow to render outside of control
      WriteLine(aX, 1, aX , aHeight - 1, aColor, aPattern, 2);
  end;

var
  PTPos, pos: Word;
  mark: Integer;
begin
  gRenderMatrix.Push;
  try
    gRenderMatrix.Translate(aLeft, aTop);

    WriteBevel(0, 0, aWidth, aHeight);

    PTPos := GetPos(aPeacetime);
    pos := GetPos(aPos);

    if aPos < aPeacetime then
    begin
      gRenderBatch.FillRect(1, 1, pos - 1, aHeight - 1, BAR_COLOR_GREEN);

      WriteWideLine(PTPos, icCyan);
    end
    else
    begin
      gRenderBatch.FillRect(1, 1, PTPos, aHeight - 1, BAR_COLOR_GREEN);

      gRenderBatch.FillRect(PTPos, 1, pos - 1, aHeight - 1, BAR_COLOR_BLUE);
    end;

    for mark in aMarks do
      WriteWideLine(GetPos(mark), icYellow, aPattern);

    if aHighlightedMark <> -1 then
      WriteWideLine(GetPos(aHighlightedMark), icOrange);

    //Draw shadow on top and left of the bar, just like real one
    WriteBarShadow(aWidth, aHeight);
  finally
    gRenderMatrix.Pop;
  end;
end;


class procedure TKMRenderUI.WritePicture(aLeft, aTop, aWidth, aHeight: SmallInt; aAnchors: TKMAnchorsSet; aRX: TRXType;
                                         aID: Word; aEnabled: Boolean = True; aColor: TColor4 = $FFFF00FF; aLightness: Single = 0);
var
  offX, offY: Integer;
  drawWidth, drawHeight: Integer;
  left, top, right, bottom: Integer;
begin
  if aID = 0 then Exit;
  if aID > High(gGFXData[aRX]) then Exit;

  offX  := 0;
  offY  := 0;
  drawWidth   := gGFXData[aRX, aID].PxWidth;
  drawHeight  := gGFXData[aRX, aID].PxHeight;

  //Both aAnchors means that we will need to stretch the image
  if (anLeft in aAnchors) and (anRight in aAnchors) then
    drawWidth := aWidth
  else
  if anLeft in aAnchors then
    //Use defaults
  else
  if anRight in aAnchors then
    offX := aWidth - drawWidth
  else
    //No aAnchors means: draw the image in center
    offX := (aWidth - drawWidth) div 2;

  if (anTop in aAnchors) and (anBottom in aAnchors) then
    drawHeight  := aHeight
  else
  if anTop in aAnchors then
    //Use defaults
  else
  if anBottom in aAnchors then
    offY := aHeight - drawHeight
  else
    offY := (aHeight - drawHeight) div 2;

  left := aLeft + offX;
  top := aTop + offY;
  right := left + drawWidth;
  bottom := top + drawHeight;

  with gGFXData[aRX, aID] do
  begin
    if aEnabled then
      gRenderBatch.Color(icWhite)
    else
      gRenderBatch.Color(0.33, 0.33, 0.33);

    //Color overlay for unit icons and scrolls
    if Alt.TexID <> 0 then
    begin
      gRenderBatch.UseTeamColor(Tex.TexID, Alt.TexID);
      if aEnabled then
        gRenderBatch.Color2(aColor or $FF000000)
      else
        gRenderBatch.Color2(aColor and $FF / 768, aColor shr 8 and $FF / 768, aColor shr 16 and $FF / 768);
    end
    else
      gRenderBatch.UseTexture(Tex.TexID);

    gRenderBatch.BeginPrimitive(prQuads);
      gRenderBatch.TexCoord(Tex.u1, Tex.v1); gRenderBatch.TexCoord2(Alt.u1, Alt.v1); gRenderBatch.Vertex(left,  top);
      gRenderBatch.TexCoord(Tex.u2, Tex.v1); gRenderBatch.TexCoord2(Alt.u2, Alt.v1); gRenderBatch.Vertex(right, top);
      gRenderBatch.TexCoord(Tex.u2, Tex.v2); gRenderBatch.TexCoord2(Alt.u2, Alt.v2); gRenderBatch.Vertex(right, bottom);
      gRenderBatch.TexCoord(Tex.u1, Tex.v2); gRenderBatch.TexCoord2(Alt.u1, Alt.v2); gRenderBatch.Vertex(left,  bottom);
    gRenderBatch.EndPrimitive;

    //Highlight for active/focused/mouseOver images
    if aLightness <> 0 then
    begin
      if aLightness > 0 then
        gRenderBatch.BlendFunc(GL_SRC_ALPHA, GL_ONE)
      else
      begin
        gRenderBatch.BlendFunc(GL_SRC_ALPHA, GL_ZERO);
        aLightness := 1-Abs(aLightness);
      end;
      gRenderBatch.UseTexture(Tex.TexID);
      gRenderBatch.Color(aLightness, aLightness, aLightness);
      gRenderBatch.TextureRect(left, top, right, bottom, Tex.u1, Tex.v1, Tex.u2, Tex.v2);
      gRenderBatch.BlendFuncDefault;
    end;
  end;
end;


class procedure TKMRenderUI.WritePlot(aLeft,aTop,aWidth,aHeight: SmallInt; aValues: TKMCardinalArray; aMaxValue: Cardinal; aColor: TColor4; aLineWidth: Byte);
var
  I: Integer;
begin
  gRenderBatch.PushLineState;
  gRenderMatrix.Push;
  try
    gRenderMatrix.Translate(aLeft, aTop);
    gRenderBatch.LineStateDefault; //Smooth lines actually look odd in KaM
    gRenderBatch.LineWidth := aLineWidth;
    gRenderBatch.Color(aColor);
    gRenderBatch.BeginPrimitive(prLineStrip);
      for I := 0 to High(aValues) do
        gRenderBatch.Vertex(I / High(aValues) * aWidth, aHeight - aValues[I] / aMaxValue * aHeight);
    gRenderBatch.EndPrimitive;
  finally
    gRenderMatrix.Pop;
    gRenderBatch.PopLineState;
  end;
end;


class procedure TKMRenderUI.WriteOutline(aLeft, aTop, aWidth, aHeight, aLineWidth: SmallInt; Col: TColor4);
begin
  if aLineWidth = 0 then Exit;

  gRenderBatch.PushLineState;
  try
    gRenderBatch.LineStateDefault;
    gRenderBatch.LineWidth := aLineWidth;
    gRenderBatch.Color(Col);
    gRenderBatch.BeginPrimitive(prLineLoop);
      gRenderBatch.VertexRect(aLeft + aLineWidth / 2, aTop + aLineWidth / 2, aLeft + aWidth - aLineWidth / 2, aTop + aHeight - aLineWidth / 2);
    gRenderBatch.EndPrimitive;
  finally
    gRenderBatch.PopLineState;
  end;
end;


//Renders plane with given color and optional 1px outline
class procedure TKMRenderUI.WriteShape(aLeft, aTop, aWidth, aHeight: SmallInt; Col: TColor4; Outline: TColor4 = $00000000);
begin
  gRenderBatch.BeginBatch;
  try
    gRenderBatch.FillRect(aLeft, aTop, aLeft + aWidth, aTop + aHeight, Col);

    if Outline shr 24 = 0 then Exit; // Transparent

    gRenderBatch.PushLineState;
    try
      gRenderBatch.LineStateDefault;
      gRenderBatch.Color(Outline);
      gRenderBatch.BeginPrimitive(prLineLoop);
        gRenderBatch.VertexRect(aLeft + 0.5, aTop + 0.5, aLeft + aWidth - 0.5, aTop + aHeight - 0.5);
      gRenderBatch.EndPrimitive;
    finally
      gRenderBatch.PopLineState;
    end;
  finally
    gRenderBatch.EndBatch;
  end;
end;


//Renders polygon shape with given color
class procedure TKMRenderUI.WritePolyShape(aPoints: TKMPointArray; aColor: TColor4);
var
  I: Integer;
begin
  gRenderBatch.UseFlat;
  gRenderBatch.Color(aColor);
  gRenderBatch.BeginPrimitive(prPolygon);
    for I := 0 to High(aPoints) do
      gRenderBatch.Vertex(aPoints[I].X, aPoints[I].Y);
  gRenderBatch.EndPrimitive;
end;


class procedure TKMRenderUI.WritePolyShape(aPoints: TKMPointFArray; aColor: TColor4);
var
  I: Integer;
begin
  gRenderBatch.UseFlat;
  gRenderBatch.Color(aColor);
  gRenderBatch.BeginPrimitive(prPolygon);
    for I := 0 to High(aPoints) do
      gRenderBatch.Vertex(aPoints[I].X, aPoints[I].Y);
  gRenderBatch.EndPrimitive;
end;


class procedure TKMRenderUI.WriteLine(aFromX, aFromY, aToX, aToY: Single; aCol: TColor4; aPattern: Word = $FFFF; aLineWidth: Integer = -1);
begin
  gRenderBatch.PushLineState;
  try
    gRenderBatch.LineStateDefault;
    gRenderBatch.LineStipple(2, aPattern);
    if aLineWidth <> -1 then
      gRenderBatch.LineWidth := aLineWidth;

    gRenderBatch.Color(aCol);
    gRenderBatch.BeginPrimitive(prLines);
      gRenderBatch.Vertex(aFromX, aFromY);
      gRenderBatch.Vertex(aToX, aToY);
    gRenderBatch.EndPrimitive;
  finally
    gRenderBatch.PopLineState;
  end;
end;


// Renders a line of text
// By default color must be non-transparent white
class procedure TKMRenderUI.WriteText(aLeft, aTop, aWidth: SmallInt; aText: UnicodeString; aFont: TKMFont; aAlign: TKMTextAlign;
  aColor: TColor4 = $FFFFFFFF; aIgnoreMarkup: Boolean = False; aShowMarkup: Boolean = False; aShowEolSymbol: Boolean = False;
  aTabWidth: Integer = FONT_TAB_WIDTH);
var
  I, K, off: Integer;
  lineCount, dx, dy, lineHeight, blockWidth, prevAtlas, lineWidthInc: Integer;
  lineWidth: array of Integer; //Use signed format since some fonts may have negative CharSpacing
  fontSpec: TKMFontSpec;
  let: TKMLetter;
  tmpColor: Integer;
  colors: array of record
    FirstChar: Word;
    Color: TColor4;
  end;

  procedure DrawLetter;
  begin
    let := fontSpec.GetLetter(aText[I]);

    if (prevAtlas = -1) or (prevAtlas <> let.AtlasId) then
    begin
      if prevAtlas <> -1 then
        gRenderBatch.EndPrimitive; // End previous draw
      prevAtlas := let.AtlasId;
      gRenderBatch.UseTexture(fontSpec.TexID[let.AtlasId]);
      gRenderBatch.BeginPrimitive(prQuads);
    end;

    gRenderBatch.TexCoord(let.u1, let.v1); gRenderBatch.Vertex(dx            , dy            + let.YOffset);
    gRenderBatch.TexCoord(let.u2, let.v1); gRenderBatch.Vertex(dx + let.Width, dy            + let.YOffset);
    gRenderBatch.TexCoord(let.u2, let.v2); gRenderBatch.Vertex(dx + let.Width, dy+let.Height + let.YOffset);
    gRenderBatch.TexCoord(let.u1, let.v2); gRenderBatch.Vertex(dx            , dy+let.Height + let.YOffset);
    Inc(dx, Max(0, let.Width + fontSpec.CharSpacing)); // CharSpacing could be negative
  end;

  procedure WriteTextOutline(aX, aY, aW, aH: Integer);
  begin
    gRenderBatch.PushLineState;
    try
      gRenderBatch.LineStateDefault;
      gRenderBatch.Color($800000FF);
      gRenderBatch.BeginPrimitive(prLineLoop);
        gRenderBatch.VertexRect(aX + 0.5, aY + 0.5, aX + aW + 0.5, aY + aH + 0.5);
      gRenderBatch.EndPrimitive;
    finally
      gRenderBatch.PopLineState;
    end;
  end;

var
  setupClipXApplied: Boolean;
begin
  if (aText = '') or (aColor = $00000000) or DBG_SKIP_RENDER_TEXT then Exit;

  SetLength(colors, 0);

  setupClipXApplied := aWidth <> 0;
  if setupClipXApplied then
    SetupClipX(aLeft, aLeft + aWidth);

  //Look for [$FFFFFF][] patterns that markup text color
  off := 1;
  if not aIgnoreMarkup then
  repeat
    I := PosEx('[', aText, off);

    //Check for reset
    if (I <> 0) and (I+1 <= Length(aText)) and (aText[I+1] = ']') then
    begin
      SetLength(colors, Length(colors) + 1);
      colors[High(colors)].FirstChar := I;
      colors[High(colors)].Color := 0;
      if not aShowMarkup then Delete(aText, I, 2);
    end;

    //Check for new color
    if (I <> 0) and (I+8 <= Length(aText))
    and (aText[I+1] = '$') and (aText[I+8] = ']')
    and TryStrToInt(Copy(aText, I+1, 7), tmpColor) then
    begin
      SetLength(colors, Length(colors) + 1);
      colors[High(colors)].FirstChar := I;
      if aShowMarkup then
        Inc(colors[High(colors)].FirstChar, 9); //Don't color the markup itself
      colors[High(colors)].Color := Abs(tmpColor) or $FF000000;
      if not aShowMarkup then
      begin
        Delete(aText, I, 9);
        off := I; //We could try to find 1 more color right after this one (could happen in case of wrap colors)
      end else
        off := I + 1; //Continue search from the next letter
    end
    else
      off := I + 1; //Continue search from the next letter

  until(I = 0);


  fontSpec := gRes.Fonts[aFont]; //Shortcut

  //Calculate line count and each lines width to be able to properly aAlign them
  lineCount := 1;
  if not aShowEolSymbol then
    for I := 1 to Length(aText) do
      if aText[I] = #124 then
        Inc(lineCount);

  SetLength(lineWidth, lineCount+2); //1..n+1 (for last line)

  lineCount := 1;

  for I := 1 to Length(aText) do
  begin
    if aText[I] = #9 then // Tab char
      lineWidthInc := (Floor(lineWidth[lineCount] / aTabWidth) + 1) * aTabWidth - lineWidth[lineCount]
    else
      lineWidthInc := fontSpec.GetCharWidth(aText[I], aShowEolSymbol);
    Inc(lineWidth[lineCount], lineWidthInc);

    //If EOL or aText end
    if (not aShowEolSymbol and (aText[I] = #124)) or (I = Length(aText)) then
    begin
      if aText[I] <> #9 then // for Tab reduce line width for CharSpacing and also for TAB 'jump'
        lineWidthInc := 0;
      lineWidth[lineCount] := Math.max(0, lineWidth[lineCount] - fontSpec.CharSpacing - lineWidthInc); //Remove last interletter space and negate double EOLs
      Inc(lineCount);
    end;
  end;

  lineHeight := fontSpec.BaseHeight + fontSpec.LineSpacing;

  dec(lineCount);
  blockWidth := 0;
  for I := 1 to lineCount do
    blockWidth := Math.Max(blockWidth, lineWidth[I]);

  case aAlign of
    taLeft:   dx := aLeft;
    taCenter: dx := aLeft + (aWidth - lineWidth[1]) div 2;
    taRight:  dx := aLeft + aWidth - lineWidth[1];
    else      dx := aLeft;
  end;
  dy := aTop;
  lineCount := 1;

  gRenderBatch.Color(aColor);

  K := 0;
  prevAtlas := -1;
  for I := 1 to Length(aText) do
  begin
    //Loop as there might be adjoined tags on same position
    while (K < Length(colors)) and (I = colors[K].FirstChar) do
    begin
      if colors[K].Color = 0 then
        gRenderBatch.Color(aColor)
      else
        gRenderBatch.Color(colors[K].Color);
      Inc(K);
    end;

    case aText[I] of
      #9:   dx := aLeft + (Floor((dx - aLeft) / aTabWidth) + 1) * aTabWidth;
      #32:  Inc(dx, fontSpec.WordSpacing);
      #124: if aShowEolSymbol then
              DrawLetter
            else
            begin
              //KaM uses #124 or vertical bar (|) for new lines in the LIB files,
              //so lets do the same here. Saves complex conversions...
              Inc(dy, lineHeight);
              Inc(lineCount);
              case aAlign of
                taLeft:   dx := aLeft;
                taCenter: dx := aLeft + (aWidth - lineWidth[lineCount]) div 2;
                taRight:  dx := aLeft + aWidth - lineWidth[lineCount];
              end;
            end;
    else
      DrawLetter;
    end;

    //When we reach the end, if we painted something then we need to end it
    if (I = Length(aText)) and (prevAtlas <> -1) then
      gRenderBatch.EndPrimitive;
  end;

  if DBG_SHOW_TEXT_OUTLINES then
  begin
    case aAlign of
      taCenter: dx := aLeft + (aWidth - blockWidth) div 2;
      taRight:  dx := aLeft + (aWidth - blockWidth);
      else      dx := aLeft;
    end;

    WriteTextOutline(dx, aTop, blockWidth, lineHeight*lineCount);
    WriteTextOutline(dx, aTop, blockWidth, lineHeight);
  end;

  if setupClipXApplied then
    ReleaseClipX;
end;


class procedure TKMRenderUI.WriteTextInShape(const aText: string; X,Y: SmallInt; aLineColor, aTextColor: Cardinal; aShapeColor1: Cardinal = $80000000;
                                             aText2: string = ''; aShapeColor2: Cardinal = 0; aTextColor2: Cardinal = 0);
var
  W, W1, W2: Integer;
  hasText2: Boolean;
begin
  hasText2 := aShapeColor2 <> 0;

  W1 := 10 + 10 * Length(aText);
  W2 := Ord(hasText2)*(10 + 10 * Length(aText2));
  W := W1 + W2;
  WriteShape(X - W div 2, Y - 10, W1, 20, aShapeColor1);

  if hasText2 then
  begin
    WriteShape  (X - W div 2 + W1, Y - 10, W2, 20, aShapeColor2);
    WriteText   (X - W div 2 + W1 + W2 div 2, Y - 7, 0, aText2, fntMetal, taCenter, aTextColor2);
    WriteOutline(X - W div 2, Y - 10, W, 20, 2, aLineColor); // Outline for both texts
    // Separator between texts
    WriteLine   (X - W div 2 + W1, Y - 10,
                 X - W div 2 + W1, Y + 10, aLineColor, $FFFF, 2);
  end
  else
    WriteOutline(X - W div 2, Y - 10, W1, 20, 2, aLineColor);

  //Paint the label on top of the background
  WriteText(X - ((W - W1) div 2), Y - 7, 0, aText, fntMetal, taCenter, aTextColor);
end;


class procedure TKMRenderUI.WriteTexture(aLeft, aTop, aWidth, aHeight: SmallInt; const aTexture: TTexture; aCol: TColor4);
begin
  gRenderBatch.UseTexture(aTexture.Tex);
  gRenderBatch.Color(aCol);
  gRenderBatch.TextureRect(aLeft, aTop, aLeft+aWidth, aTop+aHeight, 0, 0, aTexture.U, aTexture.V);
end;


class procedure TKMRenderUI.WriteCircle(aCenterX, aCenterY: SmallInt; aRadius: Byte; aFillColor: TColor4);
var
  ang: Single;
  I: Byte;
begin
  if aRadius = 0 then Exit;

  gRenderBatch.UseFlat;
  gRenderBatch.Color(aFillColor);
  gRenderBatch.BeginPrimitive(prPolygon);
    for I := 0 to 15 do
    begin
      ang := I / 8 * Pi;
      gRenderBatch.Vertex(aCenterX + Sin(ang) * aRadius, aCenterY + Cos(ang) * aRadius);
    end;
  gRenderBatch.EndPrimitive;
end;


class procedure TKMRenderUI.WriteShadow(aLeft, aTop, aWidth, aHeight: SmallInt; aBlur: Byte; aCol: TColor4);

  procedure DoNode(aX, aY: Single; aColor: TColor4);
  begin
    gRenderBatch.Color(aColor);
    gRenderBatch.Vertex(aX, aY);
  end;

var
  bCol: TColor4;
begin
  //Same color, but fully transparent
  bCol := aCol and $FFFFFF;

  gRenderMatrix.Push;
  try
    //Slightly shifted shadow looks nicer
    gRenderMatrix.Translate(aLeft + aBlur / 8, aTop + aBlur / 6);

    gRenderBatch.FillRect(0, 0, aWidth, aHeight, aCol);

    gRenderBatch.BeginPrimitive(prQuadStrip);
      DoNode(-aBlur, 0, bCol);
      DoNode(0, 0, aCol);
      DoNode(-aBlur * 0.7, -aBlur * 0.7, bCol);
      DoNode(0, 0, aCol);
      DoNode(0, -aBlur, bCol);
      DoNode(0, 0, aCol);

      DoNode(aWidth, -aBlur, bCol);
      DoNode(aWidth, 0, aCol);
      DoNode(aWidth + aBlur * 0.7, -aBlur * 0.7, bCol);
      DoNode(aWidth, 0, aCol);
      DoNode(aWidth + aBlur, 0, bCol);
      DoNode(aWidth, 0, aCol);

      DoNode(aWidth + aBlur, aHeight, bCol);
      DoNode(aWidth, aHeight, aCol);
      DoNode(aWidth + aBlur * 0.7, aHeight + aBlur * 0.7, bCol);
      DoNode(aWidth, aHeight, aCol);
      DoNode(aWidth, aHeight + aBlur, bCol);
      DoNode(aWidth, aHeight, aCol);

      DoNode(0, aHeight + aBlur, bCol);
      DoNode(0, aHeight, aCol);
      DoNode(-aBlur * 0.7, aHeight + aBlur * 0.7, bCol);
      DoNode(0, aHeight, aCol);
      DoNode(-aBlur, aHeight, bCol);
      DoNode(0, aHeight, aCol);

      DoNode(-aBlur, 0, bCol);
      DoNode(0, 0, aCol);
    gRenderBatch.EndPrimitive;
  finally
    gRenderMatrix.Pop;
  end;
end;


initialization
begin
  {$IFDEF WDC}
  //todo -cPractical: Move into class constructor
  TKMRenderUI.fClipXStack := TStack<TKMRangeInt>.Create;
  TKMRenderUI.fClipYStack := TStack<TKMRangeInt>.Create;
  {$ENDIF}
end;


finalization
begin
  {$IFDEF WDC}
  TKMRenderUI.fClipXStack.Free;
  TKMRenderUI.fClipYStack.Free;
  {$ENDIF}
end;


end.
