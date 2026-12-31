{ KaM Remake: calls from the game to a script through a method pointer (TPSExec.GetProcAsMethodN), f.e. script events.
  For 64-bit FPC 3.2.2 on everything but Windows, see README.md

  MyAllMethodsHandler is the code of all these methods. "Self" is not an object, but the PScriptMethodInfo made by MkMethod.
  The handler saves the registers which can have parameters, HandleScriptMethod reads the parameters according to the
  declaration of the script procedure and runs it }

{$IFDEF CPUAARCH64}
type
  // Same as in x64sysv.inc, for the registers of AArch64. The assembler code uses the offsets
  TPSCallRegisters = packed record
    Ints: array [0..7] of IPointer;  //  0: X0..X7. Result: X0, X1
    ResultAddress: Pointer;          // 64: X8
    Stack: Pointer;                  // 72: first parameter on the stack
    Floats: array [0..7] of Double;  // 80: D0..D7. Result: D0. Singles are in the lower half
  end;                               // 144

  TPSValueKind = (vkRegisters, vkStack, vkAddress, vkX87);

  TPSValueRegisters = record
    Count: Integer;
    IsFloat: array [0..1] of Boolean;
  end;


// How FPC passes a parameter by value. See README.md of pascalscript_arm64 for the types which are not handled
function ClassifyParam(aType: TPSTypeRec; out aRegisters: TPSValueRegisters): TPSValueKind;
begin
  Result := vkRegisters;
  aRegisters.Count := 1;
  aRegisters.IsFloat[0] := aType.BaseType in [btSingle, btDouble, btExtended]; // Extended is the same as Double
  aRegisters.IsFloat[1] := False;
  case aType.BaseType of
    btVariant:
      Result := vkAddress;
    btSet, btStaticArray, btRecord:
      if aType.RealSize > 16 then
        Result := vkAddress
      else
        aRegisters.Count := (aType.RealSize + 7) div 8;
  end;
end;


// How FPC returns a function result
function ClassifyResult(aType: TPSTypeRec; out aRegisters: TPSValueRegisters): TPSValueKind;
begin
  Result := ClassifyParam(aType, aRegisters);
  if IsManagedResult(aType) then
    Result := vkAddress;
end;
{$ENDIF}


procedure HandleScriptMethod(var aRegisters: TPSCallRegisters);
var
  intsUsed, floatsUsed: Integer;
  stack: Pointer;

  function NextFromStack(aSize: Integer): Pointer;
  begin
    Result := stack;
    Inc(PByte(stack), (aSize + 7) and not 7);
  end;

  // Returns the address of the value, which is in aBuffer when it comes from registers
  function NextInRegisters(const aRegs: TPSValueRegisters; var aBuffer: array of IPointer): Pointer;
  var
    I, ints, floats: Integer;
  begin
    floats := 0;
    for I := 0 to aRegs.Count - 1 do
      Inc(floats, Ord(aRegs.IsFloat[I]));
    ints := aRegs.Count - floats;

    if (intsUsed + ints > Length(aRegisters.Ints)) or (floatsUsed + floats > Length(aRegisters.Floats)) then
    begin
      {$IFDEF CPUAARCH64}
      // The registers which are left are not used anymore, on x86_64 they still are
      if ints > 0 then
        intsUsed := Length(aRegisters.Ints)
      else
        floatsUsed := Length(aRegisters.Floats);
      {$ENDIF}
      Exit(NextFromStack(aRegs.Count * 8));
    end;

    for I := 0 to aRegs.Count - 1 do
      if aRegs.IsFloat[I] then
      begin
        Move(aRegisters.Floats[floatsUsed], aBuffer[I], 8);
        Inc(floatsUsed);
      end else
      begin
        aBuffer[I] := aRegisters.Ints[intsUsed];
        Inc(intsUsed);
      end;
    Result := @aBuffer[0];
  end;

  function NextPointer: Pointer;
  const
    POINTER_REGISTERS: TPSValueRegisters = (Count: 1; IsFloat: (False, False));
  var
    buffer: array [0..1] of IPointer;
  begin
    Result := PPointer(NextInRegisters(POINTER_REGISTERS, buffer))^;
  end;

  procedure StoreResult(aData: Pointer; aType: TPSTypeRec; aKind: TPSValueKind; const aRegs: TPSValueRegisters; aAddress: Pointer);
  var
    I, ints, floats: Integer;
    parts: array [0..1] of IPointer;
  begin
    case aKind of
      vkAddress:
        CopyArrayContents(aAddress, aData, 1, aType);
      vkRegisters:
        begin
          parts[0] := 0;
          parts[1] := 0;
          Move(aData^, parts, aType.RealSize);
          ints := 0;
          floats := 0;
          for I := 0 to aRegs.Count - 1 do
            if aRegs.IsFloat[I] then
            begin
              Move(parts[I], aRegisters.Floats[floats], 8);
              Inc(floats);
            end else
            begin
              aRegisters.Ints[ints] := parts[I];
              Inc(ints);
            end;
        end;
      {$IFDEF CPUX86_64}
      vkX87:
        begin
          aRegisters.HasX87Result := 1;
          if aType.BaseType = btCurrency then
            aRegisters.X87Result := Int64(aData^) // The x87 has the value times 10000, as an integer
          else
            aRegisters.X87Result := tbtextended(aData^);
        end;
      {$ENDIF}
    end;
  end;

