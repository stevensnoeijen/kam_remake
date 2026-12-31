unit KM_SDLKeys;
{$I KaM_Remake.inc}
// SDL2 keys translated into the Windows virtual key codes (VK_*), which are what the game and its keymap use
interface
uses
  SDL2;

  // 0 for a key that has no VK_* code
  function SDLKeyToVK(aKey: TSDL_KeyCode; aScancode: TSDL_ScanCode; aMod: Word): Word;
  function SDLIsVKDown(aVK: Integer): Boolean;


implementation
uses
  LCLType;

const
  // Missing in LCLType
  VK_OEM_SEMICOLON = 186;
  VK_OEM_PLUS_     = 187; // '=' on US keyboards
  VK_OEM_COMMA_    = 188;
  VK_OEM_MINUS_    = 189;
  VK_OEM_PERIOD_   = 190;
  VK_OEM_SLASH     = 191;
  VK_OEM_GRAVE     = 192;
  VK_OEM_LBRACKET  = 219;
  VK_OEM_BACKSLASH = 220;
  VK_OEM_RBRACKET  = 221;
  VK_OEM_QUOTE     = 222;
  VK_OEM_LESS      = 226; // Extra key of the ISO keyboards


// Numeric keypad types digits with NumLock on, and navigates with it off, same as in Windows
function KeypadToVK(aScancode: TSDL_ScanCode; aNumLock: Boolean): Word;
const
  // From SDL_SCANCODE_KP_1 to SDL_SCANCODE_KP_PERIOD
  NUM: array [0..10] of Word = (VK_NUMPAD1, VK_NUMPAD2, VK_NUMPAD3, VK_NUMPAD4, VK_NUMPAD5, VK_NUMPAD6,
                                VK_NUMPAD7, VK_NUMPAD8, VK_NUMPAD9, VK_NUMPAD0, VK_DECIMAL);
  NAV: array [0..10] of Word = (VK_END, VK_DOWN, VK_NEXT, VK_LEFT, VK_CLEAR, VK_RIGHT,
                                VK_HOME, VK_UP, VK_PRIOR, VK_INSERT, VK_DELETE);
begin
  if aNumLock then
    Result := NUM[aScancode - SDL_SCANCODE_KP_1]
  else
    Result := NAV[aScancode - SDL_SCANCODE_KP_1];
end;


