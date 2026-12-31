unit LCLIntf;
{$I KaM_Remake.inc}
// Stand-in for the LCL unit in the SDL2 build, see README.md
interface
uses
  Types;

  function RGB(R, G, B: Byte): Cardinal;

  // Negative when the key is down, same as in WinAPI
  // Knows only modifiers and mouse buttons so far, the rest needs the VK <-> SDL mapping from the input handling
  function GetKeyState(aKey: Integer): SmallInt;

  function GetDoubleClickTime: Integer;

  function GetCursorPos(var aPoint: TPoint): Boolean;
  function SetCursorPos(X, Y: Integer): Boolean;

  function OpenURL(const aURL: string): Boolean;
  function OpenDocument(const aPath: string): Boolean;


implementation
uses
  SysUtils,
  LCLType, SDL2;


function RGB(R, G, B: Byte): Cardinal;
begin
  Result := R or (G shl 8) or (B shl 16);
end;


function GetKeyState(aKey: Integer): SmallInt;

  function IsModDown(aMask: Integer): Boolean;
  begin
    Result := Integer(SDL_GetModState) and aMask <> 0;
  end;

  function IsMouseDown(aButton: Integer): Boolean;
  begin
    Result := SDL_GetGlobalMouseState(nil, nil) and SDL_Button(aButton) <> 0;
  end;

var
  isDown: Boolean;
begin
  case aKey of
    VK_SHIFT:   isDown := IsModDown(KMOD_SHIFT);
    VK_CONTROL: isDown := IsModDown(KMOD_CTRL);
    VK_MENU:    isDown := IsModDown(KMOD_ALT);
    VK_LBUTTON: isDown := IsMouseDown(SDL_BUTTON_LEFT);
    VK_RBUTTON: isDown := IsMouseDown(SDL_BUTTON_RIGHT);
    VK_MBUTTON: isDown := IsMouseDown(SDL_BUTTON_MIDDLE);
  else
    isDown := False;
  end;

  if isDown then
    Result := Low(SmallInt)
  else
    Result := 0;
end;


function GetDoubleClickTime: Integer;
begin
  Result := 500; // Default in SDL2 and Windows, in ms
end;


function GetCursorPos(var aPoint: TPoint): Boolean;
begin
  SDL_GetGlobalMouseState(@aPoint.X, @aPoint.Y);
  Result := True;
end;


function SetCursorPos(X, Y: Integer): Boolean;
begin
  Result := SDL_WarpMouseGlobal(X, Y) = 0;
end;


function OpenURL(const aURL: string): Boolean;
begin
  Result := SDL_OpenURL(PAnsiChar(UTF8String(aURL))) = 0;
end;


function OpenDocument(const aPath: string): Boolean;
begin
  Result := OpenURL('file://' + ExpandFileName(aPath));
end;


end.
