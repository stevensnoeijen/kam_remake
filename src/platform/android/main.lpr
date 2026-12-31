library main;
{$I KaM_Remake.inc}
// The game as a library for Android, built by tools/android/build-lib.sh
// SDLActivity loads libSDL2.so and libmain.so and calls SDL_main in a thread of its own
uses
  cthreads, // Has to be the first one
  Classes,
  KM_SDLMain;


function SDL_main(aArgc: Integer; aArgv: PPAnsiChar): Integer; cdecl;
begin
  // Apps have no console, so send WriteLn to logcat
  SetDefaultSysLogTag('KaM');
  RedirectOutputToSysLog;

  // Units were initialized by the thread that has loaded the library, but from now on this one is the main thread of the game
  MainThreadID := GetCurrentThreadId;

  RunSDLGame;
  Result := ExitCode;
end;


exports
  SDL_main;


begin
end.
