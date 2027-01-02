unit KM_RenderAux;
{$I KaM_Remake.inc}
interface
uses
 KromOGLUtils,
 KM_CommonClasses, KM_CommonTypes, KM_Points,
 KM_RenderBatch;

type
  TKMLineMode = (lmStrip, lmPairs);

  //Debug symbols render
  TKMRenderAux = class
  private
    procedure RenderDot(pX, pY: Single; Size: Single = 0.05);
    procedure RenderDotOnTile(pX, pY: Single; aSize: Single = 0.1);
    procedure RenderLine(x1, y1, x2, y2: Single);
    procedure RenderQuad(pX, pY: Integer); overload;
    procedure RenderQuad(pX, pY: Single); overload;
    procedure BeginFlat(aPrimitive: TKMPrimitive);
    procedure PushThickness(aThickness: Integer);
  public
    procedure Circle(x, y, rad: Single; Fill, Line: TColor4);
    procedure CircleOnTerrain(x, y, rad: Single; Fill, Line: TColor4); overload;
    procedure CircleOnTerrain(X, Y, Rad: Single; aColor: TColor4); overload;
    procedure Dot(x, y: Single; aCol: TColor4; aSize: Single = 0.05);
    procedure DotOnTerrain(x, y: Single; aCol: TColor4; aSize: Single = 0.05);
    procedure LineOnTerrain(x1, y1, x2, y2: Single; aCol: TColor4; aPattern: Word = $FFFF; aDots: Boolean = True); overload;
    procedure LineOnTerrain(const A, B: TKMPoint; aCol: TColor4; aPattern: Word = $FFFF; aDots: Boolean = True); overload;
    procedure LineOnTerrain(const A, B: TKMPointF; aCol: TColor4; aPattern: Word = $FFFF; aDots: Boolean = True); overload;
    procedure LineOnTerrain(const aPoints: TKMPointArray; aColor: Cardinal; aThickness: Integer = -1; aLineMode: TKMLineMode = lmStrip; aPattern: Word = $FFFF); overload;
    procedure LineOnTerrain(const aPoints: TKMPointFArray; aColor: Cardinal; aThickness: Integer = -1; aLineMode: TKMLineMode = lmStrip; aPattern: Word = $FFFF); overload;
    procedure LineOnTerrain(aPoints: TKMPointList; aColor: Cardinal; aInset: Single = 0; aThickness: Integer = -1;
                            aLineMode: TKMLineMode = lmStrip; aPattern: Word = $FFFF); overload;
    procedure Line(const A, B: TKMPoint; aCol: TColor4; aPattern: Word = $FFFF); overload;
    procedure Line(const A, B: TKMPointF; aCol: TColor4; aPattern: Word = $FFFF); overload;
    procedure Line(x1, y1, x2, y2: Single; aCol: TColor4; aPattern: Word = $FFFF; aThickness: Integer = -1); overload;
    procedure Line(const aPoints: TKMPointFArray; const aColor: TKMColor4f; aThickness: Integer = -1; aLineMode: TKMLineMode = lmStrip; aPattern: Word = $FFFF); overload;
    procedure Square(const aRect: TKMRect; const aColor: TKMColor4f);
    procedure Triangle(x1, y1, x2, y2, X3, Y3: Single; aCol: TColor4);
    procedure TriangleOnTerrain(x1, y1, x2, y2, X3, Y3: Single; aCol: TColor4);
    
    procedure Projectile(x1, y1, x2, y2: Single);
    procedure SetColor(aCol: Cardinal);
    procedure QuadI(pX, pY: Integer); overload;
    procedure QuadI(pX, pY: Integer; aCol: TColor4); overload;
    procedure Quad(pX, pY: Integer); overload;
    procedure Quad(pX, pY: Integer; aCol: TColor4); overload;
    procedure Quad(pX, pY: Single); overload;
    procedure Quad(pX, pY: Single; aCol: TColor4); overload;
    procedure SquareOnTerrain(x1, y1, x2, y2: Single; aLineColor: TColor4; aThickness: Integer = -1);
    procedure Text(pX, pY: Single; const aText: string; aCol: TColor4); overload;
    procedure Text(pX, pY: Single; const aText: string; aCol: TColor4; const aInset: TKMPointF; aConsiderTextLength: Boolean = True); overload;
    procedure TextAtCorner(pX, pY: Integer; const aCorner: Byte; const aText: string; aCol: TColor4);
    procedure UnitMoves(const aRect: TKMRect);
    procedure UnitPointers(pX, pY: Single; Count: Integer);
    procedure UnitRoute(NodeList: TKMPointList; Pos: Integer; aUID: Integer);
    procedure Wires(const aRect: TKMRect);
    procedure RenderWireTile(const P: TKMPoint; Col: TColor4; aInset: Single = 0.0);
  end;


