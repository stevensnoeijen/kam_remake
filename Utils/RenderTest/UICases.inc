// Body of a procedure that draws a case with the methods of TUI. Included twice, see RenderTest.lpr

  procedure DrawButtons;
  const
    STATES: array [0..5] of TKMButtonStateSet = ([], [bsOver], [bsDown], [bsDisabled], [bsOver, bsDown], [bsOver, bsDisabled]);
  var
    I: Integer;
  begin
    for I := 0 to High(STATES) do
    begin
      TUI.Write3DButton(5 + I * 41, 5,   36, 36, rxGui, SPRITE, $FF0080FF, STATES[I], bsGame);
      TUI.Write3DButton(4 + I * 41, 46,  37, 21, rxGui, SPRITE_MASK, $FF0080FF, STATES[I], bsGame, Odd(I)); // Thinner edges
      TUI.Write3DButton(5 + I * 41, 73,  39, 50, rxGuiMain, SPRITE_MASK, $FFFF4000, STATES[I], bsMenu, not Odd(I));
      TUI.Write3DButton(5 + I * 41, 128, 11, 9,  rxGui, 0, 0, STATES[I], bsMenu);
    end;
    TUI.Write3DButton(3, 145, 250, 30, rxGui, 0, 0, [], bsMenu);
    TUI.Write3DButton(7, 181, 181, 67, rxGui, SPRITE, 0, [bsDown], bsGame);
  end;

  procedure DrawBevels;
  const
    COLOR: TKMColor3f = (R: 0.8; G: 0.3; B: 0.1);
  var
    I: Integer;
  begin
    TUI.WriteBevel(5, 5, 100, 60);
    TUI.WriteBevel(50, 40, 150, 50); // Overlap
    TUI.WriteBevel(120, 5, 100, 30, 0, 0.3);
    TUI.WriteBevel(5, 100, 80, 40, COLOR);
    TUI.WriteBevel(70, 120, 120, 60, COLOR, 1, 1);
    TUI.WriteBevel(200, 100, 50, 50, 0.4, 0);
    for I := 0 to 7 do
      TUI.WriteBevel(10 + I * 20, 200, I, I + 2); // Down to nothing
  end;

  procedure DrawPictures;
  begin
    TUI.WritePicture(5, 5, 32, 32, [], rxGui, SPRITE);
    TUI.WritePicture(45, 5, 60, 40, [anLeft, anRight, anTop, anBottom], rxGui, SPRITE_MASK, True, $FF3060FF);
    TUI.WritePicture(110, 5, 60, 40, [anLeft, anTop], rxGui, SPRITE_MASK, False, $FF3060FF);
    TUI.WritePicture(175, 5, 60, 60, [anRight, anBottom], rxGui, SPRITE, False);
    TUI.WritePicture(5, 80, 32, 32, [], rxGui, SPRITE, True, 0, 0.4);
    TUI.WritePicture(45, 80, 32, 32, [], rxGui, SPRITE, True, 0, -0.4);
    TUI.WritePicture(85, 80, 64, 32, [anLeft, anRight], rxGui, SPRITE_MASK, True, $0000FF80, 0.3);
    TUI.WritePicture(160, 80, 64, 32, [anLeft, anRight], rxGui, SPRITE_MASK, True, $0000FF80, -0.3);
    TUI.WritePicture(5, 130, 32, 32, [], rxGui, 0); // There are no such pictures
    TUI.WritePicture(5, 130, 32, 32, [], rxGui, High(Word));
  end;

  procedure DrawBars;
  var
    marks: TList<Integer>;
  begin
    TUI.WritePercentBar(5, 5, 120, 20, 0.6, 0);
    TUI.WritePercentBar(130, 5, 120, 20, 0.6, 0.3);
    TUI.WritePercentBar(5, 30, 120, 11, 0.3, 0.6, $FF0000FF, $8000FFFF);
    TUI.WritePercentBar(130, 30, 101, 12, 1, 1);
    TUI.WritePercentBar(5, 50, 60, 20, 0, 0);

    marks := TList<Integer>.Create;
    try
      TUI.WriteReplayBar(5, 90, 245, 20, 600, 0, 1000, marks, $FFFF);
      marks.Add(1);
      marks.Add(333);
      marks.Add(700);
      marks.Add(1000);
      TUI.WriteReplayBar(5, 120, 245, 20, 600, 300, 1000, marks, $AAAA, 700);
      TUI.WriteReplayBar(5, 150, 245, 21, 200, 500, 1000, marks, $CCCC);
    finally
      marks.Free;
    end;
  end;

  procedure DrawUILines;
  var
    I: Integer;
    values: TKMCardinalArray;
  begin
    // Dashed lines of the chart go between the pixels
    TUI.WriteLine(10, 10, 240, 10, $80FFFFFF, $CCCC);
    TUI.WriteLine(10, 15, 10, 120, $80FFFFFF, $CCCC);
    TUI.WriteLine(20, 20, 120, 20, icWhite);
    TUI.WriteLine(120, 25, 20, 25, icWhite, $F0F0, 2);
    TUI.WriteLine(20.5, 30.5, 120.5, 30.5, $FF00FFFF, $FFFF, 1);
    TUI.WriteLine(25, 110, 25, 35, icWhite, $FFFF, 3);
    TUI.WriteLine(40, 40, 110, 75, $A000FF00);
    TUI.WriteLine(60, 110, 100, 35, $A00000FF, $F0F0, 2);

    for I := 0 to 5 do
      TUI.WriteOutline(130 + I * 20, 20 + I * 5, 15 + I, 30 - I, I, $A000C0FF);
    TUI.WriteOutline(130, 70, 1, 40, 1, icWhite); // Seam of the progress bar
    TUI.WriteOutline(140, 70, 2, 2, 1, icWhite);

    SetLength(values, 40);
    for I := 0 to High(values) do
      values[I] := I * I * 7 mod 100;
    TUI.WritePlot(10, 130, 110, 50, values, 110, $FF4080FF, 1);
    TUI.WritePlot(130, 130, 110, 50, values, 110, $A0FFFFFF, 2);
    TUI.WritePlot(10, 190, 230, 50, values, 110, $FF00FF80, 3);
  end;

  procedure DrawUIShapes;
  var
    I: Integer;
    points: TKMPointArray;
    pointsF: TKMPointFArray;
  begin
    TUI.WriteShape(5, 5, 60, 30, $80FF8000);
    TUI.WriteShape(40, 20, 60, 30, $800080FF, icWhite);
    for I := 0 to 9 do
      TUI.WriteCircle(12 + I * 24, 75, I + 1, $C000FF00 + Cardinal(I * 20));
    TUI.WriteCircle(200, 30, 25, $80FFFFFF);

    SetLength(points, 5);
    points[0] := KMPoint(20, 100);
    points[1] := KMPoint(100, 110);
    points[2] := KMPoint(115, 150);
    points[3] := KMPoint(60, 170);
    points[4] := KMPoint(10, 140);
    TUI.WritePolyShape(points, $80FF00FF);
    SetLength(pointsF, 4);
    pointsF[0] := KMPointF(130.5, 100.2);
    pointsF[1] := KMPointF(240.3, 105.7);
    pointsF[2] := KMPointF(220.1, 165.4);
    pointsF[3] := KMPointF(140.6, 150.9);
    TUI.WritePolyShape(pointsF, $FF30A0C0);

    TUI.WriteTextInShape('12', 60, 200, $FF00FFFF, icWhite);
    TUI.WriteTextInShape('3', 160, 200, $FF0000FF, icWhite, $80000000, '45', $FF804000, $FF00FF00);
  end;

  procedure DrawShadows;
  begin
    TUI.WriteShadow(20, 20, 80, 50, 12, $80000000);
    TUI.WriteShadow(140, 20, 80, 50, 6, $FF000000);
    TUI.WriteShadow(40, 110, 170, 100, 30, $C0402000);
  end;

  // Every font in every alignment. Line width of the aligned text is odd as well as even
  procedure DrawTexts;
  var
    F: TKMFont;
    top: Integer;
  begin
    for F := Low(TKMFont) to High(TKMFont) do
    begin
      top := 3 + Ord(F) * 31;
      TUI.WriteText(3, top, 0, 'Left 0123|Second', F, taLeft);
      TUI.WriteText(90, top, 75, 'Centered|text', F, taCenter, $FF80FFFF);
      TUI.WriteText(170, top, 83, 'Right|aligned', F, taRight, $80FFFFFF);
    end;
  end;

  procedure DrawMarkup;
  begin
    TUI.WriteText(5, 5, 0, 'Plain [$0080FF]orange[] plain [$00FF00][$FF0000]blue|next line', fntMetal, taLeft);
    TUI.WriteText(5, 45, 0, 'Ignored [$0080FF]color[]', fntGrey, taLeft, $FFFFFFFF, True);
    TUI.WriteText(5, 65, 0, 'Shown [$0080FF]color[]', fntGrey, taLeft, $FFFFFFFF, False, True);
    TUI.WriteText(5, 85, 0, 'End of|the line', fntOutline, taLeft, $FFFFFFFF, False, False, True);
    TUI.WriteText(5, 105, 0, 'Tab'#9'one'#9'two'#9'3|'#9'second line', fntArial, taLeft, $FFFFFFFF, False, False, False, 60);
    TUI.WriteText(5, 145, 70, 'This one is too wide for its area', fntMetal, taLeft); // Cut off
    TUI.WriteText(100, 145, 70, 'This one is too wide for its area', fntMetal, taCenter);
    TUI.WriteText(180, 145, 70, 'This one is too wide for its area', fntMetal, taRight);
    // Letters from several atlases
    TUI.WriteText(5, 170, 0, 'Latin '#$041F#$0440#$0438#$0432#$0435#$0442' '#$4E2D#$6587' abc '#$65E5#$672C' end', fntArial, taLeft);
    TUI.WriteText(5, 190, 0, 'Latin '#$041F#$0440#$0438#$0432#$0435#$0442' '#$4E2D#$6587' abc '#$65E5#$672C' end', fntMetal, taLeft, $FFFF8040);

    DBG_SHOW_TEXT_OUTLINES := True;
    TUI.WriteText(5, 215, 70, 'Left|a', fntGame, taLeft);
    TUI.WriteText(85, 215, 70, 'Center|a', fntGame, taCenter);
    TUI.WriteText(165, 215, 70, 'Right|a', fntGame, taRight);
    DBG_SHOW_TEXT_OUTLINES := False;
  end;

  // Same as TKMMinimapView does
  procedure DrawMinimap;
  const
    X: array [0..3] of Integer = (60, 150, 90, 180);
    Y: array [0..3] of Integer = (70, 60, 170, 190);
  var
    I: Integer;
    texture: TTexture;
  begin
    texture.Tex := TexColor;
    texture.U := 0.75; // Map does not fill the whole texture
    texture.V := 0.625;
    TUI.WriteBevel(10, 10, 236, 236);
    TUI.WriteTexture(32, 48, 192, 160, texture, icWhite);
    TUI.WriteTexture(190, 15, 48, 40, texture, $80FF80FF); // No edges of texels right in the centers of pixels
    TUI.WritePicture(120, 120, 0, 0, [], rxGui, SPRITE_MASK, True, $FF00FFFF, 0.5);
    TUI.WriteOutline(70, 80, 90, 60, 1, icWhite);
    TUI.WriteLine(40, 200, 40, 100, icWhite);
    TUI.WriteLine(39, 100, 110, 100, icWhite);
    TUI.WriteLine(X[0], Y[0], X[3], Y[3], icWhite);
    for I := 0 to High(X) do
      TUI.WriteCircle(X[I], Y[I], 8, $FF0000FF + Cardinal(I * $4000));
    for I := 0 to High(X) do
      TUI.WriteText(X[I], Y[I] - 6, 0, IntToStr(I + 1), fntOutline, taCenter);
  end;

  // Parts of the lists and scroll panels that do not fit
  procedure DrawCutouts;
  var
    I: Integer;
  begin
    TUI.SetupClipY(20, 120);
    for I := 0 to 5 do
    begin
      TUI.WriteBevel(10, 10 + I * 22, 100, 20);
      TUI.WriteText(15, 12 + I * 22, 60, 'Item number ' + IntToStr(I), fntGrey, taLeft); // Has its own one along the X
    end;
    TUI.WriteOutline(12, 98, 90, 40, 1, $FF00FFFF);
    TUI.WriteShape(5, 5, 20, 200, $4000FF00);
    TUI.ReleaseClipY;

    TUI.SetupClipX(130, 210);
    TUI.SetupClipY(30, 110);
    TUI.Write3DButton(115, 20, 60, 40, rxGui, SPRITE_MASK, $FF0000FF, [bsOver], bsMenu);
    TUI.WritePicture(190, 90, 32, 32, [], rxGui, SPRITE);
    TUI.WriteShadow(150, 70, 30, 20, 10, $FF000000);
    TUI.WriteLine(100.5, 65.5, 240.5, 65.5, icWhite);
    TUI.WritePercentBar(180, 40, 60, 12, 0.5, 0.2);
    TUI.ReleaseClipY;
    TUI.WriteCircle(210, 150, 20, icWhite);
    TUI.ReleaseClipX;

    TUI.WriteText(5, 170, 0, 'Not clipped', fntMetal, taLeft);
    TUI.WriteBevel(100, 170, 150, 40);
  end;

begin
  case aCase of
    ucButtons:  DrawButtons;
    ucBevels:   DrawBevels;
    ucPictures: DrawPictures;
    ucBars:     DrawBars;
    ucLines:    DrawUILines;
    ucShapes:   DrawUIShapes;
    ucShadows:  DrawShadows;
    ucTexts:    DrawTexts;
    ucMarkup:   DrawMarkup;
    ucMinimap:  DrawMinimap;
    ucCutouts:  DrawCutouts;
  end;
end;
