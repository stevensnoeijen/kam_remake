unit TestKM_PascalScript;
{$I KaM_Remake.inc}
// Calls between the game and Pascal Script, in both directions. Pascal Script passes the parameters itself, according to
// the calling convention of the CPU, so every kind of parameter needs a test on every platform.
// The shapes are the ones of the scripting API (KM_Scripting) and the script events (KM_ScriptingEvents)
interface
uses
  TestFramework,
  SysUtils, uPSRuntime;

type
  TTestIntegerArray = array of Integer;
  TTestAnsiStringArray = array of AnsiString;

  // Pascal Script records are packed
  TTestPoint = packed record X, Y: Integer; end;
  TTestRec3 = packed record A, B, C: Byte; end;
  TTestRec12 = packed record A, B, C: Integer; end;
  TTestRec14 = packed record X, Y, Terrain: Word; Rotation, Height: Byte; Obj: Word; B1, B2, B3, B4: Boolean; end;
  TTestRec16 = packed record A, B, C, D: Integer; end;
  TTestRec23 = packed record A, B, C, D, E: Integer; F, G, H: Byte; end;
  TTestRecUnaligned = packed record A: Byte; B: Integer; end;
  TTestRecStr = packed record Text: AnsiString; Num: Integer; end;
  TTestRecFloat = packed record X, Y: Single; end;
  TTestRecMixed = packed record A: Integer; S: Single; D: Double; end;
  TTestArray3 = array [0..2] of Integer;

  TTestSet6 = set of 0..5;
  TTestSet14 = set of 0..13;
  TTestSet23 = set of 0..22;
  TTestSet31 = set of 0..30;
  TTestSet38 = set of 0..37;
  TTestSet64 = set of 0..63;
  TTestSet96 = set of 0..95;
  TTestByteSet = set of Byte;

  // The class with the functions scripts can call, like TKMScriptActions
  TTestScriptApi = class
  private
    fLog: AnsiString;
    fNested: TMethod;
  public
    procedure Log(aText: AnsiString);
    function SumMany(A, B, C, D, E, F, G, H, I: Integer): Integer;
    function SumSingles(A, B, C, D, E, F, G, H, I, J: Single): Single;
    function SumMixed(A: Integer; B: Single; C: Byte; D: Double; E: Int64; F: Boolean; G: ShortInt): Double;
    function Power(aBase: Extended; aExp: Extended): Extended;
    function ExtendedMixed(A: Integer; B: Extended; C: Single; D: Extended; E: Integer): Extended;
    function AddCurrency(A: Integer; B, C: Currency): Currency;
    function Join(aLeft: AnsiString; aNum: Integer; aRight: UnicodeString): UnicodeString;
    function Format(aText: AnsiString; aParams: array of const): AnsiString;
    function SumOpenArray(aArray: array of Integer; aMul: Integer): Integer;
    function ArrayRemoveIndexI(aIndex: Integer; aArray: TTestIntegerArray): TTestIntegerArray;
    function ArrayRemoveIndexS(aIndex: Integer; aArray: TTestAnsiStringArray): TTestAnsiStringArray;
    function MapTilesArraySetS(aTilesS: TTestAnsiStringArray; aRevertOnFail: Boolean; aShowDetailedErrors: Boolean): Boolean;
    function MapTilesArraySet(aTiles: array of TTestRec14; aRevertOnFail: Boolean; aShowDetailedErrors: Boolean): Boolean;
    procedure ArrayAppend(var aArray: TTestIntegerArray; aValue: Integer);
    function SetCount6(aHand, X, Y: Integer; aSet: TTestSet6): Integer;
    function SetCount14(aHand, X, Y: Integer; aSet: TTestSet14): Integer;
    function SetCount23(aHand, X, Y: Integer; aSet: TTestSet23): Integer;
    function SetCount31(aHand, X, Y: Integer; aSet: TTestSet31): Integer;
    function SetCount38(aHand, X, Y: Integer; aSet: TTestSet38): Integer;
    function SetCount64(aHand, X, Y: Integer; aSet: TTestSet64): Integer;
    {$IFNDEF CPUAARCH64}
    function SetCount96(aHand, X, Y: Integer; aSet: TTestSet96): Integer;
    {$ENDIF}
    function SetCount256(aHand, X, Y: Integer; aSet: TTestByteSet): Integer;
    function SetGet6(aAdd: Integer): TTestSet6;
    function SetGet23(aAdd: Integer): TTestSet23;
    function SetGet31(aAdd: Integer): TTestSet31;
    function SetGet38(aAdd: Integer): TTestSet38;
    function SetGet256(aAdd: Integer): TTestByteSet;
    function PointGet(X, Y: Integer): TTestPoint;
    function Rec12Get(aBase: Integer): TTestRec12;
    function Rec16Get(aBase: Integer): TTestRec16;
    function Rec23Get(aHand, aIndex: Integer): TTestRec23;
    function RecStrGet(aNum: Integer): TTestRecStr;
    procedure RecordsLog(aPoint: TTestPoint; aRec3: TTestRec3; aRec12: TTestRec12; aRec16, aRec16B: TTestRec16; aLast: Integer);
    procedure RecordsBigLog(aRec23: TTestRec23; aRecU: TTestRecUnaligned; aRecS: TTestRecStr; aLast: Integer);
    {$IFNDEF CPUAARCH64}
    function RecordsFloatLog(aRecF: TTestRecFloat; aRecM: TTestRecMixed; aLast: Single): TTestRecMixed;
    {$ENDIF}
    function Rec23Change(aHand: Integer; var aRec: TTestRec23): Integer;
    procedure CallNested(aValue: Integer);
    procedure CallNestedSafe(aValue: Integer);
    function Split(aGroup: Integer): Integer;
    function SplitText(aGroup: Integer; var aText: AnsiString): AnsiString;
    function SplitRec(aGroup: Integer; var aCount: Integer; aRec: TTestRec23; var aRecS: TTestRecStr; aSet: TTestByteSet): TTestRec23;
    function SplitSame(var aText, aSame: AnsiString; aGroup: Integer): AnsiString;
    function SplitOpenArray(aGroup: Integer; aArray: array of Integer): Integer;
    function SplitFormat(aGroup: Integer; aParams: array of const): AnsiString;
    procedure SplitFail(aGroup: Integer; var aText: AnsiString);
  end;

  TTestKMPascalScript = class(TTestCase)
  private
    fApi: TTestScriptApi;
    fExec: TPSExec;
    fHandler: TMethod;
    procedure Load(const aScript: AnsiString);
    function Handler(const aName: AnsiString): TMethod;
    procedure RunScript(const aBody: AnsiString; const aVars: AnsiString = '');
    procedure CheckLog(const aExpected: AnsiString);
    procedure RunWithGrowingStack(const aBody, aVars: AnsiString);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    // From the game into the script
    procedure TestEventIntegers;
    procedure TestEventManyIntegers;
    procedure TestEventSmallIntegers;
    procedure TestEventFloats;
    procedure TestEventExtended;
    procedure TestEventStrings;
    procedure TestEventConsoleCommand;
    procedure TestEventVarParams;
    procedure TestEventRecords;
    procedure TestEventRecordsBig;
    {$IFNDEF CPUAARCH64}
    procedure TestEventRecordsFloat;
    {$ENDIF}
    procedure TestEventArrays;
    procedure TestEventSets;
    procedure TestEventResults;
    procedure TestEventException;
    procedure TestEventNested;
    procedure TestEventNestedError;
    procedure TestEventNestedInFinally;
    {$IFDEF CPUAARCH64}
    procedure TestEventUnsupported;
    {$ENDIF}
    // From the script into the game
    procedure TestCallNumbers;
    procedure TestCallExtended;
    procedure TestCallCurrency;
    procedure TestCallStrings;
    procedure TestCallArrays;
    procedure TestCallSets;
    procedure TestCallSetResults;
    procedure TestCallRecords;
    procedure TestCallRecordResults;
    // Script stack grows during a call into the game
    procedure TestStackGrowsResult;
    procedure TestStackGrowsVarParams;
    procedure TestStackGrowsOpenArrays;
    procedure TestStackGrowsException;
  end;


implementation
uses
  Classes, uPSCompiler, uPSUtils;

