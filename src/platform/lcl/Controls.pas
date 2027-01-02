unit Controls;
{$I KaM_Remake.inc}
// Stand-in for the LCL unit in the SDL2 build, see README.md
interface
uses
  System.UITypes;

type
  TModalResult = System.UITypes.TModalResult;

  {$IF FPC_FULLVERSION >= 30203}
  TMouseButton = System.UITypes.TMouseButton;
  {$ELSE}
  TMouseButton = (mbLeft, mbRight, mbMiddle, mbExtra1, mbExtra2);
  {$ENDIF}

{$IF FPC_FULLVERSION >= 30203}
const
  mbLeft   = System.UITypes.TMouseButton.mbLeft;
  mbRight  = System.UITypes.TMouseButton.mbRight;
  mbMiddle = System.UITypes.TMouseButton.mbMiddle;
  mbExtra1 = System.UITypes.TMouseButton.mbExtra1;
  mbExtra2 = System.UITypes.TMouseButton.mbExtra2;
{$ENDIF}

const
  mrNone     = System.UITypes.mrNone;
  mrOK       = System.UITypes.mrOK;
  mrCancel   = System.UITypes.mrCancel;
  mrYes      = System.UITypes.mrYes;
  mrNo       = System.UITypes.mrNo;
  mrYesToAll = System.UITypes.mrYesToAll;


implementation


end.
