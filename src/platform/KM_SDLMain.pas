unit KM_SDLMain;
{$I KaM_Remake.inc}
// Entry point, main loop and main window of the SDL2 build (USE_SDL2)
// Has nothing platform-specific in it, so it fits any platform that SDL2 supports
interface
uses
  Classes, SysUtils, Types,
  SDL2,
  KM_CommonTypes, KM_GameTypes, KM_RenderControl, KM_WindowParams, KM_Defaults;

type
  TKMSDLIdleEvent = procedure (Sender: TObject; var Done: Boolean) of object;
  TKMSDLInputEvent = procedure (const aEvent: TSDL_Event) of object;

  // Main window, stands in for TFormMain
  TKMSDLFormMain = class
  private
    fRenderArea: TKMRenderControl;
    fWindowParams: TKMWindowParamsRecord;
    function GetWindowParams: TKMWindowParamsRecord;
    procedure FormClose(Sender: TObject);
  public
    OnClose: TNotifyEvent;

    constructor Create;
    destructor Destroy; override;

    property RenderArea: TKMRenderControl read fRenderArea;

    procedure ShowInWindow;
    procedure ShowFullScreen;
    procedure ToggleFullScreen;
    procedure ShowFolderPermissionError;
    procedure Hide;
    procedure Close;

    procedure HandleWindowEvent(const aEvent: TSDL_WindowEvent);
  public
    // TFormMain has a debug panel, which gets updated by the game. There is none in the SDL2 build
    SuppressAltForMenu: Boolean;
    procedure ControlsReset;
    procedure Defocus;
    procedure GameStarted(aGameMode: TKMGameMode);
    procedure GameEnded(aGameMode: TKMGameMode);
    procedure SetEntitySelected(aEntityUID: Integer; aEntity2UID: Integer);
    procedure SetExportGameStats(aEnabled: Boolean);
    procedure SetMySpecHandIndex(aHandID: TKMHandID);
  end;

  // Loading progress, drawn right into the main window. Stands in for TFormLoading
  TKMSDLFormLoading = class
  private
    fRenderArea: TKMRenderControl;
    fVisible: Boolean;
    fStep: Integer;
    procedure Paint;
  public
    constructor Create(aRenderArea: TKMRenderControl);
    procedure Show;
    procedure Hide;
    procedure LoadingStep;
    procedure LoadingText(const aData: UnicodeString);
  end;

  // Stands in for the LCL TApplication
  TKMSDLApplication = class
  private
    fMainForm: TKMSDLFormMain;
    fTerminated: Boolean;
    fFocusLost: Boolean;
    fFocusLostTime: Cardinal;
    procedure HandleEvent(const aEvent: TSDL_Event);
    procedure MinimizeInactive;
    procedure HandleException(E: Exception);
    procedure StopGame;
  public
    OnIdle: TKMSDLIdleEvent;
    OnActivate: TNotifyEvent;
    // Keyboard, mouse, touch and text events end up here, see KM_SDLInput
    OnInput: TKMSDLInputEvent;

    constructor Create;
    destructor Destroy; override;

    property MainForm: TKMSDLFormMain read fMainForm;
    function Active: Boolean;

    procedure ProcessMessages;
    procedure Run;
    procedure Terminate;
  end;

var
  Application: TKMSDLApplication;

  // Runs the game from start to exit
  procedure RunSDLGame;


implementation
uses
  Math, KM_CommonUtils,
  Dialogs, Forms,
  dglOpenGL,
  KM_CommonExceptions, KM_Log, KM_Main, KM_MainSettings, KM_ResTexts, KM_SDLInput;


// Missing in the SDL2 bindings
procedure SDL_SetMainReady; cdecl; external SDL_LibName;


procedure RunSDLGame;
var
  input: TKMSDLInput;
begin
  // GL drivers and other C libraries expect floating point exceptions to be masked
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);

  try
    input := nil;
    Application := TKMSDLApplication.Create;
    try
      input := TKMSDLInput.Create;
      Application.OnInput := input.HandleEvent;

      gMain := TKMMain.Create;
      try
        try
          if gMain.Start then
            Application.Run;
        except
          on E: Exception do
          begin
            // Log it now, stopping the game closes the log
            if gLog <> nil then
              gLog.AddTime('Exception: ' + E.ClassName + ': ' + E.Message);
            Application.StopGame;
            raise;
          end;
        end;
      finally
        FreeAndNil(gMain);
      end;
    finally
      FreeAndNil(input);
      // Closes the window, so it does not cover the error message
      FreeAndNil(Application);
    end;
  except
    // We know and control EGameInitError instances
    on E: EGameInitError do
    begin
      {$IFDEF UNIX} WriteLn(StdErr, E.ClassName, ': ', E.Message); {$ENDIF}
      ExitCode := 1;
      MessageDlg(UnicodeString(E.Message), mtWarning, [mbOk], 0);
    end;
    // There is no madExcept, so show what has failed (f.e. missing game data)
    on E: Exception do
    begin
      {$IFDEF UNIX} WriteLn(StdErr, E.ClassName, ': ', E.Message); {$ENDIF}
      ExitCode := 1;
      MessageDlg(UnicodeString(E.Message), mtError, [mbOk], 0);
    end;
  end;