const
  API_CLASS = 'TTESTSCRIPTAPI';

  API_METHODS: array [0..{$IFDEF CPUAARCH64}43{$ELSE}45{$ENDIF}] of AnsiString = (
    'procedure Log(aText: AnsiString)',
    'function SumMany(A, B, C, D, E, F, G, H, I: Integer): Integer',
    'function SumSingles(A, B, C, D, E, F, G, H, I, J: Single): Single',
    'function SumMixed(A: Integer; B: Single; C: Byte; D: Double; E: Int64; F: Boolean; G: ShortInt): Double',
    'function Power(aBase: Extended; aExp: Extended): Extended',
    'function ExtendedMixed(A: Integer; B: Extended; C: Single; D: Extended; E: Integer): Extended',
    'function AddCurrency(A: Integer; B, C: Currency): Currency',
    'function Join(aLeft: AnsiString; aNum: Integer; aRight: UnicodeString): UnicodeString',
    'function Format(aText: AnsiString; aParams: array of const): AnsiString',
    'function SumOpenArray(aArray: array of Integer; aMul: Integer): Integer',
    'function ArrayRemoveIndexI(aIndex: Integer; aArray: TIntegerArray): TIntegerArray',
    'function ArrayRemoveIndexS(aIndex: Integer; aArray: TAnsiStringArray): TAnsiStringArray',
    'function MapTilesArraySetS(aTilesS: TAnsiStringArray; aRevertOnFail: Boolean; aShowDetailedErrors: Boolean): Boolean',
    'function MapTilesArraySet(aTiles: array of TRec14; aRevertOnFail: Boolean; aShowDetailedErrors: Boolean): Boolean',
    'procedure ArrayAppend(var aArray: TIntegerArray; aValue: Integer)',
    'function SetCount6(aHand, X, Y: Integer; aSet: TSet6): Integer',
    'function SetCount14(aHand, X, Y: Integer; aSet: TSet14): Integer',
    'function SetCount23(aHand, X, Y: Integer; aSet: TSet23): Integer',
    'function SetCount31(aHand, X, Y: Integer; aSet: TSet31): Integer',
    'function SetCount38(aHand, X, Y: Integer; aSet: TSet38): Integer',
    'function SetCount64(aHand, X, Y: Integer; aSet: TSet64): Integer',
    {$IFNDEF CPUAARCH64}
    'function SetCount96(aHand, X, Y: Integer; aSet: TSet96): Integer',
    {$ENDIF}
    'function SetCount256(aHand, X, Y: Integer; aSet: TByteSet): Integer',
    'function SetGet6(aAdd: Integer): TSet6',
    'function SetGet23(aAdd: Integer): TSet23',
    'function SetGet31(aAdd: Integer): TSet31',
    'function SetGet38(aAdd: Integer): TSet38',
    'function SetGet256(aAdd: Integer): TByteSet',
    'function PointGet(X, Y: Integer): TPoint',
    'function Rec12Get(aBase: Integer): TRec12',
    'function Rec16Get(aBase: Integer): TRec16',
    'function Rec23Get(aHand, aIndex: Integer): TRec23',
    'function RecStrGet(aNum: Integer): TRecStr',
    'procedure RecordsLog(aPoint: TPoint; aRec3: TRec3; aRec12: TRec12; aRec16, aRec16B: TRec16; aLast: Integer)',
    'procedure RecordsBigLog(aRec23: TRec23; aRecU: TRecUnaligned; aRecS: TRecStr; aLast: Integer)',
    {$IFNDEF CPUAARCH64}
    'function RecordsFloatLog(aRecF: TRecFloat; aRecM: TRecMixed; aLast: Single): TRecMixed',
    {$ENDIF}
    'function Rec23Change(aHand: Integer; var aRec: TRec23): Integer',
    'procedure CallNested(aValue: Integer)',
    'procedure CallNestedSafe(aValue: Integer)',
    'function Split(aGroup: Integer): Integer',
    'function SplitText(aGroup: Integer; var aText: AnsiString): AnsiString',
    'function SplitRec(aGroup: Integer; var aCount: Integer; aRec: TRec23; var aRecS: TRecStr; aSet: TByteSet): TRec23',
    'function SplitSame(var aText, aSame: AnsiString; aGroup: Integer): AnsiString',
    'function SplitOpenArray(aGroup: Integer; aArray: array of Integer): Integer',
    'function SplitFormat(aGroup: Integer; aParams: array of const): AnsiString',
    'procedure SplitFail(aGroup: Integer; var aText: AnsiString)'
  );


{ TTestScriptApi }
procedure TTestScriptApi.Log(aText: AnsiString);
begin
  fLog := fLog + aText + ';';
end;


function TTestScriptApi.SumMany(A, B, C, D, E, F, G, H, I: Integer): Integer;
begin
  // Different factors, to notice swapped parameters
  Result := A + 2*B + 3*C + 4*D + 5*E + 6*F + 7*G + 8*H + 9*I;
end;


function TTestScriptApi.SumSingles(A, B, C, D, E, F, G, H, I, J: Single): Single;
begin
  Result := A + 2*B + 3*C + 4*D + 5*E + 6*F + 7*G + 8*H + 9*I + 10*J;
end;


function TTestScriptApi.SumMixed(A: Integer; B: Single; C: Byte; D: Double; E: Int64; F: Boolean; G: ShortInt): Double;
begin
  Result := A + 2*B + 3*C + 4*D + 5*E + 6*Ord(F) + 7*G;
end;


function TTestScriptApi.Power(aBase: Extended; aExp: Extended): Extended;
begin
  Result := Exp(aExp * Ln(aBase));
end;


function TTestScriptApi.ExtendedMixed(A: Integer; B: Extended; C: Single; D: Extended; E: Integer): Extended;
begin
  Result := A + 2*B + 3*C + 4*D + 5*E;
end;


function TTestScriptApi.AddCurrency(A: Integer; B, C: Currency): Currency;
begin
  Result := A + B + C * 2;
end;


function TTestScriptApi.Join(aLeft: AnsiString; aNum: Integer; aRight: UnicodeString): UnicodeString;
begin
  Result := UnicodeString(aLeft) + UnicodeString(IntToStr(aNum)) + aRight;
end;


function TTestScriptApi.Format(aText: AnsiString; aParams: array of const): AnsiString;
begin
  Result := AnsiString(SysUtils.Format(string(aText), aParams));
end;


function TTestScriptApi.SumOpenArray(aArray: array of Integer; aMul: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := Low(aArray) to High(aArray) do
    Result := Result + aArray[I];
  Result := Result * aMul;
end;


function TTestScriptApi.ArrayRemoveIndexI(aIndex: Integer; aArray: TTestIntegerArray): TTestIntegerArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(aArray) - 1);
  for I := 0 to High(Result) do
    Result[I] := aArray[I + Ord(I >= aIndex)];
end;


function TTestScriptApi.ArrayRemoveIndexS(aIndex: Integer; aArray: TTestAnsiStringArray): TTestAnsiStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(aArray) - 1);
  for I := 0 to High(Result) do
    Result[I] := aArray[I + Ord(I >= aIndex)];
end;


function TTestScriptApi.MapTilesArraySetS(aTilesS: TTestAnsiStringArray; aRevertOnFail: Boolean; aShowDetailedErrors: Boolean): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(aTilesS) do
    Log(aTilesS[I]);
  Result := aRevertOnFail and not aShowDetailedErrors;
end;


function TTestScriptApi.MapTilesArraySet(aTiles: array of TTestRec14; aRevertOnFail: Boolean; aShowDetailedErrors: Boolean): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(aTiles) do
    Log(Format('%d %d %d', [aTiles[I].X, aTiles[I].Height, Ord(aTiles[I].B4)]));
  Result := aRevertOnFail and not aShowDetailedErrors;
end;


procedure TTestScriptApi.ArrayAppend(var aArray: TTestIntegerArray; aValue: Integer);
begin
  SetLength(aArray, Length(aArray) + 1);
  aArray[High(aArray)] := aValue;
end;


// The set functions return the sum of the elements. Different results when the other parameters are wrong
function TTestScriptApi.SetCount6(aHand, X, Y: Integer; aSet: TTestSet6): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 5 do
    if I in aSet then Inc(Result, I);
end;


function TTestScriptApi.SetCount14(aHand, X, Y: Integer; aSet: TTestSet14): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 13 do
    if I in aSet then Inc(Result, I);
end;


function TTestScriptApi.SetCount23(aHand, X, Y: Integer; aSet: TTestSet23): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 22 do
    if I in aSet then Inc(Result, I);
end;


function TTestScriptApi.SetCount31(aHand, X, Y: Integer; aSet: TTestSet31): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 30 do
    if I in aSet then Inc(Result, I);
end;


function TTestScriptApi.SetCount38(aHand, X, Y: Integer; aSet: TTestSet38): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 37 do
    if I in aSet then Inc(Result, I);
end;


function TTestScriptApi.SetCount64(aHand, X, Y: Integer; aSet: TTestSet64): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 63 do
    if I in aSet then Inc(Result, I);
end;


{$IFNDEF CPUAARCH64}
function TTestScriptApi.SetCount96(aHand, X, Y: Integer; aSet: TTestSet96): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 95 do
    if I in aSet then Inc(Result, I);
end;
{$ENDIF}


function TTestScriptApi.SetCount256(aHand, X, Y: Integer; aSet: TTestByteSet): Integer;
var
  I: Integer;
begin
  Result := aHand*1000 + X*2000 + Y*4000;
  for I := 0 to 255 do
    if I in aSet then Inc(Result, I);
end;


function TTestScriptApi.SetGet6(aAdd: Integer): TTestSet6;
begin
  Result := [0, aAdd];
end;


function TTestScriptApi.SetGet23(aAdd: Integer): TTestSet23;
begin
  Result := [0, 22, aAdd];
end;


function TTestScriptApi.SetGet31(aAdd: Integer): TTestSet31;
begin
  Result := [0, 30, aAdd];
end;


function TTestScriptApi.SetGet38(aAdd: Integer): TTestSet38;
begin
  Result := [0, 37, aAdd];
end;


function TTestScriptApi.SetGet256(aAdd: Integer): TTestByteSet;
begin
  Result := [0, 255, aAdd];
end;


function TTestScriptApi.PointGet(X, Y: Integer): TTestPoint;
begin
  Result.X := X;
  Result.Y := Y;
end;


function TTestScriptApi.Rec12Get(aBase: Integer): TTestRec12;
begin
  Result.A := aBase + 1;
  Result.B := aBase + 2;
  Result.C := aBase + 3;
end;


function TTestScriptApi.Rec16Get(aBase: Integer): TTestRec16;
begin
  Result.A := aBase + 1;
  Result.B := aBase + 2;
  Result.C := aBase + 3;
  Result.D := aBase + 4;