// Keys that are the same on any keyboard layout, or do not depend on it
function SpecialKeyToVK(aKey: TSDL_KeyCode): Word;
begin
  case aKey of
    SDLK_BACKSPACE:    Result := VK_BACK;
    SDLK_TAB:          Result := VK_TAB;
    SDLK_CLEAR:        Result := VK_CLEAR;
    SDLK_RETURN,
    SDLK_KP_ENTER:     Result := VK_RETURN;
    SDLK_LSHIFT,
    SDLK_RSHIFT:       Result := VK_SHIFT;
    SDLK_LCTRL,
    SDLK_RCTRL:        Result := VK_CONTROL;
    SDLK_LALT,
    SDLK_RALT,
    SDLK_MODE:         Result := VK_MENU;
    SDLK_PAUSE:        Result := VK_PAUSE;
    SDLK_CAPSLOCK:     Result := VK_CAPITAL;
    SDLK_ESCAPE:       Result := VK_ESCAPE;
    SDLK_SPACE:        Result := VK_SPACE;
    SDLK_PAGEUP:       Result := VK_PRIOR;
    SDLK_PAGEDOWN:     Result := VK_NEXT;
    SDLK_END:          Result := VK_END;
    SDLK_HOME:         Result := VK_HOME;
    SDLK_LEFT:         Result := VK_LEFT;
    SDLK_UP:           Result := VK_UP;
    SDLK_RIGHT:        Result := VK_RIGHT;
    SDLK_DOWN:         Result := VK_DOWN;
    SDLK_SELECT:       Result := VK_SELECT;
    SDLK_EXECUTE:      Result := VK_EXECUTE;
    SDLK_PRINTSCREEN:  Result := VK_SNAPSHOT;
    SDLK_INSERT:       Result := VK_INSERT;
    SDLK_DELETE:       Result := VK_DELETE;
    SDLK_HELP:         Result := VK_HELP;
    SDLK_LGUI:         Result := VK_LWIN;
    SDLK_RGUI:         Result := VK_RWIN;
    SDLK_APPLICATION:  Result := VK_APPS;
    SDLK_NUMLOCKCLEAR: Result := VK_NUMLOCK;
    SDLK_SCROLLLOCK:   Result := VK_SCROLL;

    SDLK_KP_MULTIPLY:  Result := VK_MULTIPLY;
    SDLK_KP_PLUS:      Result := VK_ADD;
    SDLK_KP_COMMA:     Result := VK_SEPARATOR;
    SDLK_KP_MINUS:     Result := VK_SUBTRACT;
    SDLK_KP_DIVIDE:    Result := VK_DIVIDE;
    SDLK_KP_EQUALS:    Result := VK_OEM_PLUS_;

    SDLK_F1:           Result := VK_F1;
    SDLK_F2:           Result := VK_F2;
    SDLK_F3:           Result := VK_F3;
    SDLK_F4:           Result := VK_F4;
    SDLK_F5:           Result := VK_F5;
    SDLK_F6:           Result := VK_F6;
    SDLK_F7:           Result := VK_F7;
    SDLK_F8:           Result := VK_F8;
    SDLK_F9:           Result := VK_F9;
    SDLK_F10:          Result := VK_F10;
    SDLK_F11:          Result := VK_F11;
    SDLK_F12:          Result := VK_F12;
    SDLK_F13:          Result := VK_F13;
    SDLK_F14:          Result := VK_F14;
    SDLK_F15:          Result := VK_F15;
    SDLK_F16:          Result := VK_F16;
    SDLK_F17:          Result := VK_F17;
    SDLK_F18:          Result := VK_F18;
    SDLK_F19:          Result := VK_F19;
    SDLK_F20:          Result := VK_F20;
    SDLK_F21:          Result := VK_F21;
    SDLK_F22:          Result := VK_F22;
    SDLK_F23:          Result := VK_F23;
    SDLK_F24:          Result := VK_F24;

    // Media and browser keys
    SDLK_AC_BACK:      Result := VK_BROWSER_BACK;
    SDLK_AC_FORWARD:   Result := VK_BROWSER_FORWARD;
    SDLK_AC_REFRESH:   Result := VK_BROWSER_REFRESH;
    SDLK_AC_STOP:      Result := VK_BROWSER_STOP;
    SDLK_AC_SEARCH:    Result := VK_BROWSER_SEARCH;
    SDLK_AC_BOOKMARKS: Result := VK_BROWSER_FAVORITES;
    SDLK_AC_HOME:      Result := VK_BROWSER_HOME;
    SDLK_MUTE,
    SDLK_AUDIOMUTE:    Result := VK_VOLUME_MUTE;
    SDLK_VOLUMEDOWN:   Result := VK_VOLUME_DOWN;
    SDLK_VOLUMEUP:     Result := VK_VOLUME_UP;
    SDLK_AUDIONEXT:    Result := VK_MEDIA_NEXT_TRACK;
    SDLK_AUDIOPREV:    Result := VK_MEDIA_PREV_TRACK;
    SDLK_AUDIOSTOP:    Result := VK_MEDIA_STOP;
    SDLK_AUDIOPLAY:    Result := VK_MEDIA_PLAY_PAUSE;
    SDLK_MAIL:         Result := VK_LAUNCH_MAIL;
    SDLK_MEDIASELECT:  Result := VK_LAUNCH_MEDIA_SELECT;
    SDLK_APP1:         Result := VK_LAUNCH_APP1;
    SDLK_APP2:         Result := VK_LAUNCH_APP2;
  else
    Result := 0;
  end;
end;


