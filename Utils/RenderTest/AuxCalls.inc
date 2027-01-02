// Body of a procedure that draws with "aux". Included twice: with TKMRenderAux and with the version from before the port
// Aux methods of the UI, in pixels
var
  points: TKMPointFArray;
begin
  aux.Circle(60, 60, 45, $80FF8000, $FF00FFFF);
  aux.Dot(140, 40, $FF0000FF, 6);
  aux.Line(10, 130, 240, 130, $FFFFFFFF);
  aux.Line(10, 145, 240, 160, $FF00FFFF, $F0F0);
  aux.Line(130.5, 10.5, 130.5, 250.5, $FF00C0FF, $F0F0, 2);
  aux.Line(10.5, 170.5, 240.5, 170.5, $A0FFFFFF, $FFFF, 3);
  aux.Triangle(150, 110, 190, 60, 240, 115, $C000FF00);

  SetLength(points, 4);
  points[0] := KMPointF(20.5, 190.5);
  points[1] := KMPointF(80.5, 245.5);
  points[2] := KMPointF(140.5, 190.5);
  points[3] := KMPointF(230.5, 245.5);
  aux.Line(points, TKMColor4f.New($FF40FF80));
  aux.Line(points, TKMColor4f.New($80FF4040), 3, lmPairs);

  // Takes the color set before, the same one the caller passes
  aux.SetColor($80FF00FF);
  aux.Square(KMRect(180, 10, 230, 40), TKMColor4f.New($80FF00FF));
end;