end;


function TTestScriptApi.Rec23Get(aHand, aIndex: Integer): TTestRec23;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.A := aHand;
  Result.E := aIndex;
  Result.H := 7;
end;


function TTestScriptApi.RecStrGet(aNum: Integer): TTestRecStr;
begin
  Result.Text := AnsiString('text' + IntToStr(aNum));
  Result.Num := aNum;
end;


procedure TTestScriptApi.RecordsLog(aPoint: TTestPoint; aRec3: TTestRec3; aRec12: TTestRec12; aRec16, aRec16B: TTestRec16; aLast: Integer);
begin
  Log(Format('%d %d', [aPoint.X, aPoint.Y]));
  Log(Format('%d %d %d', [aRec3.A, aRec3.B, aRec3.C]));
  Log(Format('%d %d %d', [aRec12.A, aRec12.B, aRec12.C]));
  Log(Format('%d %d %d %d', [aRec16.A, aRec16.B, aRec16.C, aRec16.D]));
  Log(Format('%d %d', [aRec16B.A, aRec16B.D]));
  Log(Format('%d', [aLast]));
end;


procedure TTestScriptApi.RecordsBigLog(aRec23: TTestRec23; aRecU: TTestRecUnaligned; aRecS: TTestRecStr; aLast: Integer);
begin
  Log(Format('%d %d %d', [aRec23.A, aRec23.E, aRec23.H]));
  Log(Format('%d %d', [aRecU.A, aRecU.B]));
  Log(aRecS.Text + Format(' %d', [aRecS.Num]));
  Log(Format('%d', [aLast]));
end;


{$IFNDEF CPUAARCH64}
function TTestScriptApi.RecordsFloatLog(aRecF: TTestRecFloat; aRecM: TTestRecMixed; aLast: Single): TTestRecMixed;
begin
  Log(Format('%d %d', [Round(aRecF.X*4), Round(aRecF.Y*4)]));
  Log(Format('%d %d %d', [aRecM.A, Round(aRecM.S*4), Round(aRecM.D*4)]));
  Log(Format('%d', [Round(aLast*4)]));
  Result.A := aRecM.A + 1;
  Result.S := aRecM.S + 1;
  Result.D := aRecM.D + 1;
end;
{$ENDIF}


function TTestScriptApi.Rec23Change(aHand: Integer; var aRec: TTestRec23): Integer;
begin
  aRec.A := aRec.A + aHand;
  aRec.H := aRec.H + 1;
  Result := aRec.E;
end;


procedure TTestScriptApi.CallNested(aValue: Integer);
type
  TNestedProc = procedure(aValue: Integer) of object;
begin
  TNestedProc(fNested)(aValue);
end;


// Like TKMScriptEvents.CallEventProc, which handles the errors of the script
procedure TTestScriptApi.CallNestedSafe(aValue: Integer);
begin
  try
    CallNested(aValue);
  except
    on E: Exception do
      Log('error');
  end;
end;


// Like TKMScriptActions.GroupOrderSplit, which triggers OnGroupBeforeOrderSplit before it has a result
function TTestScriptApi.Split(aGroup: Integer): Integer;
begin
  CallNested(aGroup);
  Result := aGroup * 2;
end;


function TTestScriptApi.SplitText(aGroup: Integer; var aText: AnsiString): AnsiString;
begin
  aText := aText + 'a';
  CallNested(aGroup);
  aText := aText + 'b';
  Result := aText + AnsiString(IntToStr(aGroup));
end;


function TTestScriptApi.SplitRec(aGroup: Integer; var aCount: Integer; aRec: TTestRec23; var aRecS: TTestRecStr; aSet: TTestByteSet): TTestRec23;
var
  I: Integer;
begin
  Inc(aCount);
  CallNested(aGroup);
  Inc(aCount);
  aRecS.Text := aRecS.Text + 'c';
  Inc(aRecS.Num);
  Result := aRec;
  Result.E := 0;
  for I := 0 to 255 do
    if I in aSet then Inc(Result.E, I);
end;


// Called with the same variable for everything
function TTestScriptApi.SplitSame(var aText, aSame: AnsiString; aGroup: Integer): AnsiString;
var
  s: AnsiString;
begin
  aText := aText + 'a';
  CallNested(aGroup);
  aSame := aSame + 'b';
  s := aText;
  Result := s + 'c';
end;


function TTestScriptApi.SplitOpenArray(aGroup: Integer; aArray: array of Integer): Integer;
begin
  CallNested(aGroup);
  Result := SumOpenArray(aArray, 2);
end;


function TTestScriptApi.SplitFormat(aGroup: Integer; aParams: array of const): AnsiString;
begin
  CallNested(aGroup);
  Result := Format('%s %d %s', aParams);
end;


procedure TTestScriptApi.SplitFail(aGroup: Integer; var aText: AnsiString);
begin
  aText := aText + 'a';
  CallNested(aGroup);
  aText := aText + 'b';
  raise Exception.Create('fail');
end;


function ScriptOnUses(Sender: TPSPascalCompiler; const aName: tbtString): Boolean;

  procedure AddSet(aCount: Integer);
  var
    I: Integer;
    s, prefix: AnsiString;
  begin
    prefix := AnsiString('e' + IntToStr(aCount) + '_');
    s := prefix + '0';
    for I := 1 to aCount - 1 do
      s := s + ', ' + prefix + AnsiString(IntToStr(I));
    Sender.AddTypeS(AnsiString('TEnum' + IntToStr(aCount)), '(' + s + ')');
    Sender.AddTypeS(AnsiString('TSet' + IntToStr(aCount)), AnsiString('set of TEnum' + IntToStr(aCount)));
  end;

var
  I: Integer;
  c: TPSCompileTimeClass;
  v: TPSVar;
begin
  Result := aName = 'SYSTEM';
  if not Result then
    Exit;

  Sender.AddTypeS('TIntegerArray', 'array of Integer');
  Sender.AddTypeS('TAnsiStringArray', 'array of AnsiString');
  Sender.AddTypeS('TByteSet', 'set of Byte');
  AddSet(6);
  AddSet(14);
  AddSet(23);
  AddSet(31);
  AddSet(38);
  AddSet(64);
  AddSet(96);
  Sender.AddTypeS('TPoint', 'record X, Y: Integer; end;');
  Sender.AddTypeS('TRec3', 'record A, B, C: Byte; end;');
  Sender.AddTypeS('TRec12', 'record A, B, C: Integer; end;');
  Sender.AddTypeS('TRec14', 'record X, Y, Terrain: Word; Rotation, Height: Byte; Obj: Word; B1, B2, B3, B4: Boolean; end;');
  Sender.AddTypeS('TRec16', 'record A, B, C, D: Integer; end;');
  Sender.AddTypeS('TRec23', 'record A, B, C, D, E: Integer; F, G, H: Byte; end;');
  Sender.AddTypeS('TRecUnaligned', 'record A: Byte; B: Integer; end;');
  Sender.AddTypeS('TRecStr', 'record Text: AnsiString; Num: Integer; end;');
  Sender.AddTypeS('TRecFloat', 'record X, Y: Single; end;');
  Sender.AddTypeS('TArray3', 'array [0..2] of Integer');
  Sender.AddTypeS('TRecMixed', 'record A: Integer; S: Single; D: Double; end;');

  c := Sender.AddClassN(nil, API_CLASS);
  for I := Low(API_METHODS) to High(API_METHODS) do
    if not c.RegisterMethod(API_METHODS[I]) then
      raise Exception.Create('Can not register ' + string(API_METHODS[I]));

  v := Sender.AddVariable('Api', Sender.FindType(API_CLASS));
  v.Use;
end;


function ScriptOnExportCheck(Sender: TPSPascalCompiler; Proc: TPSInternalProcedure; const ProcDecl: tbtString): Boolean;
begin
  Result := True;
end;


{ TTestKMPascalScript }
procedure TTestKMPascalScript.SetUp;
begin
  fApi := TTestScriptApi.Create;
  fExec := TPSExec.Create;
end;


procedure TTestKMPascalScript.TearDown;
begin
  FreeAndNil(fExec);
  FreeAndNil(fApi);
end;


// Same steps as TKMScripting.CompileScript and LinkRuntime
procedure TTestKMPascalScript.Load(const aScript: AnsiString);
var
  I: Integer;
  compiler: TPSPascalCompiler;
  classImp: TPSRuntimeClassImporter;
  byteCode, messages: tbtString;