var
  gRenderAux: TKMRenderAux;


implementation
uses
  SysUtils, Math,
  KromUtils,
  KM_Defaults,
  // Do not add KM_Game dependancy, use KM_RenderGameAux instead
  KM_GameParams,
  KM_Render, KM_Terrain, KM_TerrainTypes, KM_ResTileset, KM_CommonUtils,
  KM_RenderMatrix, KM_RenderUI, KM_Resource, KM_ResFonts;


// Replacement for glBegin of untextured primitives
procedure TKMRenderAux.BeginFlat(aPrimitive: TKMPrimitive);
begin
  gRenderBatch.UseFlat;
  gRenderBatch.BeginPrimitive(aPrimitive);
end;


// Use line width of the caller when aThickness is -1. Has to be followed by gRenderBatch.PopLineState
procedure TKMRenderAux.PushThickness(aThickness: Integer);
begin
  gRenderBatch.PushLineState;
  if aThickness <> -1 then
    gRenderBatch.LineWidth := aThickness;
end;


//Simple dot to know where it actualy is
procedure TKMRenderAux.RenderDot(pX, pY: Single; Size: Single = 0.05);
begin
  //Render as quad to control the size of it
  BeginFlat(prQuads);
    gRenderBatch.VertexRect(pX - Size, pY + Size, pX + Size, pY - Size);
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.RenderDotOnTile(pX, pY: Single; aSize: Single = 0.1);
begin
  pY := gTerrain.RenderFlatToHeight(pX, pY);
  BeginFlat(prQuads);
    gRenderBatch.VertexRect(pX - aSize/2, pY + aSize/2, pX + aSize/2, pY - aSize/2);
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.RenderLine(x1, y1, x2, y2: Single);
begin
  BeginFlat(prLines);
    gRenderBatch.Vertex(x1, gTerrain.RenderFlatToHeight(x1, y1));
    gRenderBatch.Vertex(x2, gTerrain.RenderFlatToHeight(x2, y2));
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.RenderQuad(pX, pY: Integer);
begin
  if not gTerrain.TileInMapCoords(pX, pY) then Exit;

  BeginFlat(prQuads);
    with gTerrain do
    gRenderBatch.VertexQuad(pX-1,pY-1-LandExt^[pY  ,pX  ].RenderHeight/CELL_HEIGHT_DIV,
                            pX  ,pY-1-LandExt^[pY  ,pX+1].RenderHeight/CELL_HEIGHT_DIV,
                            pX  ,pY-  LandExt^[pY+1,pX+1].RenderHeight/CELL_HEIGHT_DIV,
                            pX-1,pY-  LandExt^[pY+1,pX  ].RenderHeight/CELL_HEIGHT_DIV);
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.RenderQuad(pX, pY: Single);
var
  rect: TKMRectF;
begin
  rect := KMRectF(pX - 1, pY - 1, pX, pY);

  rect := gTerrain.EnsureVerticesRectWithinMap(rect);

  BeginFlat(prQuads);
    gRenderBatch.VertexQuad(rect.Left,  gTerrain.RenderFlatToHeight(rect.Left,  rect.Top),
                            rect.Right, gTerrain.RenderFlatToHeight(rect.Right, rect.Top),
                            rect.Right, gTerrain.RenderFlatToHeight(rect.Right, rect.Bottom),
                            rect.Left,  gTerrain.RenderFlatToHeight(rect.Left,  rect.Bottom));
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.Circle(x, y, rad: Single; Fill, Line: TColor4);
const
  SEC_COUNT = 20;
var
  I: Integer;
