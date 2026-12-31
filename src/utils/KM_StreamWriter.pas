unit KM_StreamWriter;
{$I KaM_Remake.inc}
// Minimal stand-in for Delphi's TStreamWriter, which FPC 3.2.x does not have.
// Writes UTF-8 without BOM. Only used by FPC builds.
interface
uses
  Classes, SysUtils;


type
  TStreamWriter = class
  private
    fStream: TFileStream;
  public
    constructor Create(const aFilename: string);
    destructor Destroy; override;

    procedure Write(const aText: string);
    procedure WriteLine(const aText: string = '');
  end;


implementation


constructor TStreamWriter.Create(const aFilename: string);
begin
  inherited Create;

  fStream := TFileStream.Create(aFilename, fmCreate);
end;


destructor TStreamWriter.Destroy;
begin
  fStream.Free;

  inherited;
end;


procedure TStreamWriter.Write(const aText: string);
var
  s: UTF8String;
begin
  s := UTF8String(aText);
  if s <> '' then
    fStream.WriteBuffer(s[1], Length(s));
end;


procedure TStreamWriter.WriteLine(const aText: string = '');
begin
  Write(aText + sLineBreak);
end;


end.