var
  exec: TPSExec;
  procNo: Cardinal;
  decl, param: tbtString;
  params: TPSList;
  res, value: PIFVariant;
  resType, paramType: TPSTypeRec;
  resKind: TPSValueKind;
  resRegs, regs: TPSValueRegisters;
  resAddress, data: Pointer;
  buffer: array [0..1] of IPointer;
  handler: TPSExceptionHandler;
  exObject: TObject;
  I: Integer;
begin
  exec := PScriptMethodInfo(aRegisters.Ints[0]).Se;
  procNo := PScriptMethodInfo(aRegisters.Ints[0]).ProcNo;
  intsUsed := 1;
  floatsUsed := 0;
  stack := aRegisters.Stack;

  // Type number of the result, then a modifier with the type number for every parameter
  decl := TPSInternalProcRec(exec.FProcs[procNo]).ExportDecl;

  params := TPSList.Create;
  try
    resType := nil;
    resKind := vkRegisters;
    resAddress := nil;
    param := grfw(decl);
    if param <> '-1' then
    begin
      resType := exec.GetTypeNo(StrToInt(param));
      resKind := ClassifyResult(resType, resRegs);
      if resKind = vkAddress then
        {$IFDEF CPUAARCH64}
        if not IsManagedResult(resType) then
          resAddress := aRegisters.ResultAddress
        else
        {$ENDIF}
          resAddress := NextPointer;
    end;

    // The script wants them in reverse order
    while decl <> '' do
    begin
      param := grfw(decl);
      paramType := exec.GetTypeNo(StrToInt(Copy(param, 2, Length(param) - 1)));
      if CharInSet(param[1], ['%', '!']) then
      begin
        value := CreateHeapVariant(exec.FindType2(btPointer));
        PPSVariantPointer(value).DestType := paramType;
        PPSVariantPointer(value).DataDest := NextPointer;
      end else
      begin
        if paramType.BaseType in [btProcPtr, btPointer] then
          raise EPSException.Create('Unsupported parameter type of a script procedure', exec, procNo, 0);
        data := nil;
        case ClassifyParam(paramType, regs) of
          vkRegisters: data := NextInRegisters(regs, buffer);
          vkStack:     data := NextFromStack(paramType.RealSize);
          vkAddress:   data := NextPointer;
        end;
        value := CreateHeapVariant(paramType);
        CopyArrayContents(@PPSVariantData(value).Data, data, 1, paramType);
      end;
      params.Add(value);
    end;
    for I := 0 to params.Count div 2 - 1 do
    begin
      data := params[I];
      params[I] := params[params.Count - 1 - I];
      params[params.Count - 1 - I] := data;
    end;

    // Not the variable of the caller, that can have anything in it
    res := nil;
    if resType <> nil then
    begin
      res := CreateHeapVariant(resType);
      params.Add(res);
    end;

    // Stops an exception in the script here, the "except" blocks of the script which called the game are not for us
    handler := TPSExceptionHandler.Create;
    handler.FinallyOffset := InvalidVal;
    handler.ExceptOffset := InvalidVal;
    handler.Finally2Offset := InvalidVal;
    handler.EndOfBlock := InvalidVal;
    handler.CurrProc := nil;
    handler.BasePtr := exec.FCurrStackBase;
    handler.StackSize := exec.FStack.Count;
    I := exec.FExceptionStack.Add(handler);
    exec.RunProc(params, procNo);
    if exec.FExceptionStack[I] = handler then
    begin
      exec.FExceptionStack.Remove(handler);
      handler.Free;
    end;

    if (res <> nil) and (exec.ExEx = erNoError) then
      StoreResult(@PPSVariantData(res).Data, resType, resKind, resRegs, resAddress);
  finally
    for I := 0 to params.Count - 1 do
      DestroyHeapVariant(params[I]);
    params.Free;
  end;

  if exec.ExEx <> erNoError then
  begin
    if exec.ExObject <> nil then
    begin
      exObject := exec.ExObject;
      exec.ExObject := nil;
      raise exObject;
    end;
    raise EPSException.Create(PSErrorToString(exec.ExceptionCode, exec.ExceptionString), exec, exec.ExProc, exec.ExPos);
  end;