begin
  gRenderMatrix.Push;
    gRenderMatrix.Translate(X, Y);
    gRenderBatch.Color(Fill);
    BeginFlat(prPolygon);
      for I := -SEC_COUNT to SEC_COUNT do
        gRenderBatch.Vertex(Cos(I/SEC_COUNT*pi)*Rad, Sin(I/SEC_COUNT*pi)*Rad);//-1..1
    gRenderBatch.EndPrimitive;
    BeginFlat(prPolygon);
      for I := -SEC_COUNT to SEC_COUNT do
        gRenderBatch.Vertex(Cos(I/SEC_COUNT*pi)*Rad/3, Sin(I/SEC_COUNT*pi)*Rad/3);//-1..1
    gRenderBatch.EndPrimitive;
    gRenderBatch.Color(Line);
    BeginFlat(prLineStrip);
      for I := -SEC_COUNT to SEC_COUNT do
        gRenderBatch.Vertex(Cos(I/SEC_COUNT*pi)*Rad, Sin(I/SEC_COUNT*pi)*Rad);//-1..1
    gRenderBatch.EndPrimitive;
  gRenderMatrix.Pop;
end;


procedure TKMRenderAux.CircleOnTerrain(X, Y, Rad: Single; aColor: TColor4);
begin
  CircleOnTerrain(X, Y, Rad, aColor, aColor);
end;


procedure TKMRenderAux.CircleOnTerrain(X, Y, Rad: Single; Fill, Line: TColor4);
const
  SEC_COUNT = 24;
var
  I: Integer;
  C, S: Single;
begin
  gRenderBatch.Color(Fill);
  BeginFlat(prPolygon);
    for I := -SEC_COUNT to SEC_COUNT - 1 do
    begin
      C := Cos(I / SEC_COUNT * Pi) * Rad;
      S := Sin(I / SEC_COUNT * Pi) * Rad;
      gRenderBatch.Vertex(X + C, gTerrain.RenderFlatToHeight(X + C, Y + S));
    end;
  gRenderBatch.EndPrimitive;
  gRenderBatch.Color(Line);
  BeginFlat(prLineLoop);
    for I := -SEC_COUNT to SEC_COUNT - 1 do
    begin
      C := Cos(I / SEC_COUNT * Pi) * Rad;
      S := Sin(I / SEC_COUNT * Pi) * Rad;
      gRenderBatch.Vertex(X + C, gTerrain.RenderFlatToHeight(X + C, Y + S));
    end;
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.SquareOnTerrain(X1, Y1, X2, Y2: Single; aLineColor: TColor4; aThickness: Integer = -1);
var
  I: Integer;
begin
  gRenderBatch.Color(aLineColor);
  PushThickness(aThickness);

  BeginFlat(prLineLoop);
    gRenderBatch.Vertex(X1, gTerrain.RenderFlatToHeight(X1, Y1));
    for I := Ceil(X1) to Trunc(X2) do
      gRenderBatch.Vertex(I, gTerrain.RenderFlatToHeight(I, Y1));
    gRenderBatch.Vertex(X2, gTerrain.RenderFlatToHeight(X2, Y1));

    gRenderBatch.Vertex(X2, gTerrain.RenderFlatToHeight(X2, Y2));
    for I := Trunc(X2) downto Ceil(X1) do
      gRenderBatch.Vertex(I, gTerrain.RenderFlatToHeight(I, Y2));
    gRenderBatch.Vertex(X1, gTerrain.RenderFlatToHeight(X1, Y2));
  gRenderBatch.EndPrimitive;

  gRenderBatch.PopLineState;
end;


procedure TKMRenderAux.Dot(X,Y: Single; aCol: TColor4; aSize: Single = 0.05);
begin
  gRenderBatch.Color(aCol);
  RenderDot(X, Y, aSize);
end;


procedure TKMRenderAux.DotOnTerrain(x, y: Single; aCol: TColor4; aSize: Single = 0.05);
begin
  gRenderBatch.Color(aCol);
  RenderDot(X, gTerrain.RenderFlatToHeight(X, Y), aSize);
end;


procedure TKMRenderAux.LineOnTerrain(x1, y1, x2, y2: Single; aCol: TColor4; aPattern: Word = $FFFF; aDots: Boolean = True);
begin
  gRenderBatch.Color(aCol);
  gRenderBatch.PushLineState;
  gRenderBatch.LineStipple(2, aPattern);
  RenderLine(X1,Y1,X2,Y2);
  gRenderBatch.PopLineState;
  if aDots then
  begin
    RenderDot(X1, gTerrain.RenderFlatToHeight(X1, Y1));
    RenderDot(X2, gTerrain.RenderFlatToHeight(X2, Y2));
  end;
