unit KM_SDLWindow;
{$I KaM_Remake.inc}
// SDL2 window with an OpenGL or OpenGL ES (option --gles) context. Platform-neutral, used by the SDL2 build instead of the LCL form
interface
uses
  Types,
  SDL2,
  KM_Points, KM_Resolutions;

type
  TKMSDLWindow = class
  private
    fWindow: PSDL_Window;
    fContext: TSDL_GLContext;
    fGLESVersion: Integer; // Major version of OpenGL ES to create the context for, 0 for the desktop OpenGL
    fGLESFallbackReason: string; // Why there is no OpenGL ES 3, empty if there is
    procedure SetContextAttributes;
    procedure CreateWindow;
    procedure FallBackToGLES2(const aWhat: string);
    function HasFlag(aFlag: TSDL_WindowFlags): Boolean;
    function GetWidth: Integer;
    function GetHeight: Integer;
    function GetPosition: TPoint;
    procedure SetTitle(const aValue: UnicodeString);
  public
    constructor Create;
    destructor Destroy; override;

    // OpenGL context
    procedure CreateRenderContext;
    procedure DestroyRenderContext;
    procedure SwapBuffers;

    // Size and position of the client area
    property Width: Integer read GetWidth;
    property Height: Integer read GetHeight;
    property Position: TPoint read GetPosition;
    function ClientRect: TRect;
    function ClientToScreen(const aPoint: TPoint): TPoint;
    function GetDisplayBounds(out aBounds: TRect): Boolean;

    // State
    property Title: UnicodeString write SetTitle;
    function IsFocused: Boolean;
    function IsMinimized: Boolean;
    function IsMaximized: Boolean;
    function IsFullscreen: Boolean;
    procedure Show;
    procedure Hide;
    procedure Minimize;
    procedure SetWindowed(aWidth, aHeight, aLeft, aTop: Integer; aMaximized: Boolean);
    procedure SetWindowedCentered(aWidth, aHeight: Integer);
    procedure SetFullscreen(const aResolution: TKMScreenRes);
  end;

  function SDLGetRefreshRate(const aMode: TSDL_DisplayMode): Integer;
  function SDLGetDesktopResolution(aDisplay: Integer = 0): TKMScreenRes;
  function SDLGetDisplaySizes: TKMPointArray;


implementation
uses
  SysUtils, Math,
  dglOpenGL,
  KM_CommonExceptions, KM_Defaults, KM_Log;


// --gles=2 or --gles=3 from the command line, --gles is the latter
function ReadGLESVersion: Integer;
var
  I: Integer;
begin
  Result := {$IFDEF ANDROID} 3 {$ELSE} 0 {$ENDIF};

  for I := 1 to ParamCount do
    if (ParamStr(I) = '--gles') or (ParamStr(I) = '--gles=3') then
      Result := 3
    else
    if ParamStr(I) = '--gles=2' then
      Result := 2;
end;


// Some displays (f.e. virtual ones) do not report their refresh rate, SDL returns 0 for them
function SDLGetRefreshRate(const aMode: TSDL_DisplayMode): Integer;
const
  DEFAULT_REFRESH_RATE = 60;
begin
  Result := aMode.refresh_rate;
  if Result <= 0 then
    Result := DEFAULT_REFRESH_RATE;
end;


function SDLGetDesktopResolution(aDisplay: Integer = 0): TKMScreenRes;
var
  mode: TSDL_DisplayMode;
begin
  if SDL_GetDesktopDisplayMode(aDisplay, @mode) <> 0 then
    raise EGameInitError.Create('Can''t read the display mode: ' + SDL_GetError);

  Result.Width := mode.w;
  Result.Height := mode.h;
  Result.RefreshRate := SDLGetRefreshRate(mode);
end;


function SDLGetDisplaySizes: TKMPointArray;
var
  I: Integer;
  rect: TSDL_Rect;
begin
  SetLength(Result, SDL_GetNumVideoDisplays);
  for I := 0 to High(Result) do
  begin
    SDL_GetDisplayBounds(I, @rect);
    Result[I] := KMPoint(rect.w, rect.h);
  end;
end;


