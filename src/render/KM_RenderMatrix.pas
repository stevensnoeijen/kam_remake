unit KM_RenderMatrix;
{$I KaM_Remake.inc}
// Matrices on the CPU side. Replace glMatrixMode/glPushMatrix/glOrtho/glTranslate/glScale/glRotate, which GLES does not have
interface

type
  // Column-major, same as OpenGL has it: M[12..14] is the translation
  TKMMatrix4f = record
    M: array [0..15] of Single;
    class function Identity: TKMMatrix4f; static;
    class function Ortho(aLeft, aRight, aBottom, aTop, aNear, aFar: Single): TKMMatrix4f; static;
    class function Perspective(aFovY, aAspect, aNear, aFar: Single): TKMMatrix4f; static; // Same as gluPerspective
    class function Translation(aX, aY, aZ: Single): TKMMatrix4f; static;
    class function Scaling(aX, aY, aZ: Single): TKMMatrix4f; static;
    class function Rotation(aAngle, aX, aY, aZ: Single): TKMMatrix4f; static; // Angle in degrees, same as glRotatef
    function Multiply(const aRight: TKMMatrix4f): TKMMatrix4f; // Self * aRight, aRight is applied to vertices first
    procedure Transform(var aX, aY, aZ: Single); // Affine matrices only (no perspective divide)
  end;

  // Projection + stack of modelview matrices
  TKMRenderMatrix = class
  private
    fMirrorToGL: Boolean; // Repeat every operation with OpenGL, for the code which still draws with glBegin/glEnd
    fProjection: TKMMatrix4f;
    fModelView: TKMMatrix4f;
    fStack: array of TKMMatrix4f;
    fStackCount: Integer;
    function GetMVP: TKMMatrix4f;
  public
    constructor Create(aMirrorToGL: Boolean);

    property Projection: TKMMatrix4f read fProjection;
    property ModelView: TKMMatrix4f read fModelView;
    property MVP: TKMMatrix4f read GetMVP; // For the shaders that are fed with untransformed vertices (f.e. terrain VBOs)

    // Use TKMRender.SetRenderMode to change the projection, vertices batched so far need the old one
    procedure SetProjection(const aProjection: TKMMatrix4f);

    // From coordinates of the current modelview matrix to the eye space
    procedure Transform(var aX, aY, aZ: Single);

    // Drop-in replacements for their gl* counterparts, all work on the modelview matrix
    procedure LoadIdentity;
    procedure Push;
    procedure Pop;
    procedure Translate(aX, aY: Single; aZ: Single = 0);
    procedure Scale(aX, aY, aZ: Single);
    procedure Rotate(aAngle, aX, aY, aZ: Single);
  end;

var
  gRenderMatrix: TKMRenderMatrix;


implementation
uses
  Math, SysUtils,
  dglOpenGL;


{ TKMMatrix4f }
class function TKMMatrix4f.Identity: TKMMatrix4f;
begin
  Result := Scaling(1, 1, 1);
end;


class function TKMMatrix4f.Ortho(aLeft, aRight, aBottom, aTop, aNear, aFar: Single): TKMMatrix4f;
begin
  Result := Scaling(2 / (aRight - aLeft), 2 / (aTop - aBottom), -2 / (aFar - aNear));
  Result.M[12] := -(aRight + aLeft) / (aRight - aLeft);
  Result.M[13] := -(aTop + aBottom) / (aTop - aBottom);
  Result.M[14] := -(aFar + aNear) / (aFar - aNear);
end;


class function TKMMatrix4f.Perspective(aFovY, aAspect, aNear, aFar: Single): TKMMatrix4f;
var
  f: Single;
begin
  f := Cotan(DegToRad(aFovY) / 2);

  Result := Scaling(f / aAspect, f, (aFar + aNear) / (aNear - aFar));
  Result.M[11] := -1;
  Result.M[14] := 2 * aFar * aNear / (aNear - aFar);
  Result.M[15] := 0;
end;


class function TKMMatrix4f.Translation(aX, aY, aZ: Single): TKMMatrix4f;
begin
  Result := Identity;
  Result.M[12] := aX;
  Result.M[13] := aY;
  Result.M[14] := aZ;
end;