end;


procedure TKMRenderAux.LineOnTerrain(const A,B: TKMPoint; aCol: TColor4; aPattern: Word = $FFFF; aDots: Boolean = True);
begin
  LineOnTerrain(A.X, A.Y, B.X, B.Y, aCol, aPattern, aDots);
end;


procedure TKMRenderAux.LineOnTerrain(const A,B: TKMPointF; aCol: TColor4; aPattern: Word = $FFFF; aDots: Boolean = True);
begin
  LineOnTerrain(A.X, A.Y, B.X, B.Y, aCol, aPattern, aDots);
end;


procedure TKMRenderAux.Line(const A, B: TKMPoint; aCol: TColor4; aPattern: Word = $FFFF);
begin
  Line(A.X, A.Y, B.X, B.Y, aCol, aPattern);
end;


procedure TKMRenderAux.Line(const A, B: TKMPointF; aCol: TColor4; aPattern: Word = $FFFF);
begin
  Line(A.X, A.Y, B.X, B.Y, aCol, aPattern);
end;


procedure TKMRenderAux.Line(X1,Y1,X2,Y2: Single; aCol: TColor4; aPattern: Word = $FFFF; aThickness: Integer = -1);
begin
  gRenderBatch.Color(aCol);
  PushThickness(aThickness);
  gRenderBatch.LineStipple(2, aPattern);

  BeginFlat(prLines);
    gRenderBatch.Vertex(x1, y1);
    gRenderBatch.Vertex(x2, y2);
  gRenderBatch.EndPrimitive;

  RenderDot(X1, Y1);
  RenderDot(X2, Y2);

  gRenderBatch.PopLineState;
end;


procedure TKMRenderAux.Line(const aPoints: TKMPointFArray; const aColor: TKMColor4f; aThickness: Integer = -1; aLineMode: TKMLineMode = lmStrip;
                          aPattern: Word = $FFFF);
var
  I: Integer;
  primitive: TKMPrimitive;
begin
  case aLineMode of
    lmStrip:  primitive := prLineStrip;
    lmPairs:  primitive := prLines;
  else
    raise Exception.Create('Wrong LineMode');
  end;

  gRenderBatch.Color(aColor.R, aColor.G, aColor.B, aColor.A);
  PushThickness(aThickness);

  BeginFlat(primitive);
    for I := 0 to High(aPoints) do
      gRenderBatch.Vertex(aPoints[I].X, aPoints[I].Y);
  gRenderBatch.EndPrimitive;

  gRenderBatch.PopLineState;
end;


procedure TKMRenderAux.Square(const aRect: TKMRect; const aColor: TKMColor4f);
begin
  gRenderBatch.Color(aColor.R, aColor.G, aColor.B, aColor.A);
  BeginFlat(prQuads);
    gRenderBatch.VertexRect(aRect.Left, aRect.Top, aRect.Right, aRect.Bottom);
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.LineOnTerrain(const aPoints: TKMPointFArray; aColor: Cardinal; aThickness: Integer = -1;
                                   aLineMode: TKMLineMode = lmStrip; aPattern: Word = $FFFF);
var
  I: Integer;
  primitive: TKMPrimitive;
begin
  case aLineMode of
    lmStrip:  primitive := prLineStrip;
    lmPairs:  primitive := prLines;
  else
    raise Exception.Create('Wrong LineMode');
  end;

  gRenderBatch.Color(aColor);
  PushThickness(aThickness);

  BeginFlat(primitive);
    for I := 0 to High(aPoints) do
      gRenderBatch.Vertex(aPoints[I].X, gTerrain.RenderFlatToHeight(aPoints[I].X, aPoints[I].Y));
  gRenderBatch.EndPrimitive;

  gRenderBatch.PopLineState;
end;


procedure TKMRenderAux.LineOnTerrain(const aPoints: TKMPointArray; aColor: Cardinal; aThickness: Integer;
                                   aLineMode: TKMLineMode; aPattern: Word);
