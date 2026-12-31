unit KM_CategoryPanels;
{$I KaM_Remake.inc}
// Minimal LCL stand-in for the Delphi VCL TCategoryPanelGroup/TCategoryPanel controls,
// which do not exist in Lazarus. Only covers what the debug panel of FormMain uses.
// Delphi builds keep using the VCL controls from ExtCtrls.
// TODO: there is no clickable header, panels can only be collapsed from code
interface
uses
  Classes, Controls, ExtCtrls, Forms;


type
  TCategoryPanelSurface = class(TPanel);


  TCategoryPanel = class(TPanel)
  private
    fCollapsed: Boolean;
    fExpandedHeight: Integer;
    fOnCollapse: TNotifyEvent;
    fOnExpand: TNotifyEvent;
    procedure SetCollapsed(aValue: Boolean);
  public
    constructor Create(aOwner: TComponent); override;
  published
    property Collapsed: Boolean read fCollapsed write SetCollapsed default False;
    property ExpandedHeight: Integer read fExpandedHeight write fExpandedHeight;
    property OnCollapse: TNotifyEvent read fOnCollapse write fOnCollapse;
    property OnExpand: TNotifyEvent read fOnExpand write fOnExpand;
  end;


  TCategoryPanelGroup = class(TScrollBox)
  private
    fPanels: TList;
    function GetPanels: TList;
  public
    destructor Destroy; override;
    property Panels: TList read GetPanels;
  end;


implementation

const
  HEADER_HEIGHT = 18;


{ TCategoryPanel }
constructor TCategoryPanel.Create(aOwner: TComponent);
begin
  inherited;

  Align := alTop; // VCL group stacks its panels
end;


procedure TCategoryPanel.SetCollapsed(aValue: Boolean);
begin
  if fCollapsed = aValue then Exit;

  fCollapsed := aValue;

  if fCollapsed then
  begin
    // Form streaming provides Height and ExpandedHeight itself
    if not (csLoading in ComponentState) then
      fExpandedHeight := Height;
    Height := HEADER_HEIGHT;
    if Assigned(fOnCollapse) then
      fOnCollapse(Self);
  end
  else
  begin
    if fExpandedHeight > 0 then
      Height := fExpandedHeight;
    if Assigned(fOnExpand) then
      fOnExpand(Self);
  end;
end;


{ TCategoryPanelGroup }
destructor TCategoryPanelGroup.Destroy;
begin
  fPanels.Free;

  inherited;
end;


function TCategoryPanelGroup.GetPanels: TList;
var
  I: Integer;
begin
  if fPanels = nil then
    fPanels := TList.Create;

  fPanels.Clear;
  for I := 0 to ControlCount - 1 do
    if Controls[I] is TCategoryPanel then
      fPanels.Add(Controls[I]);

  Result := fPanels;
end;


initialization
  RegisterClasses([TCategoryPanelGroup, TCategoryPanel, TCategoryPanelSurface]);


end.