class function TKMMatrix4f.Scaling(aX, aY, aZ: Single): TKMMatrix4f;
begin
  FillChar(Result, SizeOf(Result), #0);
  Result.M[0] := aX;
  Result.M[5] := aY;
  Result.M[10] := aZ;
  Result.M[15] := 1;
end;


class function TKMMatrix4f.Rotation(aAngle, aX, aY, aZ: Single): TKMMatrix4f;
var
  len, c, s, t: Single;
begin
  Result := Identity;

  len := Sqrt(Sqr(aX) + Sqr(aY) + Sqr(aZ));
  if (len = 0) or (aAngle = 0) then Exit;

  aX := aX / len;
  aY := aY / len;
  aZ := aZ / len;
  c := Cos(DegToRad(aAngle));
  s := Sin(DegToRad(aAngle));
  t := 1 - c;

  Result.M[0] := aX * aX * t + c;
  Result.M[1] := aY * aX * t + aZ * s;
  Result.M[2] := aX * aZ * t - aY * s;
  Result.M[4] := aX * aY * t - aZ * s;
  Result.M[5] := aY * aY * t + c;
  Result.M[6] := aY * aZ * t + aX * s;
  Result.M[8] := aX * aZ * t + aY * s;
  Result.M[9] := aY * aZ * t - aX * s;
  Result.M[10] := aZ * aZ * t + c;
end;


function TKMMatrix4f.Multiply(const aRight: TKMMatrix4f): TKMMatrix4f;
var
  I, K: Integer;
  res: TKMMatrix4f;
begin
  // Delphi passes the variable to assign to as the Result, so it could be Self or aRight. Don't change it until we are done
  for I := 0 to 3 do
    for K := 0 to 3 do
      res.M[I * 4 + K] := M[K]      * aRight.M[I * 4]
                        + M[K + 4]  * aRight.M[I * 4 + 1]
                        + M[K + 8]  * aRight.M[I * 4 + 2]
                        + M[K + 12] * aRight.M[I * 4 + 3];

  Result := res;
end;


procedure TKMMatrix4f.Transform(var aX, aY, aZ: Single);
var
  x, y, z: Single;
begin
  x := aX;
  y := aY;
  z := aZ;
  aX := M[0] * x + M[4] * y + M[8]  * z + M[12];
  aY := M[1] * x + M[5] * y + M[9]  * z + M[13];
  aZ := M[2] * x + M[6] * y + M[10] * z + M[14];
end;


{ TKMRenderMatrix }
constructor TKMRenderMatrix.Create(aMirrorToGL: Boolean);
begin
  inherited Create;

  fMirrorToGL := aMirrorToGL;
  fProjection := TKMMatrix4f.Identity;
  fModelView := TKMMatrix4f.Identity;
end;


function TKMRenderMatrix.GetMVP: TKMMatrix4f;
begin
  Result := fProjection.Multiply(fModelView);
end;


procedure TKMRenderMatrix.SetProjection(const aProjection: TKMMatrix4f);
begin
  fProjection := aProjection;

  if fMirrorToGL then
  begin
    glMatrixMode(GL_PROJECTION);
    glLoadMatrixf(@fProjection.M[0]);
    glMatrixMode(GL_MODELVIEW); // Always return to the modelview matrix
  end;
end;


procedure TKMRenderMatrix.Transform(var aX, aY, aZ: Single);
begin
  fModelView.Transform(aX, aY, aZ);
end;


procedure TKMRenderMatrix.LoadIdentity;
begin
  fModelView := TKMMatrix4f.Identity;

  if fMirrorToGL then
    glLoadIdentity;
end;


procedure TKMRenderMatrix.Push;
begin
  if fStackCount = Length(fStack) then
    SetLength(fStack, fStackCount + 16);
  fStack[fStackCount] := fModelView;
  Inc(fStackCount);

  if fMirrorToGL then
    glPushMatrix;
end;


procedure TKMRenderMatrix.Pop;
begin
  Assert(fStackCount > 0, 'TKMRenderMatrix.Pop without Push');
  Dec(fStackCount);
  fModelView := fStack[fStackCount];

  if fMirrorToGL then
    glPopMatrix;
end;


procedure TKMRenderMatrix.Translate(aX, aY: Single; aZ: Single = 0);
begin
  fModelView := fModelView.Multiply(TKMMatrix4f.Translation(aX, aY, aZ));

  if fMirrorToGL then
    glTranslatef(aX, aY, aZ);
end;


procedure TKMRenderMatrix.Scale(aX, aY, aZ: Single);
begin
  fModelView := fModelView.Multiply(TKMMatrix4f.Scaling(aX, aY, aZ));

  if fMirrorToGL then
    glScalef(aX, aY, aZ);
end;


procedure TKMRenderMatrix.Rotate(aAngle, aX, aY, aZ: Single);
begin
  fModelView := fModelView.Multiply(TKMMatrix4f.Rotation(aAngle, aX, aY, aZ));

  if fMirrorToGL then
    glRotatef(aAngle, aX, aY, aZ);
end;


end.
