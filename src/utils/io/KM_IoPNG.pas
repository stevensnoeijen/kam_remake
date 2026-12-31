unit KM_IoPNG;
{$I KaM_Remake.inc}
// Delphi uses PNGImage, FPC on Windows uses BGRABitmap, FPC elsewhere uses the FPC fcl-image units
// (the bundled BGRABitmap does not compile with Lazarus 3.0 on Unix)
{$IFDEF FPC}
  {$IFDEF MSWINDOWS} {$DEFINE USE_BGRA} {$ELSE} {$DEFINE USE_FCLIMAGE} {$ENDIF}
{$ENDIF}
interface
uses
  KM_CommonTypes,
  {$IFDEF WDC} PNGImage; {$ENDIF}
  {$IFDEF USE_BGRA} BGRABitmap, BGRABitmapTypes; {$ENDIF}
  {$IFDEF USE_FCLIMAGE} FPImage, FPReadPNG, FPWritePNG; {$ENDIF}


  procedure SaveToPng(aWidth, aHeight: Word; const aPixelData: TKMCardinalArray; const aFilename: UnicodeString);
  procedure LoadFromPng(const aFile: UnicodeString; var aWidth, aHeight: Word; var aPixelData: TKMCardinalArray);


implementation
uses
  SysUtils;


procedure SaveToPng(aWidth, aHeight: Word; const aPixelData: TKMCardinalArray; const aFilename: UnicodeString);
var
  {$IFDEF WDC} Png: PNGImage.TPngImage; {$ENDIF}
  {$IFDEF USE_BGRA} Png: TBGRABitmap; {$ENDIF}
  {$IFDEF USE_FCLIMAGE}
  Png: TFPMemoryImage;
  Writer: TFPWriterPNG;
  C: TFPColor;
  {$ENDIF}
  I, K: Integer;
  T: Cardinal;
begin
  ForceDirectories(ExtractFilePath(aFilename));

  {$IFDEF WDC}
    Png := TPngImage.CreateBlank(COLOR_RGBALPHA, 8, aWidth, aHeight);
    try
      for I := 0 to aHeight - 1 do
      for K := 0 to aWidth - 1 do
      begin
        T := aPixelData[I * aWidth + K];
        Png.Canvas.Pixels[K, I] := T and $FFFFFF; //Ignore alpha
        Png.AlphaScanline[I]^[K] := T shr 24; //Alpha
      end;

      Png.SaveToFile(aFilename);
    finally
      Png.Free;
    end;
  {$ENDIF}
  {$IFDEF USE_BGRA}
    Png := TBGRABitmap.Create(aWidth, aHeight, BGRABlack);
    try
      for I := 0 to aHeight - 1 do
      for K := 0 to aWidth - 1 do
      begin
        T := aPixelData[I * aWidth + K];
        //I can't figure out how to get transparency to save in PNGs, so for now everything is opaque
        Png.CanvasBGRA.Pixels[K,I] := T and $FFFFFF;
        Png.AlphaPixel(K, I, 255);
      end;

      Png.SaveToFile(aFilename);
    finally
      Png.Free;
    end;
  {$ENDIF}
  {$IFDEF USE_FCLIMAGE}
    Png := TFPMemoryImage.Create(aWidth, aHeight);
    Writer := TFPWriterPNG.Create;
    try
      //Alpha is ignored, same as with BGRABitmap
      Writer.UseAlpha := False;
      Writer.WordSized := False;

      for I := 0 to aHeight - 1 do
      for K := 0 to aWidth - 1 do
      begin
        T := aPixelData[I * aWidth + K];
        C.Red := (T and $FF) * $101;
        C.Green := ((T shr 8) and $FF) * $101;
        C.Blue := ((T shr 16) and $FF) * $101;
        C.Alpha := alphaOpaque;
        Png.Colors[K, I] := C;
      end;

      Png.SaveToFile(aFilename, Writer);
    finally
      Writer.Free;
      Png.Free;
    end;
  {$ENDIF}
end;


procedure LoadFromPng(const aFile: UnicodeString; var aWidth, aHeight: Word; var aPixelData: TKMCardinalArray);
var
  {$IFDEF WDC}
  Png: TPngImage;
  T: Byte;
  {$ENDIF}
  {$IFDEF USE_BGRA}
  Png: TBGRABitmap;
  {$ENDIF}
  {$IFDEF USE_FCLIMAGE}
  Png: TFPMemoryImage;
  C: TFPColor;
  {$ENDIF}
  I, K: Integer;
begin
  {$IFDEF WDC}
    Png := TPngImage.Create;
    Png.LoadFromFile(aFile);

    aWidth := Png.Width;
    aHeight := Png.Height;
    SetLength(aPixelData, Png.Width * Png.Height);

    //There are ways to process PNG transparency
    case Png.TransparencyMode of
      ptmNone:
        for K:=0 to Png.Height-1 do for I:=0 to Png.Width-1 do
          aPixelData[K * Png.Width + I] := cardinal(Png.Pixels[I,K]) or $FF000000;
      ptmBit:
        begin
          T := 0;
          if TChunktRNS(Png.Chunks.ItemFromClass(TChunktRNS)).DataSize > 0 then
            T := TChunktRNS(Png.Chunks.ItemFromClass(TChunktRNS)).PaletteValues[0]; //We don't handle multi-transparent palettes yet
          for K := 0 to Png.Height - 1 do for I := 0 to Png.Width - 1 do
            if PByteArray(Png.Scanline[K])^[I] = T then
              aPixelData[K * Png.Width + I] := cardinal(Png.Pixels[I,K]) and $FFFFFF //avoid black edging
            else
              aPixelData[K * Png.Width + I] := cardinal(Png.Pixels[I,K]) or $FF000000;
        end;
      ptmPartial:
        for K := 0 to Png.Height - 1 do for I := 0 to Png.Width - 1 do
        begin
          T := Png.AlphaScanline[K]^[I];
          aPixelData[K * Png.Width + I] := cardinal(Png.Pixels[I,K]) or (T shl 24);
        end;
      else
        raise Exception.Create('Unknown PNG transparency mode');
    end;

    Png.Free;
  {$ENDIF}
  {$IFDEF USE_BGRA}
    Png := TBGRABitmap.Create(aFile);

    aWidth := Png.Width;
    aHeight := Png.Height;
    SetLength(aPixelData, Png.Width * Png.Height);

    for K:=0 to Png.Height-1 do for I:=0 to Png.Width-1 do
      aPixelData[K * Png.Width + I] := cardinal(Png.GetPixel(I,K).red) or (cardinal(Png.GetPixel(I,K).green) shl 8) or
                                      (cardinal(Png.GetPixel(I,K).blue) shl 16) or (cardinal(Png.GetPixel(I,K).alpha) shl 24);

    Png.Free;
  {$ENDIF}
  {$IFDEF USE_FCLIMAGE}
    Png := TFPMemoryImage.Create(0, 0);
    try
      Png.LoadFromFile(aFile);

      aWidth := Png.Width;
      aHeight := Png.Height;
      SetLength(aPixelData, Png.Width * Png.Height);

      for K := 0 to Png.Height - 1 do
      for I := 0 to Png.Width - 1 do
      begin
        C := Png.Colors[I, K];
        aPixelData[K * Png.Width + I] := Cardinal(C.Red shr 8) or (Cardinal(C.Green shr 8) shl 8) or
                                         (Cardinal(C.Blue shr 8) shl 16) or (Cardinal(C.Alpha shr 8) shl 24);
      end;
    finally
      Png.Free;
    end;
  {$ENDIF}
end;


end.
