{ KaM Remake: calls from a script to the game (TPSExec.InnerfuseCall) for x86_64 on everything but Windows, for the calling
  convention of FPC 3.2.2 (System V, see compiler/x86_64/cpupara.pas). It replaces x64.inc, see README.md }
{$ASMMODE INTEL}

{$I stackvalues.inc}

type
  // Registers of a call, in both directions. The assembler code uses the offsets
  TPSCallRegisters = packed record
    Ints: array [0..5] of IPointer;  //   0: RDI, RSI, RDX, RCX, R8, R9. Result: RAX, RDX
    Floats: array [0..7] of Double;  //  48: XMM0..XMM7. Result: XMM0, XMM1. Singles are in the lower half
    Stack: Pointer;                  // 112: first parameter on the stack, only used by methods.inc
    HasX87Result: IPointer;          // 120
    X87Result: Extended;             // 128: ST0
    Padding: array [0..5] of Byte;   // 138: to 144, the stack has to be aligned to 16 bytes
  end;

  TPSValueKind = (
    vkRegisters, // In 1 or 2 registers. All of them on the stack if there are not enough left
    vkStack,     // Always a copy on the stack
    vkAddress,   // The address of the value
    vkX87        // On the stack of the x87 (results only)
  );

  // Registers of a value, one for every 8 bytes
  TPSValueRegisters = record
    Count: Integer;
    IsFloat: array [0..1] of Boolean;
  end;

const
  EmptyPchar: array [0..0] of AnsiChar = #0;


procedure SysVCall(aAddress: Pointer; var aRegisters: TPSCallRegisters; aStack: Pointer; aStackCount: IPointer); assembler; nostackframe;
// RDI = aAddress, RSI = @aRegisters, RDX = aStack, RCX = aStackCount (has to be even)
asm
  push rbp
  mov rbp, rsp
  push rbx
  sub rsp, 8
  mov rbx, rsi
  mov r11, rdi

@NextStack:
  test rcx, rcx
  jz @StackDone
  dec rcx
  push qword ptr [rdx + rcx * 8]
  jmp @NextStack
@StackDone:

  movq xmm0, [rbx + 48]
  movq xmm1, [rbx + 56]
  movq xmm2, [rbx + 64]
  movq xmm3, [rbx + 72]
  movq xmm4, [rbx + 80]
  movq xmm5, [rbx + 88]
  movq xmm6, [rbx + 96]
  movq xmm7, [rbx + 104]
  mov rdi, [rbx]
  mov rsi, [rbx + 8]
  mov rdx, [rbx + 16]
  mov rcx, [rbx + 24]
  mov r8, [rbx + 32]
  mov r9, [rbx + 40]
  call r11

  mov [rbx], rax
  mov [rbx + 8], rdx
  movq [rbx + 48], xmm0
  movq [rbx + 56], xmm1
  cmp qword ptr [rbx + 120], 0
  je @NoX87
  fstp tbyte ptr [rbx + 128]
@NoX87:

  mov rsp, rbp
  sub rsp, 8
  pop rbx
  pop rbp
end;


// FPC returns managed types (and records or arrays with those inside) by reference, like a "var" parameter
function IsManagedResult(aType: TPSTypeRec): Boolean;
var
  I: Integer;
begin
  case aType.BaseType of
    btString, btWideString, btUnicodeString, btInterface, btArray, btVariant:
      Result := True;
    btStaticArray:
      Result := IsManagedResult(TPSTypeRec_StaticArray(aType).ArrayType);
    btRecord:
      begin
        Result := False;
        for I := 0 to TPSTypeRec_Record(aType).FieldTypes.Count - 1 do
          if IsManagedResult(TPSTypeRec_Record(aType).FieldTypes[I]) then
            Exit(True);
      end;
  else
    Result := False;
  end;
end;


// A part of a record. 8 bytes of a record with just floating point fields use an XMM register, everything else an integer one.
// False when the record can not be in registers
function ClassifyRecordPart(aType: TPSTypeRec; aOffset: Integer; var aRegisters: TPSValueRegisters): Boolean;
var
  I: Integer;