end;


{ TKMSDLFormMain }
constructor TKMSDLFormMain.Create;
begin
  inherited;

  fRenderArea := TKMRenderControl.Create;
  OnClose := FormClose;
end;


destructor TKMSDLFormMain.Destroy;
begin
  FreeAndNil(fRenderArea);

  inherited;
end;


// Return current window params
function TKMSDLFormMain.GetWindowParams: TKMWindowParamsRecord;
begin
  // Size and position change only in the normal state, otherwise keep those the window will be restored to
  if fRenderArea.IsMinimized then
    fWindowParams.State := wsMinimized
  else
  if fRenderArea.IsMaximized then
    fWindowParams.State := wsMaximized
  else
  begin
    fWindowParams.State := wsNormal;
    fWindowParams.Width := fRenderArea.Width;
    fWindowParams.Height := fRenderArea.Height;
    fWindowParams.Left := fRenderArea.Position.X;
    fWindowParams.Top := fRenderArea.Position.Y;
  end;

  Result := fWindowParams;
end;


procedure TKMSDLFormMain.ShowInWindow;
begin
  if gMainSettings.WindowParams.NeedResetToDefaults then
  begin
    fRenderArea.SetWindowedCentered(MENU_DESIGN_X, MENU_DESIGN_Y);
    fWindowParams.Position := poScreenCenter;
    // We've set default window params, so update them (this resets NeedResetToDefaults as well)
    gMainSettings.WindowParams.ApplyWindowParams(GetWindowParams);
  end
  else
  begin
    fWindowParams.Width := gMainSettings.WindowParams.Width;
    fWindowParams.Height := gMainSettings.WindowParams.Height;
    fWindowParams.Left := gMainSettings.WindowParams.Left;
    fWindowParams.Top := gMainSettings.WindowParams.Top;
    fWindowParams.Position := gMainSettings.WindowParams.Position;
    fRenderArea.SetWindowed(fWindowParams.Width, fWindowParams.Height, fWindowParams.Left, fWindowParams.Top,
                            gMainSettings.WindowParams.State = wsMaximized);
  end;

  gLog.AddTime('Set window params to: ' + gMainSettings.WindowParams.ObjToString);
end;


procedure TKMSDLFormMain.ShowFullScreen;
begin
  fRenderArea.SetFullscreen(gMainSettings.Resolution);
end;


// Toggle fullscreen on the fly, without recreating the game
procedure TKMSDLFormMain.ToggleFullScreen;
begin
  if gMainSettings = nil then Exit;

  if gMainSettings.FullScreen then
  begin
    gMainSettings.FullScreen := False;
    ShowInWindow;
    gMainSettings.WindowParams.UnlockParams;
  end
  else
  begin
    if not gMain.Resolutions.IsValid(gMainSettings.Resolution) then
      gMainSettings.Resolution := gMain.Resolutions.FindCorrect(gMainSettings.Resolution);
    if not gMain.Resolutions.IsValid(gMainSettings.Resolution) then Exit;

    // Keep params of the window to return to
    gMainSettings.WindowParams.LockParams;
    gMainSettings.FullScreen := True;
    ShowFullScreen;
  end;
end;


procedure TKMSDLFormMain.ShowFolderPermissionError;
begin
  MessageDlg(UnicodeString(Format(gResTexts[TX_GAME_FOLDER_PERMISSIONS_ERROR], [UserDataDir])), mtError, [mbClose], 0);
end;


procedure TKMSDLFormMain.Hide;
begin
  fRenderArea.Hide;
end;


procedure TKMSDLFormMain.FormClose(Sender: TObject);
begin
  gMain.Stop(Self);
end;


// Ask the game if it can be closed and close it
procedure TKMSDLFormMain.Close;
var
  canClose: Boolean;
begin
  canClose := True;
  if not DBG_CLOSE_WITHOUT_CONFIRMATION then
    gMain.CloseQuery(canClose);

  if not canClose then Exit;

  if Assigned(OnClose) then
    OnClose(Self);

  Application.Terminate;
end;


procedure TKMSDLFormMain.HandleWindowEvent(const aEvent: TSDL_WindowEvent);
begin
  if gMain = nil then Exit;

  case aEvent.event of
    SDL_WINDOWEVENT_SIZE_CHANGED: gMain.Resize(fRenderArea.Width, fRenderArea.Height, GetWindowParams);
    SDL_WINDOWEVENT_MOVED,
    SDL_WINDOWEVENT_MINIMIZED,
    SDL_WINDOWEVENT_MAXIMIZED,
    SDL_WINDOWEVENT_RESTORED:     gMain.Move(GetWindowParams);
  end;