end;


{$IFDEF CPUX86_64}
procedure MyAllMethodsHandler; assembler; nostackframe;
asm
  push rbp
  mov rbp, rsp
  sub rsp, 144
  mov [rsp], rdi
  mov [rsp + 8], rsi
  mov [rsp + 16], rdx
  mov [rsp + 24], rcx
  mov [rsp + 32], r8
  mov [rsp + 40], r9
  movq [rsp + 48], xmm0
  movq [rsp + 56], xmm1
  movq [rsp + 64], xmm2
  movq [rsp + 72], xmm3
  movq [rsp + 80], xmm4
  movq [rsp + 88], xmm5
  movq [rsp + 96], xmm6
  movq [rsp + 104], xmm7
  mov rax, rbp
  add rax, 16
  mov [rsp + 112], rax
  mov qword ptr [rsp + 120], 0

  mov rdi, rsp
  call HandleScriptMethod

  cmp qword ptr [rsp + 120], 0
  je @NoX87
  fld tbyte ptr [rsp + 128]
@NoX87:
  mov rax, [rsp]
  mov rdx, [rsp + 8]
  movq xmm0, [rsp + 48]
  movq xmm1, [rsp + 56]
  leave
end;
{$ENDIF}

{$IFDEF CPUAARCH64}
procedure MyAllMethodsHandler; assembler; nostackframe;
asm
  stp x29, x30, [sp, #-160]!
  mov x29, sp
  stp x0, x1, [sp, #16]
  stp x2, x3, [sp, #32]
  stp x4, x5, [sp, #48]
  stp x6, x7, [sp, #64]
  add x9, sp, #160
  stp x8, x9, [sp, #80]
  stp d0, d1, [sp, #96]
  stp d2, d3, [sp, #112]
  stp d4, d5, [sp, #128]
  stp d6, d7, [sp, #144]

  add x0, sp, #16
  bl HandleScriptMethod

  ldp x0, x1, [sp, #16]
  ldr d0, [sp, #96]
  ldp x29, x30, [sp], #160
end;
{$ENDIF}