{ TKMSDLWindow }
constructor TKMSDLWindow.Create;
begin
  inherited;

  fGLESVersion := ReadGLESVersion;

  // SDL would minimize the fullscreen window on any loss of focus. Window managers can take the focus away for a moment
  // while the window goes fullscreen, so it would get minimized right away. See TKMSDLApplication.MinimizeInactive
  SDL_SetHint(SDL_HINT_VIDEO_MINIMIZE_ON_FOCUS_LOSS, '0');

  // Pixel format of the window depends on those, so they have to be set in advance
  SetContextAttributes;
  CreateWindow;

  // With EGL (always the case on Android) it is the window that can't be created when the driver has no OpenGL ES 3.
  // With GLX that fails later, on creating the context
  if (fWindow = nil) and (fGLESVersion > 2) then
  begin
    FallBackToGLES2('window');
    CreateWindow;
  end;
  if fWindow = nil then
    raise EGameInitError.Create('Can''t create the game window: ' + SDL_GetError);

  SDL_SetWindowMinimumSize(fWindow, RESOLUTION_WIDTH_MIN, RESOLUTION_HEIGHT_MIN);
end;


destructor TKMSDLWindow.Destroy;
begin
  if fContext <> nil then
    SDL_GL_DeleteContext(fContext);

  if fWindow <> nil then
    SDL_DestroyWindow(fWindow);

  inherited;
end;


procedure TKMSDLWindow.SetContextAttributes;
begin
  if fGLESVersion > 0 then
  begin
    // Drivers are free to give a newer version, since they are backward compatible
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_ES);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, fGLESVersion);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, 0);
  end
  else
    // Some of the renderers still use fixed-function OpenGL, hence the compatibility profile
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_COMPATIBILITY);

  SDL_GL_SetAttribute(SDL_GL_DOUBLEBUFFER, 1);
  SDL_GL_SetAttribute(SDL_GL_DEPTH_SIZE, 24);
  SDL_GL_SetAttribute(SDL_GL_STENCIL_SIZE, 8);
end;


procedure TKMSDLWindow.CreateWindow;
begin
  fWindow := SDL_CreateWindow('KaM Remake', SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, MENU_DESIGN_X, MENU_DESIGN_Y,
                              SDL_WINDOW_OPENGL or SDL_WINDOW_RESIZABLE or SDL_WINDOW_HIDDEN);
end;


procedure TKMSDLWindow.FallBackToGLES2(const aWhat: string);
begin
  // Window is created before the log is, so it can't be written there yet
  fGLESFallbackReason := 'Can''t create the OpenGL ES 3 ' + aWhat + ', trying OpenGL ES 2: ' + SDL_GetError;
  fGLESVersion := 2;
  SetContextAttributes;
end;


// Renderer is recreated on toggling fullscreen from the options menu, but the window stays the same, so keep the context too
procedure TKMSDLWindow.CreateRenderContext;
begin
  if fContext <> nil then Exit;

  fContext := SDL_GL_CreateContext(fWindow);
  if (fContext = nil) and (fGLESVersion > 2) then
  begin
    FallBackToGLES2('context');
    fContext := SDL_GL_CreateContext(fWindow);
  end;
  if fGLESFallbackReason <> '' then
    gLog.AddTime(fGLESFallbackReason);
  if fContext = nil then
    raise EGameInitError.Create('Can''t create the OpenGL context: ' + SDL_GetError);

  // OpenGL ES has its own library, SDL knows which one is in use
  dglCustomGetProcAddress := SDL_GL_GetProcAddress;
  ReadExtensions;
  ReadImplementationProperties;
end;


procedure TKMSDLWindow.DestroyRenderContext;
begin
  // Context is destroyed together with the window
end;


procedure TKMSDLWindow.SwapBuffers;
begin
  SDL_GL_SwapWindow(fWindow);
end;


function TKMSDLWindow.HasFlag(aFlag: TSDL_WindowFlags): Boolean;
begin
  Result := SDL_GetWindowFlags(fWindow) and aFlag <> 0;
end;


// Window is created without SDL_WINDOW_ALLOW_HIGHDPI, so there is no difference between window units and pixels
function TKMSDLWindow.GetWidth: Integer;
var
  h: Integer;
begin
  SDL_GL_GetDrawableSize(fWindow, @Result, @h);
end;


function TKMSDLWindow.GetHeight: Integer;
var
  w: Integer;
begin
  SDL_GL_GetDrawableSize(fWindow, @w, @Result);
end;


function TKMSDLWindow.GetPosition: TPoint;
begin
  SDL_GetWindowPosition(fWindow, @Result.X, @Result.Y);
end;


function TKMSDLWindow.ClientRect: TRect;
begin
  Result := Rect(0, 0, Width, Height);
end;