begin
  compiler := TPSPascalCompiler.Create;
  try
    compiler.OnUses := ScriptOnUses;
    compiler.OnExportCheck := ScriptOnExportCheck;
    compiler.AllowNoEnd := True;
    compiler.BooleanShortCircuit := True;
    if not compiler.Compile(aScript) then
    begin
      messages := '';
      for I := 0 to compiler.MsgCount - 1 do
        messages := messages + compiler.Msg[I].MessageToString + #10;
      raise Exception.Create('Script does not compile: ' + string(messages));
    end;
    compiler.GetOutput(byteCode);
  finally
    compiler.Free;
  end;

  classImp := TPSRuntimeClassImporter.Create;
  try
    with classImp.Add(TTestScriptApi) do
    begin
      RegisterMethod(@TTestScriptApi.Log, 'Log');
      RegisterMethod(@TTestScriptApi.SumMany, 'SumMany');
      RegisterMethod(@TTestScriptApi.SumSingles, 'SumSingles');
      RegisterMethod(@TTestScriptApi.SumMixed, 'SumMixed');
      RegisterMethod(@TTestScriptApi.Power, 'Power');
      RegisterMethod(@TTestScriptApi.ExtendedMixed, 'ExtendedMixed');
      RegisterMethod(@TTestScriptApi.AddCurrency, 'AddCurrency');
      RegisterMethod(@TTestScriptApi.Join, 'Join');
      RegisterMethod(@TTestScriptApi.Format, 'Format');
      RegisterMethod(@TTestScriptApi.SumOpenArray, 'SumOpenArray');
      RegisterMethod(@TTestScriptApi.ArrayRemoveIndexI, 'ArrayRemoveIndexI');
      RegisterMethod(@TTestScriptApi.ArrayRemoveIndexS, 'ArrayRemoveIndexS');
      RegisterMethod(@TTestScriptApi.MapTilesArraySetS, 'MapTilesArraySetS');
      RegisterMethod(@TTestScriptApi.MapTilesArraySet, 'MapTilesArraySet');
      RegisterMethod(@TTestScriptApi.ArrayAppend, 'ArrayAppend');
      RegisterMethod(@TTestScriptApi.SetCount6, 'SetCount6');
      RegisterMethod(@TTestScriptApi.SetCount14, 'SetCount14');
      RegisterMethod(@TTestScriptApi.SetCount23, 'SetCount23');
      RegisterMethod(@TTestScriptApi.SetCount31, 'SetCount31');
      RegisterMethod(@TTestScriptApi.SetCount38, 'SetCount38');
      RegisterMethod(@TTestScriptApi.SetCount64, 'SetCount64');
      {$IFNDEF CPUAARCH64}
      RegisterMethod(@TTestScriptApi.SetCount96, 'SetCount96');
      {$ENDIF}
      RegisterMethod(@TTestScriptApi.SetCount256, 'SetCount256');
      RegisterMethod(@TTestScriptApi.SetGet6, 'SetGet6');
      RegisterMethod(@TTestScriptApi.SetGet23, 'SetGet23');
      RegisterMethod(@TTestScriptApi.SetGet31, 'SetGet31');
      RegisterMethod(@TTestScriptApi.SetGet38, 'SetGet38');
      RegisterMethod(@TTestScriptApi.SetGet256, 'SetGet256');
      RegisterMethod(@TTestScriptApi.PointGet, 'PointGet');
      RegisterMethod(@TTestScriptApi.Rec12Get, 'Rec12Get');
      RegisterMethod(@TTestScriptApi.Rec16Get, 'Rec16Get');
      RegisterMethod(@TTestScriptApi.Rec23Get, 'Rec23Get');
      RegisterMethod(@TTestScriptApi.RecStrGet, 'RecStrGet');
      RegisterMethod(@TTestScriptApi.RecordsLog, 'RecordsLog');
      RegisterMethod(@TTestScriptApi.RecordsBigLog, 'RecordsBigLog');
      {$IFNDEF CPUAARCH64}
      RegisterMethod(@TTestScriptApi.RecordsFloatLog, 'RecordsFloatLog');
      {$ENDIF}
      RegisterMethod(@TTestScriptApi.Rec23Change, 'Rec23Change');
      RegisterMethod(@TTestScriptApi.CallNested, 'CallNested');
      RegisterMethod(@TTestScriptApi.CallNestedSafe, 'CallNestedSafe');
      RegisterMethod(@TTestScriptApi.Split, 'Split');
      RegisterMethod(@TTestScriptApi.SplitText, 'SplitText');
      RegisterMethod(@TTestScriptApi.SplitRec, 'SplitRec');
      RegisterMethod(@TTestScriptApi.SplitSame, 'SplitSame');
      RegisterMethod(@TTestScriptApi.SplitOpenArray, 'SplitOpenArray');
      RegisterMethod(@TTestScriptApi.SplitFormat, 'SplitFormat');
      RegisterMethod(@TTestScriptApi.SplitFail, 'SplitFail');
    end;
    RegisterClassLibraryRuntime(fExec, classImp);

    Check(fExec.LoadData(byteCode), 'Can not load the script');
    SetVariantToClass(fExec.GetVarNo(fExec.GetVar('API')), fApi);
  finally
    classImp.Free;
  end;
end;


// Same as TKMScriptEvents.LinkEventsAndCommands
function TTestKMPascalScript.Handler(const aName: AnsiString): TMethod;
begin
  Result := fExec.GetProcAsMethodN(aName);
  Check(Result.Code <> nil, 'No handler ' + string(aName));
end;


// Run script code without calling it through a method pointer, so tests of calls into the game don't depend on it
procedure TTestKMPascalScript.RunScript(const aBody: AnsiString; const aVars: AnsiString = '');
begin
  Load('procedure Test; ' + aVars + ' begin ' + aBody + ' end; begin end.');
  fExec.RunProcPN([], 'Test');
  Check(fExec.ExceptionCode = erNoError, string(PSErrorToString(fExec.ExceptionCode, fExec.ExceptionString)));
end;


procedure TTestKMPascalScript.CheckLog(const aExpected: AnsiString);
begin
  CheckEqualsString(string(aExpected), string(fApi.fLog));
  fApi.fLog := '';
end;


procedure TTestKMPascalScript.TestEventIntegers;
type
  TProc = procedure of object;
  TProc1I = procedure(aIndex: Integer) of object;
  TProc5I = procedure(aIndex, aParam1, aParam2, aParam3, aParam4: Integer) of object;
begin
  Load('var Ticks: Integer;' +
       'procedure OnTick; begin Ticks := Ticks + 1; Api.Log(''tick'' + IntToStr(Ticks)); end;' +
       'procedure OnHouseBuilt(aHouse: Integer); begin Api.Log(IntToStr(aHouse)); end;' +
       'procedure OnUnitAfterDied(A, B, C, D, E: Integer); begin ' +
       '  Api.Log(IntToStr(A) + '' '' + IntToStr(B) + '' '' + IntToStr(C) + '' '' + IntToStr(D) + '' '' + IntToStr(E)); end;' +
       'begin end.');
  fHandler := Handler('OnTick');
  TProc(fHandler);
  fHandler := Handler('OnTick');
  TProc(fHandler);
  CheckLog('tick1;tick2;');
  fHandler := Handler('OnHouseBuilt');
  TProc1I(fHandler)(-123456);
  CheckLog('-123456;');
  fHandler := Handler('OnUnitAfterDied');
  TProc5I(fHandler)(1, -2, 3, MaxInt, 5);
  CheckLog('1 -2 3 2147483647 5;');
end;


// More parameters than registers
procedure TTestKMPascalScript.TestEventManyIntegers;
type
  TProc11 = procedure(A, B, C, D, E, F, G: Integer; H: Byte; I: Int64; J: AnsiString; K: Integer) of object;
begin
  Load('procedure Test(A, B, C, D, E, F, G: Integer; H: Byte; I: Int64; J: AnsiString; K: Integer); begin ' +
       '  Api.Log(IntToStr(A) + '' '' + IntToStr(B) + '' '' + IntToStr(C) + '' '' + IntToStr(D) + '' '' + IntToStr(E) + '' '' +' +
       '          IntToStr(F) + '' '' + IntToStr(G) + '' '' + IntToStr(H) + '' '' + IntToStr(I) + '' '' + J + '' '' + IntToStr(K)); end;' +
       'begin end.');
  fHandler := Handler('Test');
  TProc11(fHandler)(1, 2, 3, 4, 5, -6, 7, 255, -123456789012, 'ten', 11);
  CheckLog('1 2 3 4 5 -6 7 255 -123456789012 ten 11;');
end;


procedure TTestKMPascalScript.TestEventSmallIntegers;
type
  TProc = procedure(A: Boolean; B: Byte; C: ShortInt; D: Word; E: SmallInt; F: Cardinal) of object;
begin
  Load('procedure Test(A: Boolean; B: Byte; C: ShortInt; D: Word; E: SmallInt; F: Cardinal); begin ' +
       '  if A then Api.Log(''true'');' +
       '  Api.Log(IntToStr(B) + '' '' + IntToStr(C) + '' '' + IntToStr(D) + '' '' + IntToStr(E) + '' '' + IntToStr(F)); end;' +
       'begin end.');
  fHandler := Handler('Test');
  TProc(fHandler)(True, 200, -3, 40000, -5, 4000000000);
  CheckLog('true;200 -3 40000 -5 4000000000;');
end;


procedure TTestKMPascalScript.TestEventFloats;
type
  TProc1S = procedure(aSpeed: Single) of object;
  TProcMixed = procedure(A: Integer; B: Single; C: Double; D: AnsiString; E: Single) of object;
  TProc10S = procedure(A, B, C, D, E, F, G, H, I: Single; J: Double) of object;
