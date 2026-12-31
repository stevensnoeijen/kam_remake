program UnitTestsFPC;
//Console runner for FPC. Delphi uses UnitTests.dpr. Build and run with tools/ci/run-tests.sh
//Only tests which don't need the original game data are included
{$mode delphi}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  Classes, consoletestrunner,
  TestKM_CommonClasses in 'TestKM_CommonClasses.pas',
  TestKM_CommonUtils in 'TestKM_CommonUtils.pas',
  TestKM_PascalScript in 'TestKM_PascalScript.pas',
  TestKM_Points in 'TestKM_Points.pas',
  TestKM_Utils in 'TestKM_Utils.pas';

var
  App: TTestRunner;
begin
  DefaultRunAllTests := True;
  DefaultFormat := fPlain;
  App := TTestRunner.Create(nil);
  try
    App.Initialize;
    App.Run;
  finally
    App.Free;
  end;
end.