begin
  Result := True;
  case aType.BaseType of
    btRecord:
      for I := 0 to TPSTypeRec_Record(aType).FieldTypes.Count - 1 do
        if not ClassifyRecordPart(TPSTypeRec_Record(aType).FieldTypes[I],
                                  aOffset + Integer(IPointer(TPSTypeRec_Record(aType).RealFieldOffsets[I])), aRegisters) then
          Exit(False);
    btStaticArray:
      for I := 0 to TPSTypeRec_StaticArray(aType).Size - 1 do
        if not ClassifyRecordPart(TPSTypeRec_StaticArray(aType).ArrayType,
                                  aOffset + I * Integer(TPSTypeRec_StaticArray(aType).ArrayType.RealSize), aRegisters) then
          Exit(False);
    btExtended, btVariant, btProcPtr, btPointer:
      Result := False;
  else
    // Fields which are not aligned (Pascal Script records are packed) and sets of other sizes are always in memory
    if not (aType.RealSize in [1, 2, 4, 8])
    or ((aType.BaseType = btSet) and (aType.RealSize = 8))
    or (aOffset mod Integer(aType.RealSize) <> 0) then
      Exit(False);
    if not (aType.BaseType in [btSingle, btDouble]) then
      aRegisters.IsFloat[aOffset div 8] := False;
  end;
end;


// How FPC passes a parameter by value
function ClassifyParam(aType: TPSTypeRec; out aRegisters: TPSValueRegisters): TPSValueKind;
begin
  Result := vkRegisters;
  aRegisters.Count := 1;
  aRegisters.IsFloat[0] := aType.BaseType in [btSingle, btDouble];
  aRegisters.IsFloat[1] := False;
  case aType.BaseType of
    btExtended:
      Result := vkStack;
    btVariant, btStaticArray:
      Result := vkAddress;
    btSet:
      // Sets of 3 bytes are 4 bytes in FPC
      if aType.RealSize > 4 then
        Result := vkAddress;
    btRecord:
      begin
        aRegisters.Count := (aType.RealSize + 7) div 8;
        aRegisters.IsFloat[0] := True;
        aRegisters.IsFloat[1] := True;
        if (aType.RealSize > 16) or not ClassifyRecordPart(aType, 0, aRegisters) then
          if aType.RealSize = 16 then
            Result := vkAddress
          else
            Result := vkStack;
      end;
  end;
end;


// How FPC returns a function result
function ClassifyResult(aType: TPSTypeRec; out aRegisters: TPSValueRegisters): TPSValueKind;
begin
  Result := ClassifyParam(aType, aRegisters);
  if IsManagedResult(aType) or (Result = vkStack) then
    Result := vkAddress;
  if aType.BaseType in [btExtended, btCurrency] then
    Result := vkX87;
end;