var
  I: Integer;
  primitive: TKMPrimitive;
begin
  case aLineMode of
    lmStrip:  primitive := prLineStrip;
    lmPairs:  primitive := prLines;
  else
    raise Exception.Create('Wrong LineMode');
  end;

  gRenderBatch.Color(aColor);
  PushThickness(aThickness);

  BeginFlat(primitive);
    for I := 0 to High(aPoints) do
      gRenderBatch.Vertex(aPoints[I].X, gTerrain.RenderFlatToHeight(aPoints[I].X, aPoints[I].Y));
  gRenderBatch.EndPrimitive;

  gRenderBatch.PopLineState;
end;


procedure TKMRenderAux.LineOnTerrain(aPoints: TKMPointList; aColor: Cardinal; aInset: Single = 0; aThickness: Integer = -1;
                                   aLineMode: TKMLineMode = lmStrip; aPattern: Word = $FFFF);
var
  I: Integer;
  primitive: TKMPrimitive;
begin
  case aLineMode of
    lmStrip:  primitive := prLineStrip;
    lmPairs:  primitive := prLines;
  else
    raise Exception.Create('Wrong LineMode');
  end;

  gRenderBatch.Color(aColor);
  PushThickness(aThickness);

  BeginFlat(primitive);
    for I := 0 to aPoints.Count - 1 do
      gRenderBatch.Vertex(aPoints[I].X + aInset, gTerrain.RenderFlatToHeight(aPoints[I].X + aInset, aPoints[I].Y + aInset));
  gRenderBatch.EndPrimitive;

  gRenderBatch.PopLineState;
end;


procedure TKMRenderAux.Triangle(x1, y1, x2, y2, X3, Y3: Single; aCol: TColor4);
begin
  gRenderBatch.Color(aCol);
  BeginFlat(prTriangles);
    gRenderBatch.Vertex(x1, y1);
    gRenderBatch.Vertex(x2, y2);
    gRenderBatch.Vertex(x3, y3);
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.TriangleOnTerrain(x1, y1, x2, y2, X3, Y3: Single; aCol: TColor4);
begin
  gRenderBatch.Color(aCol);
  BeginFlat(prTriangles);
    gRenderBatch.Vertex(x1, gTerrain.RenderFlatToHeight(x1, y1));
    gRenderBatch.Vertex(x2, gTerrain.RenderFlatToHeight(x2, y2));
    gRenderBatch.Vertex(x3, gTerrain.RenderFlatToHeight(x3, y3));
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.Projectile(x1, y1, x2, y2: Single);
begin
  gRenderBatch.Color(1, 1, 0);
  RenderDot(x1, y1);
  gRenderBatch.Color(1, 0, 0);
  RenderDot(x2, y2, 0.1);
  RenderLine(x1, y1, x2, y2);
end;


procedure TKMRenderAux.SetColor(aCol: Cardinal);
begin
  gRenderBatch.Color(aCol);
end;


procedure TKMRenderAux.Quad(pX, pY: Integer);
begin
  RenderQuad(pX, pY);
end;


procedure TKMRenderAux.QuadI(pX, pY: Integer);
begin
  Quad(pX, pY);
end;


procedure TKMRenderAux.Quad(pX, pY: Integer; aCol: TColor4);
begin
  gRenderBatch.Color(aCol);
  RenderQuad(pX, pY);
end;


procedure TKMRenderAux.QuadI(pX, pY: Integer; aCol: TColor4);
begin
  Quad(pX, pY, aCol);
end;


procedure TKMRenderAux.Quad(pX, pY: Single);
begin
  RenderQuad(pX, pY);
end;


procedure TKMRenderAux.Quad(pX, pY: Single; aCol: TColor4);
begin
  gRenderBatch.Color(aCol);
  RenderQuad(pX, pY);
end;


procedure TKMRenderAux.Text(pX, pY: Single; const aText: string; aCol: TColor4);
begin
  Text(pX, pY, aText, aCol, KMPOINTF_ZERO);
end;


// aConsiderTextLength - center the text, otherwise it starts at the position
// Drawn with the game font, since OpenGL raster fonts are not available everywhere
procedure TKMRenderAux.Text(pX, pY: Single; const aText: string; aCol: TColor4; const aInset: TKMPointF; aConsiderTextLength: Boolean = True);
const
  TEXT_FONT = fntMini;
  CULL_MARGIN = 100; // Pixels
  ALIGN: array [Boolean] of TKMTextAlign = (taLeft, taCenter);