end;


procedure TKMSDLFormMain.ControlsReset; begin end;
procedure TKMSDLFormMain.Defocus; begin end;
procedure TKMSDLFormMain.GameStarted(aGameMode: TKMGameMode); begin end;
procedure TKMSDLFormMain.GameEnded(aGameMode: TKMGameMode); begin end;
procedure TKMSDLFormMain.SetEntitySelected(aEntityUID: Integer; aEntity2UID: Integer); begin end;
procedure TKMSDLFormMain.SetExportGameStats(aEnabled: Boolean); begin end;
procedure TKMSDLFormMain.SetMySpecHandIndex(aHandID: TKMHandID); begin end;


{ TKMSDLFormLoading }
constructor TKMSDLFormLoading.Create(aRenderArea: TKMRenderControl);
begin
  inherited Create;

  fRenderArea := aRenderArea;
end;


procedure TKMSDLFormLoading.Show;
begin
  fVisible := True;
  fStep := 0;
end;


procedure TKMSDLFormLoading.Hide;
begin
  fVisible := False;
end;


procedure TKMSDLFormLoading.LoadingStep;
begin
  if not fVisible then Exit;

  Inc(fStep);
  Paint;
end;


procedure TKMSDLFormLoading.LoadingText(const aData: UnicodeString);
begin
  if not fVisible then Exit;

  // Fonts are being loaded as well, so there is nothing to draw the text with
  Paint;
end;


// Progress bar out of cleared rectangles, that does not depend on the renderer and works the same way in OpenGL and GLES
procedure TKMSDLFormLoading.Paint;
const
  STEPS_COUNT = 8; // Same as in TFormLoading
  BAR_HEIGHT = 16;
  BORDER = 2;

  procedure FillRect(aLeft, aBottom, aWidth, aHeight: Integer; aBrightness: Single);
  begin
    glScissor(aLeft, aBottom, aWidth, aHeight);
    glClearColor(aBrightness, aBrightness, aBrightness, 1);
    glClear(GL_COLOR_BUFFER_BIT);
  end;

var
  barLeft, barBottom, barWidth: Integer;
begin
  // Loading takes a while, let the OS know that we are alive. Events are handled later, once everything is loaded
  SDL_PumpEvents;

  // Loading starts before the render is created
  if SDL_GL_GetCurrentContext = nil then Exit;

  barWidth := fRenderArea.Width div 2;
  barLeft := (fRenderArea.Width - barWidth) div 2;
  barBottom := fRenderArea.Height div 4;

  glEnable(GL_SCISSOR_TEST);
  FillRect(0, 0, fRenderArea.Width, fRenderArea.Height, 0);
  FillRect(barLeft - BORDER, barBottom - BORDER, barWidth + 2 * BORDER, BAR_HEIGHT + 2 * BORDER, 0.3);
  FillRect(barLeft, barBottom, barWidth * Min(fStep, STEPS_COUNT) div STEPS_COUNT, BAR_HEIGHT, 0.8);
  glDisable(GL_SCISSOR_TEST);
  glClearColor(0, 0, 0, 0); // As set by TKMRender

  fRenderArea.SwapBuffers;
end;


{ TKMSDLApplication }
constructor TKMSDLApplication.Create;
begin
  inherited;

  // Our TSDL_Event must have room for everything that SDL writes into it
  Assert(SizeOf(TSDL_Event) >= 56, 'TSDL_Event is too small');

  SDL_SetMainReady; // We do not use SDL_main
  if SDL_Init(SDL_INIT_VIDEO) <> 0 then
    raise EGameInitError.Create('Can''t initialize SDL: ' + SDL_GetError);

  fMainForm := TKMSDLFormMain.Create;
end;


destructor TKMSDLApplication.Destroy;
begin
  FreeAndNil(fMainForm);
  SDL_Quit;

  inherited;
end;


function TKMSDLApplication.Active: Boolean;
begin
  Result := fMainForm.RenderArea.IsFocused;
end;