function TKMSDLWindow.ClientToScreen(const aPoint: TPoint): TPoint;
begin
  Result := GetPosition;
  Inc(Result.X, aPoint.X);
  Inc(Result.Y, aPoint.Y);
end;


// Bounds of the display the window is on
function TKMSDLWindow.GetDisplayBounds(out aBounds: TRect): Boolean;
var
  displayIndex: Integer;
  bounds: TSDL_Rect;
begin
  aBounds := Rect(-1, -1, -1, -1);

  displayIndex := SDL_GetWindowDisplayIndex(fWindow);
  Result := (displayIndex >= 0) and (SDL_GetDisplayBounds(displayIndex, @bounds) = 0);
  if Result then
    aBounds := Rect(bounds.x, bounds.y, bounds.x + bounds.w, bounds.y + bounds.h);
end;


procedure TKMSDLWindow.SetTitle(const aValue: UnicodeString);
begin
  SDL_SetWindowTitle(fWindow, PAnsiChar(UTF8Encode(aValue)));
end;


function TKMSDLWindow.IsFocused: Boolean;
begin
  Result := HasFlag(SDL_WINDOW_INPUT_FOCUS);
end;


function TKMSDLWindow.IsMinimized: Boolean;
begin
  Result := HasFlag(SDL_WINDOW_MINIMIZED);
end;


function TKMSDLWindow.IsMaximized: Boolean;
begin
  Result := HasFlag(SDL_WINDOW_MAXIMIZED);
end;


function TKMSDLWindow.IsFullscreen: Boolean;
begin
  Result := HasFlag(SDL_WINDOW_FULLSCREEN);
end;


procedure TKMSDLWindow.Show;
begin
  SDL_ShowWindow(fWindow);
end;


procedure TKMSDLWindow.Hide;
begin
  SDL_HideWindow(fWindow);
end;


procedure TKMSDLWindow.Minimize;
begin
  SDL_MinimizeWindow(fWindow);
end;


procedure TKMSDLWindow.SetWindowed(aWidth, aHeight, aLeft, aTop: Integer; aMaximized: Boolean);
begin
  SDL_SetWindowFullscreen(fWindow, 0);

  if IsMaximized and not aMaximized then
    SDL_RestoreWindow(fWindow);

  // Set it for the maximized window too, that is the size it will be restored to
  SDL_SetWindowSize(fWindow, aWidth, aHeight);
  SDL_SetWindowPosition(fWindow, aLeft, aTop);

  // Window manager ignores maximizing of a hidden window
  Show;

  // SDL positions the client area, but size of the window frame becomes known only once the window has got it.
  // Without repeating it here the window would move by the size of its frame every time
  SDL_PumpEvents;
  SDL_SetWindowPosition(fWindow, aLeft, aTop);

  if aMaximized then
    SDL_MaximizeWindow(fWindow);
end;


procedure TKMSDLWindow.SetWindowedCentered(aWidth, aHeight: Integer);
begin
  SetWindowed(aWidth, aHeight, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, False);
end;


procedure TKMSDLWindow.SetFullscreen(const aResolution: TKMScreenRes);
var
  display: Integer;
  desktop: TKMScreenRes;
  mode, closest: TSDL_DisplayMode;
  res: Integer;
begin
  // Window goes fullscreen on the display it is on
  display := Max(SDL_GetWindowDisplayIndex(fWindow), 0);
  desktop := SDLGetDesktopResolution(display);

  FillChar(mode, SizeOf(mode), #0); // Rest of the fields mean "use the desktop ones"
  mode.w := aResolution.Width;
  mode.h := aResolution.Height;
  mode.refresh_rate := aResolution.RefreshRate;

  // There is no need to switch the display mode if it is the desktop one.
  // Resolution is chosen from those of the main display, so other displays could be not capable of it
  if ((aResolution.Width = desktop.Width) and (aResolution.Height = desktop.Height)
    and (aResolution.RefreshRate = desktop.RefreshRate))
  or (SDL_GetClosestDisplayMode(display, @mode, @closest) = nil) then
    res := SDL_SetWindowFullscreen(fWindow, SDL_WINDOW_FULLSCREEN_DESKTOP)
  else
  begin
    SDL_SetWindowDisplayMode(fWindow, @mode);
    res := SDL_SetWindowFullscreen(fWindow, SDL_WINDOW_FULLSCREEN);
  end;

  if res <> 0 then
    gLog.AddTime('Can''t switch to fullscreen: ' + SDL_GetError);

  Show;
end;


end.
