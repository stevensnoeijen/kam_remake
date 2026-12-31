unit TestFramework;
//Minimal DUnit-style facade over fpcunit, so the DUnit test units compile with FPC unchanged.
//Only on the FPC runner's unit path: Delphi keeps using the real DUnit TestFramework.
{$mode delphi}
interface
uses
  fpcunit, testregistry;

type
  TTestCase = class(fpcunit.TTestCase)
  protected
    procedure Check(aCondition: Boolean; const aMsg: string = '');
    procedure CheckEqualsString(const aExpected, aActual: string; const aMsg: string = '');
  public
    //DUnit registers a suite, fpcunit registers the class
    class function Suite: TTestCaseClass;
  end;

  TTestCaseClass = fpcunit.TTestCaseClass;

procedure RegisterTest(aClass: TTestCaseClass); overload;
procedure RegisterTest(const aSuitePath: string; aClass: TTestCaseClass); overload;


implementation


procedure TTestCase.Check(aCondition: Boolean; const aMsg: string = '');
begin
  AssertTrue(aMsg, aCondition);
end;


procedure TTestCase.CheckEqualsString(const aExpected, aActual: string; const aMsg: string = '');
begin
  AssertEquals(aMsg, aExpected, aActual);
end;


class function TTestCase.Suite: TTestCaseClass;
begin
  Result := Self;
end;


procedure RegisterTest(aClass: TTestCaseClass);
begin
  testregistry.RegisterTest(aClass);
end;


procedure RegisterTest(const aSuitePath: string; aClass: TTestCaseClass);
begin
  testregistry.RegisterTest(aSuitePath, aClass);
end;


end.
