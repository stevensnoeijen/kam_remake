unit TestKM_RenderMatrix;
interface
uses
  TestFramework,
  KM_RenderMatrix;

type
  // Test methods for the matrices that replace those of OpenGL
  TestTKMRenderMatrix = class(TTestCase)
  strict private
    procedure CheckPoint(const aMatrix: TKMMatrix4f; aX, aY, aZ, aExpectedX, aExpectedY, aExpectedZ: Single; const aMsg: string);
  published
    procedure TestOrtho;
    procedure TestPerspective;
    procedure TestRotation;
    procedure TestMultiplyInPlace;
    procedure TestOrderOfOperations;
    procedure TestPushPop;
    procedure TestMVP;
  end;


implementation
uses
  Math;


{ TestTKMRenderMatrix }
procedure TestTKMRenderMatrix.CheckPoint(const aMatrix: TKMMatrix4f; aX, aY, aZ, aExpectedX, aExpectedY, aExpectedZ: Single; const aMsg: string);
begin
  aMatrix.Transform(aX, aY, aZ);
  Check(SameValue(aX, aExpectedX, 0.001), aMsg + ': X');
  Check(SameValue(aY, aExpectedY, 0.001), aMsg + ': Y');
  Check(SameValue(aZ, aExpectedZ, 0.001), aMsg + ': Z');
end;


// Same projection as TKMRender has in 2D. Screen has its Y axis going down, OpenGL has it going up
procedure TestTKMRenderMatrix.TestOrtho;
var
  M: TKMMatrix4f;
begin
  M := TKMMatrix4f.Ortho(0, 1024, 768, 0, -100, 100);
  CheckPoint(M, 0, 0, 0, -1, 1, 0, 'Top left');
  CheckPoint(M, 1024, 768, 0, 1, -1, 0, 'Bottom right');
  CheckPoint(M, 512, 384, 100, 0, 0, -1, 'Near');
  CheckPoint(M, 512, 384, -100, 0, 0, 1, 'Far');
end;


procedure TestTKMRenderMatrix.TestPerspective;
var
  M: TKMMatrix4f;
begin
  M := TKMMatrix4f.Perspective(90, 2, 1, 3);
  Check(SameValue(M.M[0], 0.5, 0.001), 'X');
  Check(SameValue(M.M[5], 1, 0.001), 'Y');
  Check(SameValue(M.M[10], -2, 0.001), 'Z');
  Check(SameValue(M.M[14], -3, 0.001), 'Z offset');
  Check(M.M[11] = -1, 'W is -Z');
  Check(M.M[15] = 0, 'W has no offset');
end;


procedure TestTKMRenderMatrix.TestRotation;
begin
  CheckPoint(TKMMatrix4f.Rotation(90, 0, 0, 1), 1, 0, 0,  0, 1, 0, 'Around Z');
  CheckPoint(TKMMatrix4f.Rotation(90, 1, 0, 0), 0, 1, 0,  0, 0, 1, 'Around X');
  CheckPoint(TKMMatrix4f.Rotation(90, 0, 5, 0), 0, 0, 1,  1, 0, 0, 'Around Y, axis gets normalized');
  CheckPoint(TKMMatrix4f.Rotation(120, 1, 1, 1), 1, 2, 3,  3, 1, 2, 'Around the diagonal');
end;


// Result must not depend on where it is assigned to
procedure TestTKMRenderMatrix.TestMultiplyInPlace;
var
  A, B, expected, M: TKMMatrix4f;
  I: Integer;
begin
  A := TKMMatrix4f.Rotation(30, 1, 2, 3).Multiply(TKMMatrix4f.Translation(5, 6, 7));
  B := TKMMatrix4f.Rotation(70, 3, 1, 2).Multiply(TKMMatrix4f.Scaling(2, 3, 4));
  expected := A.Multiply(B);

  M := A;
  M := M.Multiply(B);
  for I := 0 to 15 do
    Check(M.M[I] = expected.M[I], 'Assigned to the left one');

  M := B;
  M := A.Multiply(M);
  for I := 0 to 15 do
    Check(M.M[I] = expected.M[I], 'Assigned to the right one');
end;


// As with OpenGL, the last operation is applied to the vertex first
procedure TestTKMRenderMatrix.TestOrderOfOperations;
var
  matrix: TKMRenderMatrix;
begin
  matrix := TKMRenderMatrix.Create(False);
  try
    matrix.Translate(10, 20);
    matrix.Scale(2, 3, 1);
    CheckPoint(matrix.ModelView, 1, 1, 1, 12, 23, 1, 'Translate, scale');

    matrix.LoadIdentity;
    matrix.Scale(2, 3, 1);
    matrix.Translate(10, 20);
    CheckPoint(matrix.ModelView, 1, 1, 1, 22, 63, 1, 'Scale, translate');
  finally
    matrix.Free;
  end;
end;


procedure TestTKMRenderMatrix.TestPushPop;
var
  matrix: TKMRenderMatrix;
  I: Integer;
begin
  matrix := TKMRenderMatrix.Create(False);
  try
    // More than the stack has initially
    for I := 1 to 100 do
    begin
      matrix.Push;
      matrix.Translate(1, 0);
    end;
    CheckPoint(matrix.ModelView, 0, 0, 0, 100, 0, 0, 'Pushed');

    for I := 1 to 99 do
      matrix.Pop;
    CheckPoint(matrix.ModelView, 0, 0, 0, 1, 0, 0, 'Popped all but one');

    matrix.Pop;
    CheckPoint(matrix.ModelView, 0, 0, 0, 0, 0, 0, 'Popped');
  finally
    matrix.Free;
  end;
end;


procedure TestTKMRenderMatrix.TestMVP;
var
  matrix: TKMRenderMatrix;
begin
  matrix := TKMRenderMatrix.Create(False);
  try
    matrix.SetProjection(TKMMatrix4f.Ortho(0, 200, 100, 0, -1, 1));
    matrix.Translate(50, 25);
    matrix.Scale(50, 25, 1);
    CheckPoint(matrix.MVP, 0, 0, 0, -0.5, 0.5, 0, 'Origin');
    CheckPoint(matrix.MVP, 3, 3, 0, 1, -1, 0, 'Bottom right');
  finally
    matrix.Free;
  end;
end;


initialization
  // Register any test cases with the test runner
  RegisterTest(TestTKMRenderMatrix.Suite);
end.