function TPSExec.InnerfuseCall(_Self, Address: Pointer; CallingConv: TPSCallingConvention; Params: TPSList; res: PPSVariantIFC): Boolean;
var
  registers: TPSCallRegisters;
  intsUsed, floatsUsed: Integer;
  stack: array of IPointer;
  openArrays: TPSList;
  values: TPSStackValues;

  function ResolvePointer(aVar: PPSVariantIFC): PPSVariantIFC;
  begin
    if (aVar <> nil) and (aVar.aType.BaseType = btPointer) then
    begin
      aVar.aType := Pointer(Pointer(IPointer(aVar.Dta) + PointerSize)^);
      aVar.Dta := Pointer(aVar.Dta^);
    end;
    Result := aVar;
  end;

  procedure AddToStack(const aData; aSize: Integer);
  var
    count: Integer;
  begin
    count := Length(stack);
    SetLength(stack, count + (aSize + 7) div 8);
    Move(aData, stack[count], aSize);
  end;

  procedure AddInRegisters(aData: Pointer; aSize: Integer; const aRegs: TPSValueRegisters);
  var
    I, ints, floats: Integer;
    parts: array [0..1] of IPointer;
  begin
    parts[0] := 0;
    parts[1] := 0;
    Move(aData^, parts, aSize);
    floats := 0;
    for I := 0 to aRegs.Count - 1 do
      Inc(floats, Ord(aRegs.IsFloat[I]));
    ints := aRegs.Count - floats;

    if (intsUsed + ints > Length(registers.Ints)) or (floatsUsed + floats > Length(registers.Floats)) then
      AddToStack(parts, aRegs.Count * 8)
    else
      for I := 0 to aRegs.Count - 1 do
        if aRegs.IsFloat[I] then
        begin
          Move(parts[I], registers.Floats[floatsUsed], 8);
          Inc(floatsUsed);
        end else
        begin
          registers.Ints[intsUsed] := parts[I];
          Inc(intsUsed);
        end;
  end;

  procedure AddPointer(aPointer: Pointer);
  const
    POINTER_REGISTERS: TPSValueRegisters = (Count: 1; IsFloat: (False, False));
  begin
    AddInRegisters(@aPointer, SizeOf(aPointer), POINTER_REGISTERS);
  end;

  function AddParam(aVar: PPSVariantIFC): Boolean;
  const
    METHOD_REGISTERS: TPSValueRegisters = (Count: 2; IsFloat: (False, False));
  var
    openArray: POpenArray;
    method: TMethod;
    regs: TPSValueRegisters;
    I: Integer;
  begin
    Result := False;
    if aVar = nil then
      Exit;

    if (aVar.aType.BaseType = btArray) and (Copy(aVar.aType.ExportName, 1, 10) = '!OPENARRAY') then
    begin
      aVar.Dta := values.GetAddress(aVar.Dta);
      openArray := CreateOpenArray(aVar.VarParam, Self, aVar);
      if openArray = nil then
        Exit;
      openArrays.Add(openArray);
      if openArray.FreeIt then // "array of const"
        for I := 0 to openArray.ItemCount - 1 do
          with PVarRec(IPointer(openArray.Data) + IPointer(I * SizeOf(TVarRec)))^ do
            if VType = vtVariant then
              VVariant := values.GetAddress(VVariant);
      AddPointer(openArray.Data);
      AddPointer(Pointer(IPointer(openArray.ItemCount - 1)));
    end else
    if aVar.VarParam then
    begin
      if aVar.aType.BaseType in [btProcPtr, btPointer] then
        Exit;
      AddPointer(values.GetAddress(aVar.Dta));
    end else
    if aVar.aType.BaseType = btProcPtr then
    begin
      method := MkMethod(Self, Cardinal(aVar.Dta^));
      AddInRegisters(@method, SizeOf(method), METHOD_REGISTERS);
    end else
    if (aVar.aType.BaseType = btPChar) and (Pointer(aVar.Dta^) = nil) then
      AddPointer(@EmptyPchar)
    else
      case ClassifyParam(aVar.aType, regs) of
        vkRegisters: AddInRegisters(aVar.Dta, aVar.aType.RealSize, regs);
        vkStack:     AddToStack(aVar.Dta^, aVar.aType.RealSize);
        vkAddress:   AddPointer(values.GetAddress(aVar.Dta));
      end;
    Result := True;
  end;

  procedure StoreResult(aData: Pointer; aKind: TPSValueKind; const aRegs: TPSValueRegisters);
  var
    I, ints, floats: Integer;
    parts: array [0..1] of IPointer;
  begin
    case aKind of
      vkRegisters:
        begin
          ints := 0;
          floats := 0;
          for I := 0 to aRegs.Count - 1 do
            if aRegs.IsFloat[I] then
            begin
              Move(registers.Floats[floats], parts[I], 8);
              Inc(floats);
            end else
            begin
              parts[I] := registers.Ints[ints];
              Inc(ints);
            end;
          Move(parts, aData^, res.aType.RealSize);
        end;
      vkX87:
        if res.aType.BaseType = btCurrency then
          Int64(aData^) := Round(registers.X87Result) // The x87 has the value times 10000, as an integer
        else
          tbtextended(aData^) := registers.X87Result;
    end;
  end;

var
  I: Integer;
  resKind: TPSValueKind;
  resRegs: TPSValueRegisters;
  resPlace: TPSValuePlace;
  isConstructor: Boolean;
begin
  Result := False;
  if Address = nil then
    Exit;

  // 64 and 128 are added to the calling convention for (virtual) constructors, which is register for all of them
  isConstructor := (Integer(CallingConv) and 64) <> 0;

  FillChar(registers, SizeOf(registers), 0);
  intsUsed := 0;
  floatsUsed := 0;
  stack := nil;
  resKind := vkRegisters;

  res := ResolvePointer(res);
  if res <> nil then
  begin
    if res.aType.BaseType in [btProcPtr, btPointer] then
      Exit;
    res.VarParam := True;
    resKind := ClassifyResult(res.aType, resRegs);
    registers.HasX87Result := Ord(resKind = vkX87);
  end;

  openArrays := TPSList.Create;
  values := TPSStackValues.Create(FStack);
  try
    if isConstructor then
    begin
      if not AddParam(ResolvePointer(Params[0])) then
        Exit;
      DisposePPSVariantIFC(Params[0]);
      Params.Delete(0);
    end;

    if _Self <> nil then
      AddPointer(_Self);

    if res <> nil then
    begin
      resPlace := values.GetPlace(res.Dta);
      if resKind = vkAddress then
        AddPointer(values.GetAddress(res.Dta));
    end;

    for I := 0 to Params.Count - 1 do
      if not AddParam(ResolvePointer(Params[I])) then
        Exit;

    if Odd(Length(stack)) then
      SetLength(stack, Length(stack) + 1);

    values.BeforeCall;
    SysVCall(Address, registers, Pointer(stack), Length(stack));

    // The stack can be somewhere else now
    if (res <> nil) and (values.GetData(resPlace) <> nil) then
      StoreResult(values.GetData(resPlace), resKind, resRegs);

    Result := True;
  finally
    for I := openArrays.Count - 1 downto 0 do
      DestroyOpenArray(Self, openArrays[I]);
    openArrays.Free;
    values.Free;
  end;
end;