// Which key types the punctuation mark depends on the layout
function PunctuationToVK(aKey: TSDL_KeyCode): Word;
begin
  case aKey of
    Ord(';'):  Result := VK_OEM_SEMICOLON;
    Ord('='),
    Ord('+'):  Result := VK_OEM_PLUS_;
    Ord(','):  Result := VK_OEM_COMMA_;
    Ord('-'):  Result := VK_OEM_MINUS_;
    Ord('.'):  Result := VK_OEM_PERIOD_;
    Ord('/'):  Result := VK_OEM_SLASH;
    Ord('`'):  Result := VK_OEM_GRAVE;
    Ord('['):  Result := VK_OEM_LBRACKET;
    Ord('\'):  Result := VK_OEM_BACKSLASH;
    Ord(']'):  Result := VK_OEM_RBRACKET;
    Ord(''''): Result := VK_OEM_QUOTE;
    Ord('<'):  Result := VK_OEM_LESS;
  else
    Result := 0;
  end;
end;


// Keys of the layouts that have no latin letters (f.e. cyrillic) act as their US counterparts, same as in Windows
function USKeyToVK(aScancode: TSDL_ScanCode): Word;
const
  // From SDL_SCANCODE_MINUS to SDL_SCANCODE_SLASH
  PUNCT: array [0..11] of Word = (VK_OEM_MINUS_, VK_OEM_PLUS_, VK_OEM_LBRACKET, VK_OEM_RBRACKET, VK_OEM_BACKSLASH,
                                  VK_OEM_BACKSLASH, VK_OEM_SEMICOLON, VK_OEM_QUOTE, VK_OEM_GRAVE, VK_OEM_COMMA_,
                                  VK_OEM_PERIOD_, VK_OEM_SLASH);
begin
  case aScancode of
    SDL_SCANCODE_A..SDL_SCANCODE_Z:         Result := Ord('A') + aScancode - SDL_SCANCODE_A;
    SDL_SCANCODE_MINUS..SDL_SCANCODE_SLASH: Result := PUNCT[aScancode - SDL_SCANCODE_MINUS];
    SDL_SCANCODE_NONUSBACKSLASH:            Result := VK_OEM_LESS;
  else
    Result := 0;
  end;
end;


function SDLKeyToVK(aKey: TSDL_KeyCode; aScancode: TSDL_ScanCode; aMod: Word): Word;
begin
  // Digit row gives VK_0..VK_9 even on layouts where it types something else without Shift (f.e. AZERTY)
  if (aScancode >= SDL_SCANCODE_1) and (aScancode <= SDL_SCANCODE_9) then
    Exit(Ord('1') + aScancode - SDL_SCANCODE_1);
  if aScancode = SDL_SCANCODE_0 then
    Exit(Ord('0'));

  if (aScancode >= SDL_SCANCODE_KP_1) and (aScancode <= SDL_SCANCODE_KP_PERIOD) then
    Exit(KeypadToVK(aScancode, aMod and KMOD_NUM <> 0));

  // Letters and digits follow the layout. VK codes of the letters are the capital ones
  if (aKey >= Ord('a')) and (aKey <= Ord('z')) then
    Exit(aKey - Ord('a') + Ord('A'));
  if (aKey >= Ord('0')) and (aKey <= Ord('9')) then
    Exit(aKey);

  Result := SpecialKeyToVK(aKey);
  if Result = 0 then
    Result := PunctuationToVK(aKey);
  if Result = 0 then
    Result := USKeyToVK(aScancode);
end;


function SDLIsVKDown(aVK: Integer): Boolean;
var
  I, count: Integer;
  state: PByte;
  modState: Word;
begin
  state := PByte(SDL_GetKeyboardState(@count));
  modState := Word(SDL_GetModState);

  for I := 0 to count - 1 do
    if (state[I] <> 0) and (SDLKeyToVK(SDL_GetKeyFromScancode(I), I, modState) = aVK) then
      Exit(True);

  Result := False;
end;


end.
