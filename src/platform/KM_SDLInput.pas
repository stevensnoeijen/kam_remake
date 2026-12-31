unit KM_SDLInput;
{$I KaM_Remake.inc}
// Forwards SDL2 keyboard, mouse and text events to the game, as TFormMain does in the LCL build
interface
uses
  SDL2;

type
  // HandleEvent fits TKMSDLApplication.OnInput
  TKMSDLInput = class
  private
    procedure HandleKey(const aEvent: TSDL_KeyboardEvent);
    procedure HandleMouseButton(const aEvent: TSDL_MouseButtonEvent);
    procedure HandleMouseMove(const aEvent: TSDL_MouseMotionEvent);
    procedure HandleMouseWheel(const aEvent: TSDL_MouseWheelEvent);
    procedure HandleTextInput(const aEvent: TSDL_TextInputEvent);
  public
    constructor Create;

    procedure HandleEvent(const aEvent: TSDL_Event);
  end;


implementation
uses
  Classes,
  Controls, LCLType,
  KM_GameApp, KM_SDLKeys;


// Modifier keys, as they are passed along with the key events
function ModShiftState(aMod: Word): TShiftState;
begin
  Result := [];
  if aMod and KMOD_SHIFT <> 0 then Include(Result, ssShift);
  if aMod and KMOD_CTRL <> 0  then Include(Result, ssCtrl);
  if aMod and KMOD_ALT <> 0   then Include(Result, ssAlt);
end;


// Mouse events carry the held mouse buttons in the shift state as well
function MouseShiftState(aButtons: Cardinal): TShiftState;
begin
  Result := ModShiftState(Word(SDL_GetModState));
  if aButtons and SDL_BUTTON_LMASK <> 0 then Include(Result, ssLeft);
  if aButtons and SDL_BUTTON_RMASK <> 0 then Include(Result, ssRight);
  if aButtons and SDL_BUTTON_MMASK <> 0 then Include(Result, ssMiddle);
end;


{ TKMSDLInput }
constructor TKMSDLInput.Create;
begin
  inherited;

  // Text fields get their characters from SDL_TEXTINPUT, which follows the keyboard layout. It is kept always on,
  // which has no side effects on desktop. Platforms with an on-screen keyboard will need to start and stop it
  SDL_StartTextInput;
end;


procedure TKMSDLInput.HandleEvent(const aEvent: TSDL_Event);
begin
  if gGameApp = nil then Exit;

  // Game could get destroyed while handling an event, so there must be nothing more to do with it afterwards
  case aEvent.type_ of
    SDL_KEYDOWN,
    SDL_KEYUP:           HandleKey(aEvent.key);
    SDL_TEXTINPUT:       HandleTextInput(aEvent.text);
    SDL_MOUSEMOTION:     HandleMouseMove(aEvent.motion);
    SDL_MOUSEBUTTONDOWN,
    SDL_MOUSEBUTTONUP:   HandleMouseButton(aEvent.button);
    SDL_MOUSEWHEEL:      HandleMouseWheel(aEvent.wheel);
  end;
end;


procedure TKMSDLInput.HandleKey(const aEvent: TSDL_KeyboardEvent);
var
  key: Word;
begin
  key := SDLKeyToVK(aEvent.keysym.sym, aEvent.keysym.scancode, aEvent.keysym.mod_);
  if key = 0 then Exit;

  if aEvent.type_ = SDL_KEYDOWN then
    gGameApp.KeyDown(key, ModShiftState(aEvent.keysym.mod_), aEvent.repeat_ = 0)
  else
    gGameApp.KeyUp(key, ModShiftState(aEvent.keysym.mod_));
end;


procedure TKMSDLInput.HandleTextInput(const aEvent: TSDL_TextInputEvent);
var
  I: Integer;
  text: UnicodeString;
  modState: Word;
begin
  // Left Alt is used for hotkeys and does not type anything. AltGr does, and may come along with Ctrl
  modState := Word(SDL_GetModState);
  if (modState and KMOD_LALT <> 0) and (modState and KMOD_CTRL = 0) then Exit;

  text := UTF8Decode(RawByteString(PAnsiChar(@aEvent.text[0])));

  for I := 1 to Length(text) do
    if gGameApp <> nil then
      gGameApp.KeyPress(text[I]);
end;


procedure TKMSDLInput.HandleMouseButton(const aEvent: TSDL_MouseButtonEvent);
var
  button: TMouseButton;
  buttonShift: TShiftStateEnum;
  shift: TShiftState;
  isDown: Boolean;
begin
  shift := MouseShiftState(SDL_GetMouseState(nil, nil));
  isDown := aEvent.type_ = SDL_MOUSEBUTTONDOWN;

  // Side buttons are keys for the game. As in the Windows form (WM_APPCOMMAND), only their release is passed on,
  // with X2 (forward) being VK_XBUTTON1 and X1 (back) VK_XBUTTON2
  if (aEvent.button = SDL_BUTTON_X1) or (aEvent.button = SDL_BUTTON_X2) then
  begin
    if not isDown then
    begin
      if aEvent.button = SDL_BUTTON_X2 then
        gGameApp.KeyUp(VK_XBUTTON1, shift)
      else
        gGameApp.KeyUp(VK_XBUTTON2, shift);
    end;
    Exit;
  end;

  case aEvent.button of
    SDL_BUTTON_LEFT:   begin button := mbLeft;   buttonShift := ssLeft;   end;
    SDL_BUTTON_RIGHT:  begin button := mbRight;  buttonShift := ssRight;  end;
    SDL_BUTTON_MIDDLE: begin button := mbMiddle; buttonShift := ssMiddle; end;
  else
    Exit;
  end;

  // Button of this event counts as held, on release as well
  Include(shift, buttonShift);

  // Middle mouse button is handled as a key, so it can be bound to a function
  if button = mbMiddle then
  begin
    if isDown then
      gGameApp.KeyDown(VK_MBUTTON, shift, True)
    else
      gGameApp.KeyUp(VK_MBUTTON, shift);
  end
  else
  if isDown then
    gGameApp.MouseDown(button, shift, aEvent.x, aEvent.y)
  else
    gGameApp.MouseUp(button, shift, aEvent.x, aEvent.y);
end;


procedure TKMSDLInput.HandleMouseMove(const aEvent: TSDL_MouseMotionEvent);
begin
  gGameApp.MouseMove(MouseShiftState(aEvent.state), aEvent.x, aEvent.y);
end;


procedure TKMSDLInput.HandleMouseWheel(const aEvent: TSDL_MouseWheelEvent);
var
  x, y: LongInt;
  buttons: Cardinal;
  handled: Boolean;
begin
  if aEvent.y = 0 then Exit; // Horizontal scrolling

  // Position in the event needs SDL 2.26
  buttons := SDL_GetMouseState(@x, @y);

  // SDL counts in steps, positive is away from the user, same as the LCL after dividing by WHEEL_DELTA.
  // "Natural scrolling" of the OS (direction = FLIPPED) is respected, same as in the other builds
  handled := False;
  gGameApp.MouseWheel(MouseShiftState(buttons), aEvent.y, x, y, handled);
end;


end.
