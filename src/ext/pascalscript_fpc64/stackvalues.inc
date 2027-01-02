{ KaM Remake: values of the script during a call to the game (TPSExec.InnerfuseCall), for x64sysv.inc and arm64.inc.

  The game can run another part of the script during the call, f.e. an event. When the script stack has to grow for that,
  Pascal Script moves it to another block of memory and frees the old one. So the game can not have an address inside of it:
  GetAddress copies the value to a buffer and MoveBack returns it after the call, to where the stack is by then }

type
  // Place of a value, which stays correct when the stack moves
  TPSValuePlace = record
    Index: Integer;       // Item on the stack, -1 when the value is somewhere else
    ItemType: TPSTypeRec;
    Offset: IPointer;     // From the start of the data of the item
    Data: Pointer;        // Only when it is somewhere else
  end;

  TPSStackValues = class
  private
    fStack: TPSStack;
    // Always whole items, so variables of which one is a part of the other are still like that in the buffer
    fMoved: array of record
      Index: Integer;
      ItemType: TPSTypeRec;
      Buffer: Pointer;
    end;
    function GetItemData(aIndex: Integer; aItemType: TPSTypeRec): Pointer;
  public
    constructor Create(aStack: TPSStack);
    destructor Destroy; override;
    function GetPlace(aData: Pointer): TPSValuePlace;
    function GetData(const aPlace: TPSValuePlace): Pointer;
    function GetAddress(aData: Pointer): Pointer;
    procedure BeforeCall;
    procedure MoveBack;
  end;


constructor TPSStackValues.Create(aStack: TPSStack);
begin
  inherited Create;
  fStack := aStack;
end;


destructor TPSStackValues.Destroy;
begin
  MoveBack;
  inherited;
end;


// Nil when the item is not on the stack anymore, because of an error in the script
function TPSStackValues.GetItemData(aIndex: Integer; aItemType: TPSTypeRec): Pointer;
var
  item: PPSVariant;
begin
  item := fStack.Items[aIndex];
  if (item <> nil) and (item.FType = aItemType) then
    Result := @PPSVariantData(item).Data
  else
    Result := nil;
end;


function TPSStackValues.GetPlace(aData: Pointer): TPSValuePlace;
var
  first, last, middle: Integer;
begin
  Result.Index := -1;
  Result.ItemType := nil;
  Result.Offset := 0;
  Result.Data := aData;
  if (fStack.Count = 0) or (IPointer(aData) < IPointer(fStack.DataPtr))
  or (IPointer(aData) >= IPointer(fStack.DataPtr) + IPointer(fStack.Capacity)) then
    Exit;

  // Last item which starts before the value
  first := 0;
  last := fStack.Count - 1;
  while first < last do
  begin
    middle := (first + last + 1) div 2;
    if IPointer(fStack.Items[middle]) < IPointer(aData) then
      first := middle
    else
      last := middle - 1;
  end;
  Result.Index := first;
  Result.ItemType := fStack.Items[first].FType;
  Result.Offset := IPointer(aData) - IPointer(@PPSVariantData(fStack.Items[first]).Data);
end;


// Current address of a value. Nil when it does not exist anymore
function TPSStackValues.GetData(const aPlace: TPSValuePlace): Pointer;
var
  I: Integer;
begin
  if aPlace.Index = -1 then
    Exit(aPlace.Data);

  Result := nil;
  for I := 0 to High(fMoved) do
    if fMoved[I].Index = aPlace.Index then
      Result := fMoved[I].Buffer;
  if Result = nil then
    Result := GetItemData(aPlace.Index, aPlace.ItemType);
  if Result <> nil then
    Result := Pointer(IPointer(Result) + aPlace.Offset);
end;


// Address of a value which stays the same until MoveBack
function TPSStackValues.GetAddress(aData: Pointer): Pointer;
var
  I: Integer;
  place: TPSValuePlace;
  source, buffer: Pointer;
begin
  place := GetPlace(aData);
  if place.Index = -1 then
    Exit(aData);

  for I := 0 to High(fMoved) do
    if fMoved[I].Index = place.Index then
      Exit(GetData(place));

  source := GetItemData(place.Index, place.ItemType);
  GetMem(buffer, place.ItemType.RealSize);
  Move(source^, buffer^, place.ItemType.RealSize);

  SetLength(fMoved, Length(fMoved) + 1);
  fMoved[High(fMoved)].Index := place.Index;
  fMoved[High(fMoved)].ItemType := place.ItemType;
  fMoved[High(fMoved)].Buffer := buffer;
  Result := GetData(place);
end;


// From here on only the buffers own the strings, arrays, etc. An error in the script can remove the items from the stack.
// Not earlier, the other parameters can still need the value
procedure TPSStackValues.BeforeCall;
var
  I: Integer;
begin
  for I := 0 to High(fMoved) do
    if fMoved[I].ItemType.BaseType in NeedFinalization then
      FillChar(GetItemData(fMoved[I].Index, fMoved[I].ItemType)^, fMoved[I].ItemType.RealSize, 0);
end;


procedure TPSStackValues.MoveBack;
var
  I: Integer;
  data: Pointer;
begin
  for I := 0 to High(fMoved) do
  begin
    data := GetItemData(fMoved[I].Index, fMoved[I].ItemType);
    if data <> nil then
      Move(fMoved[I].Buffer^, data^, fMoved[I].ItemType.RealSize)
    else
    if fMoved[I].ItemType.BaseType in NeedFinalization then
      FinalizeVariant(fMoved[I].Buffer, fMoved[I].ItemType);
    FreeMem(fMoved[I].Buffer);
  end;
  fMoved := nil;
end;