var
  x, y, z: Single;
begin
  if aText = '' then Exit;
  // There are no flat screen coordinates to print at in the experimental 3D render
  if RENDER_3D then Exit;

  x := pX + aInset.X - 0.5;
  y := gTerrain.RenderFlatToHeight(x, pY + aInset.Y - 0.5);
  z := 0;
  gRenderMatrix.Transform(x, y, z); // Into pixels, so the text does not scale with the zoom

  // Also keeps the coordinates within SmallInt range
  if not InRange(x, -CULL_MARGIN, gRender.ScreenX + CULL_MARGIN)
  or not InRange(y, -CULL_MARGIN, gRender.ScreenY + CULL_MARGIN) then Exit;

  gRenderMatrix.Push;
    gRenderMatrix.LoadIdentity;
    // Position is the base line of the text
    TKMRenderUI.WriteText(Round(x), Round(y) - gRes.Fonts[TEXT_FONT].BaseHeight, 0, UnicodeString(aText), TEXT_FONT,
                          ALIGN[aConsiderTextLength], aCol, True);
  gRenderMatrix.Pop;
end;


procedure TKMRenderAux.TextAtCorner(pX, pY: Integer; const aCorner: Byte; const aText: string; aCol: TColor4);
begin
  case aCorner of
    0:  Text(pX - 0.3, pY - 0.3, aText, aCol, KMPOINTF(0.02, 0.02));
    1:  Text(pX + 0.3, pY - 0.3, aText, aCol, KMPOINTF(0.02, 0.02));
    2:  Text(pX + 0.3, pY + 0.3, aText, aCol, KMPOINTF(0.02, 0.02));
    3:  Text(pX - 0.3, pY + 0.3, aText, aCol, KMPOINTF(0.02, 0.02));
  else
    raise Exception.Create('Wrong corner: ' + IntToStr(aCorner));
  end;
end;


procedure TKMRenderAux.UnitMoves(const aRect: TKMRect);
var
  I, K: Integer;
  vertexUsage: Byte;
begin
  gRenderBatch.BeginBatch;
  try
    for I := aRect.Top to aRect.Bottom do
    for K := aRect.Left to aRect.Right do
    begin
      if gTerrain.Land^[I,K].IsVertexUnit <> vuNone then
      begin
        vertexUsage := byte(gTerrain.Land^[I,K].IsVertexUnit);
        gRenderBatch.Color(1-vertexUsage/3, vertexUsage/3, 0.6, 0.8);
        RenderDot(K, gTerrain.RenderFlatToHeight(K,I), 0.3);
      end;
      if gTerrain.Land^[I,K].IsUnit <> nil then
      begin
        gRenderBatch.Color(0.17, 0.83, 0, 0.8);
        RenderQuad(K,I);
      end;
    end;
  finally
    gRenderBatch.EndBatch;
  end;
end;


procedure TKMRenderAux.UnitPointers(pX,pY: Single; Count: Integer);
var
  I: Integer;
begin
  for I := 1 to Count do
    RenderDot(pX+I/5, gTerrain.RenderFlatToHeight(pX,pY));
end;


procedure TKMRenderAux.UnitRoute(NodeList: TKMPointList; Pos: Integer; aUID: Integer);
var
  I, K: Integer;
  faceX, faceY: Single;
  col: TKMColor3f;
begin
  if NodeList.Count = 0 then Exit;

