// Cases of TKMRenderAux and TKMRenderGameAux. The legacy side is LegacyRenderAux.pas
// Text is not here, it is drawn with the fonts of the game, which need its data
const
  MAP_SIZE = 16;
  TILE_PX = 32;
  AUX_RECT: TKMRect = (Left: 1; Top: 1; Right: 7; Bottom: 7);

var
  LegacyAux: TKMLegacyRenderAux;


// A small map with uneven ground, without the game resources
procedure MakeTerrain;
var
  I, K: Integer;
begin
  // The constructor needs the tileset of the game
  gTerrain := TKMTerrain(TKMTerrain.NewInstance);
  gTerrain.Land := AllocMem(SizeOf(gTerrain.Land^));
  SetKaMSeed(1); // MakeNewMap picks random tiles
  gTerrain.LandExt := AllocMem(SizeOf(gTerrain.LandExt^));
  try
    gTerrain.MakeNewMap(MAP_SIZE, MAP_SIZE, False);
  except
    // It sets the size and the land first, then fails to calculate passability without the tileset
    on EAccessViolation do ;
  end;
  Assert(gTerrain.MapX = MAP_SIZE);

  for I := 1 to MAP_SIZE do
    for K := 1 to MAP_SIZE do
    begin
      gTerrain.LandExt^[I, K].RenderHeight := (I * 7 + K * 11) mod 13;
      if (I + K) mod 3 = 0 then
        gTerrain.Land^[I, K].Passability := [tpWalk, tpElevate, tpCutTree];
    end;

  gTerrain.Land^[2, 6].IsUnit := Pointer(1); // Only compared with nil
  gTerrain.Land^[3, 6].IsVertexUnit := vuNWSE;
  gTerrain.Fences[4, 2].Kind := fncHousePlan;

  gRenderAux := TKMRenderAux.Create;
  gRenderGameAux := TKMRenderGameAux.Create;
  LegacyAux := TKMLegacyRenderAux.Create;
end;


procedure CallAuxLegacy(aux: TKMLegacyRenderAux);
{$I AuxCalls.inc}

procedure CallAuxBatch(aux: TKMRenderAux);
{$I AuxCalls.inc}

procedure CallAuxTerrainLegacy(aux: TKMLegacyRenderAux);
{$I AuxTerrainCalls.inc}

procedure CallAuxTerrainBatch(aux: TKMRenderAux);
{$I AuxTerrainCalls.inc}


procedure DrawAux(aMode: TKMDrawMode);
begin
  if aMode = dmLegacy then
    CallAuxLegacy(LegacyAux)
  else
    CallAuxBatch(gRenderAux);
end;


// Lines 1px wide, like the UI has them, or wide and smooth ones of the game scene (see TKMRenderPool.SetDefaultRenderParams)
procedure DrawAuxTiles(aMode: TKMDrawMode; aLineWidth: Integer; aSmooth: Boolean);
begin
  gRenderMatrix.Push;
  gRenderMatrix.Scale(TILE_PX, TILE_PX, 1);

  if aMode = dmLegacy then
  begin
    TKMRender.BindTexture(0);
    glLineWidth(aLineWidth);
    if aSmooth then
      glEnable(GL_LINE_SMOOTH);
    CallAuxTerrainLegacy(LegacyAux);
    glDisable(GL_LINE_SMOOTH);
    glLineWidth(1);
  end
  else
  begin
    gRenderBatch.LineWidth := aLineWidth;
    gRenderBatch.LineSmooth := aSmooth;
    CallAuxTerrainBatch(gRenderAux);
    gRenderBatch.LineSmooth := False;
    gRenderBatch.LineWidth := 1;
  end;

  gRenderMatrix.Pop;
end;


procedure DrawAuxTerrain(aMode: TKMDrawMode);
begin
  DrawAuxTiles(aMode, 1, False);
end;


procedure DrawAuxScene(aMode: TKMDrawMode);
begin
  DrawAuxTiles(aMode, 2, True);
end;


// Passability overlay, the legacy side is what TKMRenderGameAux did before
procedure DrawPassability(aMode: TKMDrawMode);

  procedure DrawLegacy(aPass: TKMTerrainPassability);
  var
    I, K: Integer;
  begin
    glColor4f(0, 1, 0, 0.25);
    for I := AUX_RECT.Top to AUX_RECT.Bottom do
      for K := AUX_RECT.Left to AUX_RECT.Right do
        if aPass in gTerrain.Land^[I, K].Passability then
          case aPass of
            tpCutTree:  LegacyAux.CircleOnTerrain(K - 1, I - 1, 0.25, $3F00FF00, icCyan);
            tpElevate:  LegacyAux.DotOnTerrain(K - 1, I - 1, icCyan);
          else
            LegacyAux.Quad(K, I);
          end;
  end;

const
  PASS: array [0..2] of TKMTerrainPassability = (tpWalk, tpCutTree, tpElevate);
var
  I: Integer;
begin
  gRenderMatrix.Push;
  gRenderMatrix.Scale(TILE_PX, TILE_PX, 1);
  for I := 0 to High(PASS) do
    if aMode = dmLegacy then
    begin
      TKMRender.BindTexture(0);
      DrawLegacy(PASS[I]);
    end
    else
      gRenderGameAux.Passability(AUX_RECT, Ord(PASS[I]));
  gRenderMatrix.Pop;
end;
