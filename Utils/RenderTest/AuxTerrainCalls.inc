// Body of a procedure that draws with "aux", see AuxCalls.inc
// Aux methods of the game scene, in tiles
var
  points: TKMPointArray;
  pointsF: TKMPointFArray;
  list: TKMPointList;
  I, K: Integer;
begin
  aux.Quad(1, 1, $80FF0000);
  aux.Quad(2.5, 1.5, $800000FF);
  // Many quads of the same color, as the passability overlay does
  aux.SetColor($4000FF00);
  for I := 5 to 7 do
    for K := 1 to 7 do
      aux.Quad(K, I);

  aux.CircleOnTerrain(4.5, 1.5, 0.7, $4000FFFF, $FFFFFFFF);
  aux.SquareOnTerrain(0.5, 2.25, 3.5, 4.75, $FF00FF00);
  aux.SquareOnTerrain(5.25, 2.5, 7.25, 3.5, $FFFF00FF, 1);
  aux.LineOnTerrain(0.5, 0.5, 7.5, 7.5, $FFFFFFFF);
  aux.LineOnTerrain(0.5, 7.5, 7.5, 4.5, $FF00FFFF, $F0F0, False);
  aux.TriangleOnTerrain(4, 4, 5.5, 2.5, 7, 4.5, $800080FF);
  aux.DotOnTerrain(6.5, 1, $FF00FF00, 0.2);
  aux.RenderWireTile(KMPoint(4, 6), $FF0000FF, 0.1);
  aux.Projectile(1, 5, 3, 6.5);
  aux.UnitPointers(2, 7, 3);
  aux.UnitMoves(KMRect(1, 1, 7, 7));

  SetLength(points, 3);
  points[0] := KMPoint(1, 3);
  points[1] := KMPoint(3, 6);
  points[2] := KMPoint(5, 5);
  aux.LineOnTerrain(points, $FF80FF00, 3);
  SetLength(pointsF, 2);
  pointsF[0] := KMPointF(5.5, 5.5);
  pointsF[1] := KMPointF(7.5, 6.5);
  aux.LineOnTerrain(pointsF, $FF0080FF, -1, lmPairs);

  list := TKMPointList.Create;
  list.Add(KMPoint(2, 2));
  list.Add(KMPoint(4, 3));
  list.Add(KMPoint(7, 2));
  aux.LineOnTerrain(list, $FFFF8000, 0.25);
  aux.UnitRoute(list, 1, 12345);
  list.Free;
end;