procedure TKMSDLApplication.HandleEvent(const aEvent: TSDL_Event);
begin
  case aEvent.type_ of
    // Comes after SDL_WINDOWEVENT_CLOSE of our only window as well
    SDL_QUITEV:       fMainForm.Close;

    SDL_WINDOWEVENT:  begin
                        fMainForm.HandleWindowEvent(aEvent.window);

                        if (aEvent.window.event = SDL_WINDOWEVENT_FOCUS_GAINED) and Assigned(OnActivate) then
                          OnActivate(Self);

                        if aEvent.window.event = SDL_WINDOWEVENT_FOCUS_LOST then
                        begin
                          fFocusLost := True;
                          fFocusLostTime := TimeGet;
                        end;
                      end;

    SDL_KEYDOWN:      if (aEvent.key.keysym.sym = SDLK_RETURN) and (aEvent.key.keysym.mod_ and KMOD_ALT <> 0) then
                      begin
                        // Alt + Enter
                        if aEvent.key.repeat_ = 0 then
                          fMainForm.ToggleFullScreen;
                      end
                      else
                      if Assigned(OnInput) then
                        OnInput(aEvent);

    SDL_KEYUP,
    SDL_TEXTEDITING,
    SDL_TEXTINPUT,
    SDL_MOUSEMOTION,
    SDL_MOUSEBUTTONDOWN,
    SDL_MOUSEBUTTONUP,
    SDL_MOUSEWHEEL,
    SDL_FINGERDOWN,
    SDL_FINGERUP,
    SDL_FINGERMOTION: if Assigned(OnInput) then
                        OnInput(aEvent);
  end;
end;


procedure TKMSDLApplication.ProcessMessages;
var
  event: TSDL_Event;
begin
  while not fTerminated and (SDL_PollEvent(@event) <> 0) do
    HandleEvent(event);

  MinimizeInactive;

  // Run methods that other threads have asked to run in the main one (TThread.Synchronize, TFPTimer)
  CheckSynchronize;
end;


// Prevent the fullscreen window from being in the way when alt-tabbing, same as TKMMain.DoDeactivate does in the LCL build
procedure TKMSDLApplication.MinimizeInactive;
const
  FOCUS_LOST_DELAY = 300; // In ms. Focus can be lost for a moment while the window goes fullscreen
begin
  if fTerminated or not fFocusLost or (TimeSince(fFocusLostTime) < FOCUS_LOST_DELAY) then Exit;

  fFocusLost := False;
  {$IFNDEF ANDROID} // The OS takes care of it there
  if fMainForm.RenderArea.IsFullscreen and not Active then
    fMainForm.RenderArea.Minimize;
  {$ENDIF}
end;


procedure TKMSDLApplication.Run;
var
  done: Boolean;
begin
  while not fTerminated do
  try
    ProcessMessages;

    // OnIdle sleeps when there is nothing to do
    if not fTerminated and Assigned(OnIdle) then
      OnIdle(Self, done);
  except
    // An exception must not end the game right away, same as in the LCL main loop
    on E: Exception do
      HandleException(E);
  end;
end;


// Let the player choose if the game goes on
procedure TKMSDLApplication.HandleException(E: Exception);
const
  BTN_CONTINUE = 1;
  BTN_QUIT = 2;
var
  text: UTF8String;
  pressed: Integer;
  buttons: array [0..1] of TSDL_MessageBoxButtonData;
  data: TSDL_MessageBoxData;
begin
  if E is EAbort then Exit; // Silent exception

  if gLog <> nil then
    gLog.AddTime('Exception: ' + E.ClassName + ': ' + E.Message);
  {$IFDEF UNIX} WriteLn(StdErr, E.ClassName, ': ', E.Message); {$ENDIF}

  text := UTF8Encode(UnicodeString(E.Message)) + #10#10 +
          'Press Continue to ignore the error and risk data corruption.' + #10 +
          'Press Quit to close the game.';

  FillChar(buttons, SizeOf(buttons), #0);
  buttons[0].flags := SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT or SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT;
  buttons[0].buttonid := BTN_CONTINUE;
  buttons[0].text := 'Continue';
  buttons[1].buttonid := BTN_QUIT;
  buttons[1].text := 'Quit';

  FillChar(data, SizeOf(data), #0);
  data.flags := SDL_MESSAGEBOX_ERROR or SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT;
  data.title := 'KaM Remake';
  data._message := PAnsiChar(text);
  data.numbuttons := Length(buttons);
  data.buttons := @buttons[0];

  // Quit if the box can't be shown, otherwise an exception on every frame would be an endless loop that nobody sees
  if (SDL_ShowMessageBox(@data, @pressed) <> 0) or (pressed = BTN_QUIT) then
  begin
    ExitCode := 1;
    StopGame;
  end;
end;


// Close the game after an error. Does not ask for a confirmation and always succeeds
procedure TKMSDLApplication.StopGame;
begin
  Terminate;

  // There is no handler if the game is stopped already
  if not Assigned(fMainForm.OnClose) then Exit;

  fMainForm.OnClose := nil;
  try
    gMain.Stop(fMainForm); // Saves the settings
  except
    on E: Exception do
      {$IFDEF UNIX} WriteLn(StdErr, 'Can''t stop the game: ', E.ClassName, ': ', E.Message) {$ENDIF};
  end;
end;


procedure TKMSDLApplication.Terminate;
begin
  fTerminated := True;
end;


end.
