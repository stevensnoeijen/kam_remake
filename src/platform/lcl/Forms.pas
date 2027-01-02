unit Forms;
{$I KaM_Remake.inc}
// Stand-in for the LCL unit in the SDL2 build, see README.md
interface

type
  // Values are stored in the settings XML, so the order must match the LCL
  TPosition = (
    poDesigned,
    poDefault,
    poDefaultPosOnly,
    poDefaultSizeOnly,
    poScreenCenter,
    poDesktopCenter,
    poMainFormCenter,
    poOwnerFormCenter,
    poWorkAreaCenter
  );

  TWindowState = (wsNormal, wsMinimized, wsMaximized, wsFullScreen);


implementation


end.