//  case aUnitType of
//    1: glColor3f(1,0,0); //Serf
//    10: glColor3f(1,0,1); //Worker
//    15..30: glColor3f(0,1,0); //Army
//    31..38: glColor3f(0,0.5,0); //Animals
//    else glColor3f(1,1,0); //Citizens
//  end;

  col := TKMColor3f.RandomWSeed(aUID);
  gRenderBatch.Color(col.R, col.G, col.B);

  for I := 0 to NodeList.Count - 1 do
    RenderDotOnTile(NodeList[I].X + 0.5, NodeList[I].Y + 0.5);

  BeginFlat(prLineStrip);
    for I := 0 to NodeList.Count - 1 do
      gRenderBatch.Vertex(NodeList[I].X-0.5, gTerrain.RenderFlatToHeight(NodeList[I].X-0.5, NodeList[I].Y-0.5));
  gRenderBatch.EndPrimitive;

  if SHOW_UNIT_ROUTES_STEPS then
    for I := 0 to NodeList.Count - 1 do
      Text(NodeList[I].X, NodeList[I].Y, IntToStr(I), $FFFFFFFF);

  gRenderBatch.Color(1,1,1); //Vector where unit is going to
  I := Pos;
  K := Min(Pos + 1, NodeList.Count - 1);
  faceX := Mix(NodeList[I].X - 0.5, NodeList[K].X - 0.5, 0.4);
  faceY := Mix(NodeList[I].Y - 0.5, NodeList[K].Y - 0.5, 0.4) + 0.2; //0.2 to render vector a bit lower so it won't gets overdrawned by another route
  RenderDotOnTile(NodeList[I].X + 0.5, NodeList[I].Y + 0.5 + 0.2);
  BeginFlat(prLines);
    gRenderBatch.Vertex(NodeList[I].X-0.5, gTerrain.RenderFlatToHeight(NodeList[I].X+0.5,NodeList[I].Y+0.5) + 0.2);
    gRenderBatch.Vertex(faceX, gTerrain.RenderFlatToHeight(faceX+1, faceY+1));
  gRenderBatch.EndPrimitive;
end;


procedure TKMRenderAux.Wires(const aRect: TKMRect);
var
  I, K: Integer;
begin
  gRenderBatch.BeginBatch;
  try
    gRenderBatch.Color(0.8, 1, 0.6);
    for I := aRect.Top to aRect.Bottom + 1 do
    begin
      BeginFlat(prLineStrip);
      for K := aRect.Left to aRect.Right + 1 do
        gRenderBatch.Vertex(K - 1, I - 1 - gTerrain.LandExt^[I, K].RenderHeight / CELL_HEIGHT_DIV);
      gRenderBatch.EndPrimitive;
    end;

    gRenderBatch.PushLineState;
      gRenderBatch.PointSize := 3;
      BeginFlat(prPoints);
      for I := aRect.Top to aRect.Bottom + 1 do
      for K := aRect.Left to aRect.Right + 1 do
      begin
        //gRenderBatch.Color(gTerrain.Land^[I,K].Height/100,0,0,1.2-sqrt(sqr(I-MapYc)+sqr(K-MapXc))/10);
        gRenderBatch.Color(Byte(gTerrain.Fences[I,K].Kind = fncHousePlan), Byte(gTerrain.Fences[I,K].Kind = fncHousePlan), 0);
        gRenderBatch.Vertex(K - 1, I - 1 - gTerrain.LandExt^[I, K].RenderHeight / CELL_HEIGHT_DIV);
      end;
      gRenderBatch.EndPrimitive;
    gRenderBatch.PopLineState;
  finally
    gRenderBatch.EndBatch;
  end;
end;


//Render wire on tile
//P - tile coords
//Col - Color
//aInset - Internal adjustment, to render wire "inside" tile
procedure TKMRenderAux.RenderWireTile(const P: TKMPoint; Col: TColor4; aInset: Single = 0.0);
begin
  if not gTerrain.TileInMapCoords(P.X, P.Y) then Exit;

  gRenderBatch.Color(Col);
  BeginFlat(prLineLoop);
    with gTerrain do begin
      gRenderBatch.Vertex(P.X-1 + aInset, P.Y-1 + aInset - LandExt^[P.Y  ,P.X  ].RenderHeight/CELL_HEIGHT_DIV);
      gRenderBatch.Vertex(P.X   - aInset, P.Y-1 + aInset - LandExt^[P.Y  ,P.X+1].RenderHeight/CELL_HEIGHT_DIV);
      gRenderBatch.Vertex(P.X   - aInset, P.Y   - aInset - LandExt^[P.Y+1,P.X+1].RenderHeight/CELL_HEIGHT_DIV);
      gRenderBatch.Vertex(P.X-1 + aInset, P.Y   - aInset - LandExt^[P.Y+1,P.X  ].RenderHeight/CELL_HEIGHT_DIV);
    end;
  gRenderBatch.EndPrimitive;
end;


end.