begin
  Load('procedure OnGameSpeedChanged(aSpeed: Single); begin Api.Log(IntToStr(Round(aSpeed * 4))); end;' +
       'procedure Mixed(A: Integer; B: Single; C: Double; D: AnsiString; E: Single); begin ' +
       '  Api.Log(IntToStr(A) + '' '' + IntToStr(Round(B * 4)) + '' '' + IntToStr(Round(C * 4)) + '' '' + D + '' '' + IntToStr(Round(E * 4))); end;' +
       'procedure Many(A, B, C, D, E, F, G, H, I: Single; J: Double); begin ' +
       '  Api.Log(IntToStr(Round(A + 2*B + 3*C + 4*D + 5*E + 6*F + 7*G + 8*H)) + '' '' + IntToStr(Round(I * 4)) + '' '' + IntToStr(Round(J * 4))); end;' +
       'begin end.');
  fHandler := Handler('OnGameSpeedChanged');
  TProc1S(fHandler)(2.75);
  CheckLog('11;');
  fHandler := Handler('Mixed');
  TProcMixed(fHandler)(5, 1.25, -2.5, 'text', 0.75);
  CheckLog('5 5 -10 text 3;');
  fHandler := Handler('Many');
  TProc10S(fHandler)(1, 2, 3, 4, 5, 6, 7, 8, 9.25, 10.5);
  CheckLog('204 37 42;');
end;


procedure TTestKMPascalScript.TestEventExtended;
type
  TProc = procedure(A: Integer; B: Extended; C: Single; D: Extended; E: Integer) of object;
begin
  Load('procedure Test(A: Integer; B: Extended; C: Single; D: Extended; E: Integer); begin ' +
       '  Api.Log(IntToStr(A) + '' '' + IntToStr(Round(B * 4)) + '' '' + IntToStr(Round(C * 4)) + '' '' + IntToStr(Round(D * 4)) + '' '' + IntToStr(E)); end;' +
       'begin end.');
  fHandler := Handler('Test');
  TProc(fHandler)(1, 1.5, 2.25, -3.75, 5);
  CheckLog('1 6 9 -15 5;');
end;


procedure TTestKMPascalScript.TestEventStrings;
type
  TProc = procedure(A: AnsiString; B: UnicodeString; C: AnsiString) of object;
var
  s: AnsiString;
begin
  Load('procedure Test(A: AnsiString; B: UnicodeString; C: AnsiString); begin Api.Log(A + ''|'' + B + ''|'' + C); A := A + ''changed''; end;' +
       'begin end.');
  s := AnsiString('ansi' + IntToStr(1)); // On the heap, with a reference count
  fHandler := Handler('Test');
  TProc(fHandler)(s, 'unicode', '');
  fHandler := Handler('Test');
  TProc(fHandler)(s, 'unicode', s);
  CheckLog('ansi1|unicode|;ansi1|unicode|ansi1;');
  CheckEqualsString('ansi1', string(s));
end;


// Same as TKMConsoleCommand.TryCallProcedure
procedure TTestKMPascalScript.TestEventConsoleCommand;
type
  TProcUUUU = procedure(aIndex: Integer; aP1: AnsiString; aP2: AnsiString; aP3: AnsiString; aP4: AnsiString) of object;
  TProcBISU = procedure(aIndex: Integer; aP1: Boolean; aP2: Integer; aP3: Single; aP4: AnsiString) of object;
begin
  Load('procedure Texts(aHand: Integer; A, B, C, D: AnsiString); begin Api.Log(IntToStr(aHand) + A + B + C + D); end;' +
       'procedure Mixed(aHand: Integer; A: Boolean; B: Integer; C: Single; D: AnsiString); begin ' +
       '  if A then Api.Log(IntToStr(aHand) + '' '' + IntToStr(B) + '' '' + IntToStr(Round(C * 4)) + '' '' + D); end;' +
       'begin end.');
  fHandler := Handler('Texts');
  TProcUUUU(fHandler)(1, 'a', 'b', 'c', 'd');
  CheckLog('1abcd;');
  fHandler := Handler('Mixed');
  TProcBISU(fHandler)(2, True, 3, 4.5, 'five');
  CheckLog('2 3 18 five;');
end;


// Same as TKMScriptEvents.ProcGroupBeforeOrderSplit
procedure TTestKMPascalScript.TestEventVarParams;
type
  TProc = procedure(aGroup: Integer; var aNewType: Byte; var aNewCnt: Integer; var aMixed: Boolean) of object;
  TProcManaged = procedure(var aText: AnsiString; var aArray: TTestIntegerArray; var aRec: TTestRec23; var aFloat: Single) of object;
var
  newType: Byte;
  newCnt: Integer;
  mixed: Boolean;
  s: AnsiString;
  arr: TTestIntegerArray;
  rec: TTestRec23;
  f: Single;
begin
  Load('procedure OnGroupBeforeOrderSplit(aGroup: Integer; var aNewType: TEnum38; var aNewCnt: Integer; var aMixed: Boolean); begin ' +
       '  Api.Log(IntToStr(aGroup) + '' '' + IntToStr(Ord(aNewType)) + '' '' + IntToStr(aNewCnt));' +
       '  aNewType := e38_37; aNewCnt := aNewCnt + 1; aMixed := not aMixed; end;' +
       'procedure Managed(var aText: AnsiString; var aArray: TIntegerArray; var aRec: TRec23; var aFloat: Single); begin ' +
       '  aText := aText + ''2''; SetArrayLength(aArray, 3); aArray[2] := 7; aRec.H := aRec.H + 1; aFloat := aFloat * 2; end;' +
       'begin end.');
  newType := 12;
  newCnt := 9;
  mixed := False;
  fHandler := Handler('OnGroupBeforeOrderSplit');
  TProc(fHandler)(77, newType, newCnt, mixed);
  CheckLog('77 12 9;');
  Check((newType = 37) and (newCnt = 10) and mixed);

  s := 'text';
  SetLength(arr, 1);
  arr[0] := 5;
  FillChar(rec, SizeOf(rec), 0);
  rec.H := 3;
  f := 1.25;
  fHandler := Handler('Managed');
  TProcManaged(fHandler)(s, arr, rec, f);
  CheckEqualsString('text2', string(s));
  Check((Length(arr) = 3) and (arr[0] = 5) and (arr[2] = 7));
  Check((rec.A = 0) and (rec.H = 4));
  Check(f = 2.5);
end;


procedure TTestKMPascalScript.TestEventRecords;
type
  TProc = procedure(A: TTestPoint; B: TTestRec3; C: TTestRec12; D, D2: TTestRec16; E: Integer) of object;
var
  p: TTestPoint;
  r3: TTestRec3;
  r12: TTestRec12;
  r16: TTestRec16;
begin
  Load('procedure Test(A: TPoint; B: TRec3; C: TRec12; D, D2: TRec16; E: Integer); begin Api.RecordsLog(A, B, C, D, D2, E); D.A := 0; end; begin end.');
  p.X := 1; p.Y := -2;
  r3.A := 3; r3.B := 4; r3.C := 255;
  r12.A := 6; r12.B := -7; r12.C := 8;
  r16.A := 9; r16.B := 10; r16.C := 11; r16.D := -12;
  fHandler := Handler('Test');
  TProc(fHandler)(p, r3, r12, r16, r16, 13);
  CheckLog('1 -2;3 4 255;6 -7 8;9 10 11 -12;9 -12;13;');
  Check(r16.A = 9);
end;


procedure TTestKMPascalScript.TestEventRecordsBig;
type
  TProc = procedure(A: TTestRec23; B: TTestRecUnaligned; C: TTestRecStr; D: Integer) of object;
var
  r23: TTestRec23;
  rU: TTestRecUnaligned;
  rS: TTestRecStr;
