unit Dialogs;
{$I KaM_Remake.inc}
// Stand-in for the LCL unit in the SDL2 build, see README.md
interface
uses
  System.UITypes;

type
  TMsgDlgType = System.UITypes.TMsgDlgType;
  TMsgDlgBtn = System.UITypes.TMsgDlgBtn;
  TMsgDlgButtons = System.UITypes.TMsgDlgButtons;

const
  mtWarning      = System.UITypes.mtWarning;
  mtError        = System.UITypes.mtError;
  mtInformation  = System.UITypes.mtInformation;
  mtConfirmation = System.UITypes.mtConfirmation;

  mbYes      = System.UITypes.mbYes;
  mbNo       = System.UITypes.mbNo;
  mbOK       = System.UITypes.mbOK;
  mbCancel   = System.UITypes.mbCancel;
  mbYesToAll = System.UITypes.mbYesToAll;
  mbClose    = System.UITypes.mbClose;

  // Works at any time, even before SDL_Init and after SDL_Quit
  function MessageDlg(const aMsg: UnicodeString; aType: TMsgDlgType; aButtons: TMsgDlgButtons; aHelpCtx: Longint): Integer;
  procedure ShowMessage(const aMsg: UnicodeString);


implementation
uses
  SysUtils,
  SDL2;


function MessageDlg(const aMsg: UnicodeString; aType: TMsgDlgType; aButtons: TMsgDlgButtons; aHelpCtx: Longint): Integer;
type
  TKMButtonInfo = record
    Caption: PAnsiChar;
    Res: Integer;
  end;
const
  TITLE: PAnsiChar = 'KaM Remake';
  BTN: array [TMsgDlgBtn] of TKMButtonInfo = (
    (Caption: 'Yes';        Res: mrYes),
    (Caption: 'No';         Res: mrNo),
    (Caption: 'OK';         Res: mrOK),
    (Caption: 'Cancel';     Res: mrCancel),
    (Caption: 'Abort';      Res: mrAbort),
    (Caption: 'Retry';      Res: mrRetry),
    (Caption: 'Ignore';     Res: mrIgnore),
    (Caption: 'All';        Res: mrAll),
    (Caption: 'No to all';  Res: mrNoToAll),
    (Caption: 'Yes to all'; Res: mrYesToAll),
    (Caption: 'Help';       Res: mrNone),
    (Caption: 'Close';      Res: mrClose)
  );
var
  B: TMsgDlgBtn;
  count: Integer;
  flags: TSDL_MessageBoxFlags;
  pressed: Integer;
  text: UTF8String;
  buttons: array [0..Ord(High(TMsgDlgBtn))] of TSDL_MessageBoxButtonData;
  data: TSDL_MessageBoxData;
begin
  case aType of
    mtError:    flags := SDL_MESSAGEBOX_ERROR;
    mtWarning:  flags := SDL_MESSAGEBOX_WARNING;
  else
    flags := SDL_MESSAGEBOX_INFORMATION;
  end;

  text := UTF8Encode(aMsg);

  // Simple box is the best supported one, use it when there is nothing to choose from
  if aButtons - [mbOK, mbClose] = [] then
  begin
    SDL_ShowSimpleMessageBox(flags, TITLE, PAnsiChar(text), nil);
    if mbOK in aButtons then
      Exit(mrOK)
    else
      Exit(mrClose);
  end;

  FillChar(buttons, SizeOf(buttons), #0);
  count := 0;
  for B := Low(TMsgDlgBtn) to High(TMsgDlgBtn) do
    if (B in aButtons) and (BTN[B].Res <> mrNone) then
    begin
      buttons[count].buttonid := BTN[B].Res;
      buttons[count].text := BTN[B].Caption;
      if B in [mbYes, mbOK] then
        buttons[count].flags := SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT
      else
      if (B = mbCancel) or ((B = mbNo) and not (mbCancel in aButtons)) then
        buttons[count].flags := SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT;
      Inc(count);
    end;

  FillChar(data, SizeOf(data), #0);
  data.flags := flags or SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT;
  data.title := TITLE;
  data._message := PAnsiChar(text);
  data.numbuttons := count;
  data.buttons := @buttons[0];

  // Box that failed to show or was closed without pressing a button counts as "Cancel"
  if (SDL_ShowMessageBox(@data, @pressed) = 0) and (pressed <> -1) then
    Result := pressed
  else
    Result := mrCancel;
end;


procedure ShowMessage(const aMsg: UnicodeString);
begin
  MessageDlg(aMsg, mtInformation, [mbOK], 0);
end;


end.
