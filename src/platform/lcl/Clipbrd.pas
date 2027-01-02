unit Clipbrd;
{$I KaM_Remake.inc}
// Stand-in for the LCL unit in the SDL2 build, see README.md
interface
uses
  Classes;

type
  TClipboard = class
  private
    // SDL2 can exchange only text with other apps, so custom formats live within the game
    fFormat: Word;
    fData: TMemoryStream;
    function GetAsText: UnicodeString;
    procedure SetAsText(const aValue: UnicodeString);
  public
    constructor Create;
    destructor Destroy; override;

    property AsText: UnicodeString read GetAsText write SetAsText;

    function HasFormat(aFormat: Word): Boolean;
    function SetFormat(aFormat: Word; aStream: TStream): Boolean;
    function GetFormat(aFormat: Word; aStream: TStream): Boolean;
  end;

  function Clipboard: TClipboard;


implementation
uses
  SysUtils,
  SDL2;

var
  fClipboard: TClipboard;


function Clipboard: TClipboard;
begin
  if fClipboard = nil then
    fClipboard := TClipboard.Create;

  Result := fClipboard;
end;


{ TClipboard }
constructor TClipboard.Create;
begin
  inherited;

  fData := TMemoryStream.Create;
end;


destructor TClipboard.Destroy;
begin
  fData.Free;

  inherited;
end;


function TClipboard.GetAsText: UnicodeString;
var
  text: PAnsiChar;
begin
  text := SDL_GetClipboardText;
  if text = nil then Exit('');

  Result := UTF8Decode(RawByteString(text));
  SDL_free(text);
end;


procedure TClipboard.SetAsText(const aValue: UnicodeString);
begin
  fData.Clear;
  SDL_SetClipboardText(PAnsiChar(UTF8Encode(aValue)));
end;


function TClipboard.HasFormat(aFormat: Word): Boolean;
begin
  Result := (fData.Size > 0) and (fFormat = aFormat);
end;


function TClipboard.SetFormat(aFormat: Word; aStream: TStream): Boolean;
begin
  fFormat := aFormat;
  fData.Clear;
  fData.CopyFrom(aStream, 0); // 0 means the whole stream
  Result := True;
end;


function TClipboard.GetFormat(aFormat: Word; aStream: TStream): Boolean;
begin
  Result := HasFormat(aFormat);
  if Result then
    aStream.CopyFrom(fData, 0);
end;


finalization
  FreeAndNil(fClipboard);

end.