begin
  Load('procedure Test(A: TRec23; B: TRecUnaligned; C: TRecStr; D: Integer); begin Api.RecordsBigLog(A, B, C, D); A.A := 0; C.Text := ''''; end; begin end.');
  FillChar(r23, SizeOf(r23), 0);
  r23.A := 1; r23.E := 5; r23.H := 8;
  rU.A := 9; rU.B := -10;
  rS.Text := AnsiString('text' + IntToStr(11)); rS.Num := 12;
  fHandler := Handler('Test');
  TProc(fHandler)(r23, rU, rS, 13);
  CheckLog('1 5 8;9 -10;text11 12;13;');
  // The script has its own copy
  Check(r23.A = 1);
  CheckEqualsString('text11', string(rS.Text));
end;


{$IFNDEF CPUAARCH64}
procedure TTestKMPascalScript.TestEventRecordsFloat;
type
  TFunc = function(A: TTestRecFloat; B: TTestRecMixed; C: Single): TTestRecMixed of object;
var
  rF: TTestRecFloat;
  rM: TTestRecMixed;
begin
  Load('function Test(A: TRecFloat; B: TRecMixed; C: Single): TRecMixed; begin Result := Api.RecordsFloatLog(A, B, C); end; begin end.');
  rF.X := 1.25; rF.Y := 2.5;
  rM.A := 3; rM.S := 4.75; rM.D := -5.25;
  fHandler := Handler('Test');
  rM := TFunc(fHandler)(rF, rM, 6.5);
  CheckLog('5 10;3 19 -21;26;');
  Check((rM.A = 4) and (rM.S = 5.75) and (rM.D = -4.25));
end;
{$ENDIF}


procedure TTestKMPascalScript.TestEventArrays;
type
  TProc = procedure(A: Integer; B: TTestIntegerArray; C: TTestAnsiStringArray; D: Integer) of object;
var
  arrI: TTestIntegerArray;
  arrS: TTestAnsiStringArray;
begin
  Load('procedure Test(A: Integer; B: TIntegerArray; C: TAnsiStringArray; D: Integer); begin ' +
       '  Api.Log(IntToStr(A) + '' '' + IntToStr(GetArrayLength(B)) + '' '' + IntToStr(GetArrayLength(C)) + '' '' + IntToStr(D));' +
       '  if GetArrayLength(B) > 0 then Api.Log(IntToStr(B[1]) + '' '' + C[1]); end;' +
       'begin end.');
  fHandler := Handler('Test');
  TProc(fHandler)(1, nil, nil, 4);
  SetLength(arrI, 3);
  arrI[1] := 20;
  SetLength(arrS, 2);
  arrS[1] := AnsiString('text' + IntToStr(2));
  fHandler := Handler('Test');
  TProc(fHandler)(1, arrI, arrS, 4);
  CheckLog('1 0 0 4;1 3 2 4;20 text2;');
  Check((Length(arrI) = 3) and (arrI[1] = 20));
  CheckEqualsString('text2', string(arrS[1]));
end;


procedure TTestKMPascalScript.TestEventSets;
type
  TProc = procedure(A: TTestSet6; B: TTestSet23; C: TTestSet31; D: TTestSet38; E: TTestSet64; F: TTestByteSet; G: Integer) of object;
begin
  Load('procedure Test(A: TSet6; B: TSet23; C: TSet31; D: TSet38; E: TSet64; F: TByteSet; G: Integer); var I: Byte; begin I := 255; ' +
       '  if (e6_5 in A) and not (e6_4 in A) then Api.Log(''A'');' +
       '  if (e23_22 in B) and not (e23_4 in B) then Api.Log(''B'');' +
       '  if (e31_30 in C) and not (e31_4 in C) then Api.Log(''C'');' +
       '  if (e38_37 in D) and not (e38_4 in D) then Api.Log(''D'');' +
       '  if (e64_63 in E) and not (e64_4 in E) then Api.Log(''E'');' +
       '  if (I in F) then Api.Log(''F'');' +
       '  Api.Log(IntToStr(G)); end;' +
       'begin end.');
  fHandler := Handler('Test');
  TProc(fHandler)([1, 5], [1, 22], [1, 30], [1, 37], [1, 63], [1, 255], 7);
  CheckLog('A;B;C;D;E;F;7;');
end;


procedure TTestKMPascalScript.TestEventResults;
type
  TFuncI = function(A: Integer): Integer of object;
  TFuncI64 = function(A: Integer): Int64 of object;
  TFuncB = function(A: Integer): Boolean of object;
  TFuncS = function(A: Integer): Single of object;
  TFuncD = function(A: Integer): Double of object;
  TFuncE = function(A: Integer): Extended of object;
  TFuncC = function(A: Integer; B: Currency): Currency of object;
  TFuncStr = function(A: Integer): AnsiString of object;
  TFuncArr = function(A: Integer): TTestIntegerArray of object;
  TFuncPoint = function(A: Integer): TTestPoint of object;
  TFuncRec12 = function(A: Integer): TTestRec12 of object;
  TFuncRec23 = function(A: Integer): TTestRec23 of object;
  TFuncRecStr = function(A: Integer): TTestRecStr of object;
  TFuncSet6 = function(A: Integer): TTestSet6 of object;
  TFuncSet38 = function(A: Integer): TTestSet38 of object;
  TFuncSet256 = function(A: Integer): TTestByteSet of object;
var
  arr: TTestIntegerArray;
  p: TTestPoint;
  r12: TTestRec12;
  r23: TTestRec23;
  rS: TTestRecStr;
begin
  Load('function GetI(A: Integer): Integer; begin Result := -A; end;' +
       'function GetI64(A: Integer): Int64; begin Result := A; Result := Result * 10000000000; end;' +
       'function GetB(A: Integer): Boolean; begin Result := A = 5; end;' +
       'function GetS(A: Integer): Single; begin Result := A + 0.25; end;' +
       'function GetD(A: Integer): Double; begin Result := A + 0.5; end;' +
       'function GetE(A: Integer): Extended; begin Result := A + 0.75; end;' +
       'function GetC(A: Integer; B: Currency): Currency; begin Result := B; Result := Result + A; end;' +
       'function GetStr(A: Integer): AnsiString; begin Result := ''text'' + IntToStr(A); end;' +
       'function GetArr(A: Integer): TIntegerArray; begin SetArrayLength(Result, 2); Result[1] := A; end;' +
       'function GetPoint(A: Integer): TPoint; begin Result.X := A; Result.Y := -A; end;' +
       'function GetRec12(A: Integer): TRec12; begin Result := Api.Rec12Get(A); end;' +
       'function GetRec23(A: Integer): TRec23; begin Result := Api.Rec23Get(1, A); end;' +
       'function GetRecStr(A: Integer): TRecStr; begin Result := Api.RecStrGet(A); end;' +
       'function GetSet6(A: Integer): TSet6; begin Result := [e6_1, e6_5]; end;' +
       'function GetSet38(A: Integer): TSet38; begin Result := [e38_1, e38_37]; end;' +
       'function GetSet256(A: Integer): TByteSet; begin Result := [1, 255]; end;' +
       'begin end.');
  fHandler := Handler('GetI');
  Check(TFuncI(fHandler)(5) = -5, 'Integer');
  fHandler := Handler('GetI64');
  Check(TFuncI64(fHandler)(5) = 50000000000, 'Int64');
  fHandler := Handler('GetB');
  Check(TFuncB(fHandler)(5), 'Boolean');
  fHandler := Handler('GetB');
  Check(not TFuncB(fHandler)(6), 'Boolean');
  fHandler := Handler('GetS');
  Check(TFuncS(fHandler)(5) = 5.25, 'Single');
  fHandler := Handler('GetD');
  Check(TFuncD(fHandler)(5) = 5.5, 'Double');
  fHandler := Handler('GetE');
  Check(TFuncE(fHandler)(5) = 5.75, 'Extended');
  fHandler := Handler('GetC');
  Check(TFuncC(fHandler)(5, -7.25) = -2.25, 'Currency');
  fHandler := Handler('GetStr');
  CheckEqualsString('text5', string(TFuncStr(fHandler)(5)));
  fHandler := Handler('GetArr');
  arr := TFuncArr(fHandler)(5);
  Check((Length(arr) = 2) and (arr[1] = 5), 'Array');
  fHandler := Handler('GetPoint');
  p := TFuncPoint(fHandler)(5);
  Check((p.X = 5) and (p.Y = -5), 'Record of 8 bytes');
  fHandler := Handler('GetRec12');
  r12 := TFuncRec12(fHandler)(5);
  Check((r12.A = 6) and (r12.B = 7) and (r12.C = 8), 'Record of 12 bytes');
  fHandler := Handler('GetRec23');
  r23 := TFuncRec23(fHandler)(5);
  Check((r23.A = 1) and (r23.E = 5) and (r23.H = 7), 'Record of 23 bytes');
  fHandler := Handler('GetRecStr');
  rS := TFuncRecStr(fHandler)(5);
  CheckEqualsString('text5', string(rS.Text));
  Check(rS.Num = 5, 'Record with a string');
  fHandler := Handler('GetSet6');
  Check(TFuncSet6(fHandler)(5) = [1, 5], 'Set of 1 byte');
  fHandler := Handler('GetSet38');
  Check(TFuncSet38(fHandler)(5) = [1, 37], 'Set of 5 bytes');
  fHandler := Handler('GetSet256');
  Check(TFuncSet256(fHandler)(5) = [1, 255], 'Set of 32 bytes');
end;


// Errors in the script must reach the game (TKMScriptEvents.HandleScriptProcCallError) and later events must still work
procedure TTestKMPascalScript.TestEventException;
type
  TProc = procedure(A: Integer; B: AnsiString) of object;
var
  I: Integer;
  raised: Boolean;
begin
  Load('procedure Test(A: Integer; B: AnsiString); begin Api.Log(IntToStr(10 div A) + B); end; begin end.');
  for I := 1 to 3 do
  begin
    raised := False;
    try
      fHandler := Handler('Test');
      TProc(fHandler)(0, 'text');
    except
      on E: Exception do
        raised := True;
    end;
    Check(raised, 'No exception');
    CheckLog('');
    fHandler := Handler('Test');
    TProc(fHandler)(5, 'text');
    CheckLog('2text;');
  end;
end;


// An event handler calls a game function, which triggers another event
procedure TTestKMPascalScript.TestEventNested;
type
  TProc = procedure(A: Integer; B: AnsiString) of object;
begin
  Load('procedure OnHouseDestroyed(aValue: Integer); begin Api.Log(''inner'' + IntToStr(aValue)); if aValue > 0 then Api.CallNested(aValue - 1); end;' +
       'procedure Outer(A: Integer; B: AnsiString); begin Api.CallNested(A); Api.Log(B + IntToStr(A)); end;' +
       'begin end.');
  fApi.fNested := Handler('OnHouseDestroyed');
  fHandler := Handler('Outer');
  TProc(fHandler)(2, 'outer');
  CheckLog('inner2;inner1;inner0;outer2;');
end;


// An error in the nested event is handled by the game, the script which called the game continues
procedure TTestKMPascalScript.TestEventNestedError;
type
  TProc = procedure(A: Integer; B: AnsiString) of object;
begin
  Load('var G: Integer;' +
       'procedure Divide(aBy: Integer); var s: AnsiString; begin s := ''s''; Api.Log(s + IntToStr(10 div aBy)); end;' +
       'procedure OnHouseDestroyed(aValue: Integer); begin Divide(aValue); end;' +
       'function Add(A, B: Integer): Integer; begin Result := A + B; end;' +
       'procedure Outer(A: Integer; B: AnsiString); var i, x: Integer; s: AnsiString; begin ' +
       '  x := 5; s := B + ''local'';' +
       '  for i := 1 to 3 do begin Api.CallNestedSafe(0); x := Add(x, A); end;' +
       '  Api.CallNestedSafe(5);' +
       '  try Api.CallNestedSafe(0); Api.CallNested(0); Api.Log(''wrong''); except Api.Log(''caught''); end;' +
       '  G := x; Api.Log(B + s + IntToStr(x) + IntToStr(i)); end;' +
       'begin end.');
  fApi.fNested := Handler('OnHouseDestroyed');
  fHandler := Handler('Outer');
  TProc(fHandler)(2, 'outer');
  CheckLog('error;error;error;s2;error;caught;outerouterlocal114;');
  fHandler := Handler('Outer');
  TProc(fHandler)(3, 'outer');
  CheckLog('error;error;error;s2;error;caught;outerouterlocal144;');
end;


// The nested event must not forget about the error of the script which called the game
procedure TTestKMPascalScript.TestEventNestedInFinally;
type
  TProc = procedure(A: Integer) of object;
var
  I: Integer;
  raised: Boolean;
begin
  Load('procedure OnHouseDestroyed(aValue: Integer); begin Api.Log(IntToStr(10 div aValue)); end;' +
       'procedure Caught(A: Integer); begin ' +
       '  try try Api.Log(IntToStr(10 div (A - A))); finally Api.CallNestedSafe(A); end; Api.Log(''wrong''); except Api.Log(''caught''); end;' +
       '  Api.Log(''end''); end;' +
       'procedure NotCaught(A: Integer); begin try Api.Log(IntToStr(10 div (A - A))); finally Api.CallNestedSafe(A); end; Api.Log(''wrong''); end;' +
       'begin end.');
  fApi.fNested := Handler('OnHouseDestroyed');
  fHandler := Handler('Caught');
  TProc(fHandler)(5);
  CheckLog('2;caught;end;');
  fHandler := Handler('Caught');
  TProc(fHandler)(0);
  CheckLog('error;caught;end;');
  for I := 0 to 1 do
  begin
    raised := False;
    try
      fHandler := Handler('NotCaught');
      TProc(fHandler)(I * 5);
    except
      on E: Exception do
        raised := True;
    end;
    Check(raised, 'No exception');
  end;
  CheckLog('error;2;');
end;


{$IFDEF CPUAARCH64}
// Types which HandleScriptMethod can not read must raise an exception, and later events must still work
procedure TTestKMPascalScript.TestEventUnsupported;
type
  TProcRec = procedure(A: Integer; B: TTestRecFloat) of object;
  TProcSet = procedure(A: Integer; B: TTestSet96) of object;
  TProcArr = procedure(A: Integer; B: TTestArray3) of object;
  TProcVar = procedure(var A: TTestRecFloat; var B: TTestSet96; var C: TTestArray3) of object;
  TFuncRec = function(A: Integer): TTestRecFloat of object;
  TFuncMixed = function(A: TTestRecMixed): TTestRecMixed of object;
  TFuncSet = function(A: Integer): TTestSet96 of object;
  TFuncArr = function(A: Integer): TTestArray3 of object;
var
  I: Integer;
  raised: Boolean;
  rF: TTestRecFloat;
  rM: TTestRecMixed;
  s: TTestSet96;
  a: TTestArray3;
begin
  Load('procedure WithRec(A: Integer; B: TRecFloat); begin Api.Log(''wrong''); end;' +
       'procedure WithSet(A: Integer; B: TSet96); begin Api.Log(''wrong''); end;' +
       'procedure WithArray(A: Integer; B: TArray3); begin Api.Log(''wrong''); end;' +
       'function GetRec(A: Integer): TRecFloat; begin Api.Log(''wrong''); end;' +
       'procedure WithVars(var A: TRecFloat; var B: TSet96; var C: TArray3); begin A.X := A.X * 2; B := B + [e96_95]; C[2] := C[2] + 1; end;' +
       'function GetSet(A: Integer): TSet96; begin Api.Log(''wrong''); end;' +
       'function GetArray(A: Integer): TArray3; begin Result[0] := A; Result[1] := A + 1; Result[2] := A + 2; end;' +
       'function Mixed(A: TRecMixed): TRecMixed; begin Result := A; Result.A := Result.A + 1; end;' +
       'begin end.');
  rF.X := 1.5; rF.Y := 2.5;
  s := [1];
  a[0] := 1; a[1] := 2; a[2] := 3;
  for I := 0 to 4 do
  begin
    raised := False;
    try
      case I of
        0: begin fHandler := Handler('WithRec'); TProcRec(fHandler)(1, rF); end;
        1: begin fHandler := Handler('WithSet'); TProcSet(fHandler)(1, s); end;
        2: begin fHandler := Handler('WithArray'); TProcArr(fHandler)(1, a); end;
        3: begin fHandler := Handler('GetRec'); TFuncRec(fHandler)(1); end;
        4: begin fHandler := Handler('GetSet'); TFuncSet(fHandler)(1); end;
      end;
    except
      on E: Exception do
        raised := True;
    end;
    Check(raised, 'No exception ' + IntToStr(I));
  end;
  CheckLog('');

  // By reference is fine, and so are arrays as a result and records with different floating point fields
  fHandler := Handler('WithVars');
  TProcVar(fHandler)(rF, s, a);
  Check((rF.X = 3) and (rF.Y = 2.5) and (s = [1, 95]) and (a[2] = 4));
  fHandler := Handler('GetArray');
  a := TFuncArr(fHandler)(5);
  Check((a[0] = 5) and (a[1] = 6) and (a[2] = 7), 'Array result');
  rM.A := 3; rM.S := 4.75; rM.D := -5.25;
  fHandler := Handler('Mixed');
  rM := TFuncMixed(fHandler)(rM);
  Check((rM.A = 4) and (rM.S = 4.75) and (rM.D = -5.25));
end;
{$ENDIF}


procedure TTestKMPascalScript.TestCallNumbers;
begin
  RunScript('Api.Log(IntToStr(Api.SumMany(1, 2, 3, 4, 5, 6, 7, 8, 9)));' +
      'Api.Log(IntToStr(Round(Api.SumSingles(1, 2, 3, 4, 5, 6, 7, 8, 9.5, 10.5))));' +
      'Api.Log(IntToStr(Round(Api.SumMixed(1, 2.5, 3, 4.5, -5, True, -7))));');
  // 385 + 0.5*9 + 0.5*10 = 394.5, 1 + 5 + 9 + 18 - 25 + 6 - 49 = -35
  CheckLog('285;394;-35;');
end;


procedure TTestKMPascalScript.TestCallExtended;
begin
  RunScript('Api.Log(IntToStr(Round(Api.Power(2, 10))));' +
      'Api.Log(IntToStr(Round(Api.ExtendedMixed(1, 2.5, 3, 4.5, 5))));' +
      'x := 0; for i := 1 to 20 do x := x + Api.Power(2, i); Api.Log(IntToStr(Round(x)));', // The x87 stack has 8 registers
      'var i: Integer; x: Extended;');
  CheckLog('1024;58;2097150;');
end;


procedure TTestKMPascalScript.TestCallCurrency;
begin
  RunScript('a := 2.25; b := -10.5; a := Api.AddCurrency(1, a, b); Api.Log(IntToStr(Round(a * 4)));',
            'var a, b: Currency;');
  CheckLog('-71;');
end;


procedure TTestKMPascalScript.TestCallStrings;
begin
  RunScript('Api.Log(Api.Join(''left'', 5, ''right''));' +
      'Api.Log(Api.Format(''%s %d'', [''text'', 7]));');
  CheckLog('left5right;text 7;');
end;


procedure TTestKMPascalScript.TestCallArrays;
begin
  RunScript('SetArrayLength(a, 3); a[0] := 10; a[1] := 20; a[2] := 30;' +
      'b := Api.ArrayRemoveIndexI(1, a);' +
      'Api.Log(IntToStr(GetArrayLength(b)) + '' '' + IntToStr(b[0]) + '' '' + IntToStr(b[1]) + '' '' + IntToStr(GetArrayLength(a)) + '' '' + IntToStr(a[1]));' +
      'SetArrayLength(s, 3); s[0] := ''x''; s[1] := ''y''; s[2] := ''z'';' +
      's := Api.ArrayRemoveIndexS(0, s);' +
      'if Api.MapTilesArraySetS(s, True, False) then Api.Log(''ok'');' +
      'Api.ArrayAppend(a, 40);' +
      'Api.Log(IntToStr(Api.SumOpenArray(a, 2)) + '' '' + IntToStr(Api.SumOpenArray([1, 2, 3], 3)));' +
      'SetArrayLength(t, 2); t[1].X := 1; t[1].Height := 2; t[1].B4 := True;' +
      'if Api.MapTilesArraySet(t, True, False) then Api.Log(''ok'');',
      'var a, b: TIntegerArray; s: TAnsiStringArray; t: array of TRec14;');
  CheckLog('2 10 30 3 20;y;z;ok;200 18;0 0 0;1 2 1;ok;');
end;


procedure TTestKMPascalScript.TestCallSets;
begin
  RunScript('Api.Log(IntToStr(Api.SetCount6(1, 2, 3, [e6_1, e6_5])));' +
      'Api.Log(IntToStr(Api.SetCount14(1, 2, 3, [e14_1, e14_13])));' +
      'Api.Log(IntToStr(Api.SetCount23(1, 2, 3, [e23_1, e23_22])));' +
      'Api.Log(IntToStr(Api.SetCount31(1, 2, 3, [e31_1, e31_30])));' +
      'Api.Log(IntToStr(Api.SetCount38(1, 2, 3, [e38_1, e38_37])));' +
      'Api.Log(IntToStr(Api.SetCount64(1, 2, 3, [e64_1, e64_63])));' +
      'Api.Log(IntToStr(Api.SetCount256(1, 2, 3, [1, 100, 255])));');
  CheckLog('17006;17014;17023;17031;17038;17064;17356;');
  {$IFNDEF CPUAARCH64}
  RunScript('Api.Log(IntToStr(Api.SetCount96(1, 2, 3, [e96_1, e96_95])));');
  CheckLog('17096;');
  {$ENDIF}
end;


procedure TTestKMPascalScript.TestCallSetResults;
begin
  RunScript('Api.Log(IntToStr(Api.SetCount6(1, 2, 3, Api.SetGet6(5))));' +
      'Api.Log(IntToStr(Api.SetCount23(1, 2, 3, Api.SetGet23(5))));' +
      'Api.Log(IntToStr(Api.SetCount31(1, 2, 3, Api.SetGet31(5))));' +
      'Api.Log(IntToStr(Api.SetCount38(1, 2, 3, Api.SetGet38(5))));' +
      'Api.Log(IntToStr(Api.SetCount256(1, 2, 3, Api.SetGet256(5))));');
  CheckLog('17005;17027;17035;17042;17260;');
end;


procedure TTestKMPascalScript.TestCallRecords;
begin
  RunScript('p.X := 1; p.Y := -2;' +
      'r3.A := 3; r3.B := 4; r3.C := 255;' +
      'r12.A := 6; r12.B := -7; r12.C := 8;' +
      'r16.A := 9; r16.B := 10; r16.C := 11; r16.D := -12;' +
      'Api.RecordsLog(p, r3, r12, r16, r16, 13);',
      'var p: TPoint; r3: TRec3; r12: TRec12; r16: TRec16;');
  CheckLog('1 -2;3 4 255;6 -7 8;9 10 11 -12;9 -12;13;');
  RunScript('r23.A := 1; r23.E := 5; r23.H := 8;' +
      'rU.A := 9; rU.B := -10;' +
      'rS.Text := ''text'' + IntToStr(11); rS.Num := 12;' +
      'Api.RecordsBigLog(r23, rU, rS, 13);' +
      'Api.Log(IntToStr(Api.Rec23Change(100, r23)) + '' '' + IntToStr(r23.A) + '' '' + IntToStr(r23.H));',
      'var r23: TRec23; rU: TRecUnaligned; rS: TRecStr;');
  CheckLog('1 5 8;9 -10;text11 12;13;5 101 9;');
  {$IFNDEF CPUAARCH64}
  RunScript('rF.X := 1.25; rF.Y := 2.5;' +
      'rM.A := 3; rM.S := 4.75; rM.D := -5.25;' +
      'rM := Api.RecordsFloatLog(rF, rM, 6.5);' +
      'Api.Log(IntToStr(rM.A) + '' '' + IntToStr(Round(rM.S * 4)) + '' '' + IntToStr(Round(rM.D * 4)));',
      'var rF: TRecFloat; rM: TRecMixed;');
  CheckLog('5 10;3 19 -21;26;4 23 -17;');
  {$ENDIF}
end;


procedure TTestKMPascalScript.TestCallRecordResults;
begin
  RunScript('p := Api.PointGet(1, -2);' +
      'r12 := Api.Rec12Get(10);' +
      'r16 := Api.Rec16Get(20);' +
      'r23 := Api.Rec23Get(3, 4);' +
      'rS := Api.RecStrGet(5);' +
      'Api.Log(IntToStr(p.X) + '' '' + IntToStr(p.Y));' +
      'Api.Log(IntToStr(r12.A) + '' '' + IntToStr(r12.B) + '' '' + IntToStr(r12.C));' +
      'Api.Log(IntToStr(r16.A) + '' '' + IntToStr(r16.B) + '' '' + IntToStr(r16.C) + '' '' + IntToStr(r16.D));' +
      'Api.Log(IntToStr(r23.A) + '' '' + IntToStr(r23.E) + '' '' + IntToStr(r23.H));' +
      'Api.Log(rS.Text + '' '' + IntToStr(rS.Num));',
      'var p: TPoint; r12: TRec12; r16: TRec16; r23: TRec23; rS: TRecStr;');
  CheckLog('1 -2;11 12 13;21 22 23 24;3 4 7;text5 5;');
end;


// Pascal Script moves the variables to a bigger block of memory when the stack grows. Both ways to do that in a nested event:
// a big local variable and recursion. The stack does not shrink, so it needs a new one every time
procedure TTestKMPascalScript.RunWithGrowingStack(const aBody, aVars: AnsiString);
const
  NESTED: array [0..1] of AnsiString = (
    'procedure OnSplit(aGroup: Integer); var A: array [0..2999] of Integer; begin A[2999] := aGroup; Api.Log(''nested'' + IntToStr(A[2999])); end;',
    'procedure Deeper(aDepth: Integer); var A, B, C, D: Integer; begin if aDepth > 0 then Deeper(aDepth - 1); end;' +
    'procedure OnSplit(aGroup: Integer); begin Deeper(200); Api.Log(''nested'' + IntToStr(aGroup)); end;');
type
  TProc = procedure of object;
var
  I: Integer;
begin
  for I := Low(NESTED) to High(NESTED) do
  begin
    FreeAndNil(fExec);
    fExec := TPSExec.Create;
    Load(NESTED[I] + 'procedure Test; ' + aVars + ' begin ' + aBody + ' end; begin end.');
    fApi.fNested := Handler('OnSplit');
    fHandler := Handler('Test');
    TProc(fHandler);
  end;
end;


procedure TTestKMPascalScript.TestStackGrowsResult;
begin
  RunWithGrowingStack('r := Api.Split(21); Api.Log(IntToStr(r));', 'var r: Integer;');
  CheckLog('nested21;42;nested21;42;');
  RunWithGrowingStack('a[1] := 5; a[1] := Api.Split(a[1]); Api.Log(IntToStr(a[0]) + '' '' + IntToStr(a[1]) + '' '' + IntToStr(a[2]));',
                      'var a: array [0..2] of Integer;');
  CheckLog('nested5;0 10 0;nested5;0 10 0;');
end;


procedure TTestKMPascalScript.TestStackGrowsVarParams;
begin
  RunWithGrowingStack('s := ''text'' + IntToStr(1); r := ''old'' + IntToStr(2); r := Api.SplitText(7, s); Api.Log(s + '' '' + r);',
                      'var s, r: AnsiString;');
  CheckLog('nested7;text1ab text1ab7;nested7;text1ab text1ab7;');

  RunWithGrowingStack('n := 3; r.A := 4; r.H := 5; s[1].Text := ''text'' + IntToStr(1); s[1].Num := 6;' +
      's[0].Text := ''first''; r := Api.SplitRec(8, n, r, s[1], [1, 9, 255]);' +
      'Api.Log(IntToStr(n) + '' '' + IntToStr(r.A) + '' '' + IntToStr(r.E) + '' '' + IntToStr(r.H) + '' '' + s[0].Text + '' '' + s[1].Text + '' '' + IntToStr(s[1].Num));',
      'var n: Integer; r: TRec23; s: array [0..1] of TRecStr;');
  CheckLog('nested8;5 4 265 5 first text1c 7;nested8;5 4 265 5 first text1c 7;');

  RunWithGrowingStack('s := ''text'' + IntToStr(1); s := Api.SplitSame(s, s, 9); Api.Log(s);', 'var s: AnsiString;');
  CheckLog('nested9;text1abc;nested9;text1abc;');
end;


procedure TTestKMPascalScript.TestStackGrowsOpenArrays;
begin
  RunWithGrowingStack('a[0] := 1; a[1] := 2; a[2] := 3; SetArrayLength(d, 2); d[0] := 10; d[1] := 20;' +
      'Api.Log(IntToStr(Api.SplitOpenArray(1, a)));' +
      'Api.Log(IntToStr(Api.SplitOpenArray(2, d)));' +
      'Api.Log(IntToStr(Api.SplitOpenArray(3, [4, 5])));',
      'var a: array [0..2] of Integer; d: TIntegerArray;');
  CheckLog('nested1;12;nested2;60;nested3;18;nested1;12;nested2;60;nested3;18;');
  RunWithGrowingStack('v := 5; s := ''text'' + IntToStr(1); Api.Log(Api.SplitFormat(4, [s, 3, v]));', 'var s: AnsiString; v: Variant;');
  CheckLog('nested4;text1 3 5;nested4;text1 3 5;');
  // The result is one of the parameters
  RunWithGrowingStack('v := 5; s := ''text'' + IntToStr(1); s := Api.SplitFormat(4, [s, 3, v]); Api.Log(s);', 'var s: AnsiString; v: Variant;');
  CheckLog('nested4;text1 3 5;nested4;text1 3 5;');
end;


procedure TTestKMPascalScript.TestStackGrowsException;
begin
  RunWithGrowingStack('s := ''text'' + IntToStr(1); try Api.SplitFail(6, s); Api.Log(''wrong''); except Api.Log(''caught''); end; Api.Log(s);',
                      'var s: AnsiString;');
  CheckLog('nested6;caught;text1ab;nested6;caught;text1ab;');
end;


initialization
  // Register any test cases with the test runner
  RegisterTest(TTestKMPascalScript.Suite);
end.
