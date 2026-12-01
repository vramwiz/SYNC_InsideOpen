program InsideOpen_HostCheck;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 本番AUF2の登録と合成用アルファ、全種類の開く向き、設定の反映をホスト代役で検査する。

{$APPTYPE CONSOLE}
{$POINTERMATH ON}

uses
  System.SysUtils, System.Types, System.Diagnostics, Winapi.Windows, Vcl.Graphics,
  Vcl.Imaging.pngimage,
  AviUtl2FilterTypes in '..\Source\Lib\AviUtl2FilterTypes.pas';

type
  TGetTable = function: PFILTER_PLUGIN_TABLE; cdecl;
  TInitialize = function(Version: Cardinal): Byte; cdecl;
  TRequired = function: Cardinal; cdecl;
  TUninitialize = procedure; cdecl;
  TPixels = TArray<TPIXEL_RGBA>;
  PItem = ^TItem;
  TItem = record ItemType, Name: PWideChar end;
  POptions = ^TOptions;
  TOptions = array[0..31] of TFILTER_ITEM_SELECT_ITEM;
  TCounts = record Total, Left, Right, Top, Bottom: Integer end;

const
  TestW = 240;
  TestH = 135;
  KindCount = 11;
  OvenKind = 8;
  DrumKind = KindCount - 1;

var
  Table: PFILTER_PLUGIN_TABLE;
  Kind, BodyMaterial, LidMaterial: PFILTER_ITEM_SELECT;
  Delay, Duration, Darkness, Depth, Opening, OpenAmount, WallRange: PFILTER_ITEM_TRACK;
  BodyTrim, BodyInside, LidTrim, LidInside: PFILTER_ITEM_COLOR;
  Video: TFILTER_PROC_VIDEO;
  Scene: TSCENE_INFO;
  Obj: TOBJECT_INFO;
  Captured: TPixels;
  SetCount, GetCount: Integer;

procedure Check(Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

procedure GetImage(Buffer: PPIXEL_RGBA); cdecl;
begin
  Inc(GetCount);
end;

procedure SetImage(Buffer: PPIXEL_RGBA; Width, Height: Integer); cdecl;
begin
  Inc(SetCount);
  Check((Width = Scene.Width) and (Height = Scene.Height), 'Unexpected dimensions');
  SetLength(Captured, Width * Height);
  Move(Buffer^, Captured[0], Length(Captured) * SizeOf(TPIXEL_RGBA));
end;

function Render(Seconds: Double): TPixels;
var
  Before: Integer;
begin
  Obj.Time := Seconds;
  Before := SetCount;
  Check(Table^.Func_Proc_Video(@Video) = 1,
    Format('Render callback failed: kind %d, time %.4f', [Kind^.Value, Seconds]));
  Check((SetCount = Before + 1) and (GetCount = 0), 'Image callback contract');
  Result := Copy(Captured);
end;

function Same(const A, B: TPixels): Boolean;
begin
  Result := (Length(A) = Length(B)) and CompareMem(@A[0], @B[0], Length(A) * 4);
end;

function Transparent(const Image: TPixels): TCounts;
var
  X, Y: Integer;
begin
  Result := Default(TCounts);
  for Y := 0 to Scene.Height - 1 do
    for X := 0 to Scene.Width - 1 do
      if Image[Y * Scene.Width + X].A = 0 then
      begin
        Inc(Result.Total);
        if X < Scene.Width div 2 then Inc(Result.Left) else Inc(Result.Right);
        if Y < Scene.Height div 2 then Inc(Result.Top) else Inc(Result.Bottom);
      end;
end;

function Brightness(const Image: TPixels): Int64;
var
  Pixel: TPIXEL_RGBA;
begin
  Result := 0;
  for Pixel in Image do
    Inc(Result, (Pixel.R + Pixel.G + Pixel.B) * Pixel.A);
end;

procedure CheckOpaque(const Image: TPixels; const MessageText: string);
var
  I: Integer;
begin
  for I := 0 to High(Image) do
    if Image[I].A <> 255 then
      raise Exception.CreateFmt('%s at %d,%d', [MessageText, I mod Scene.Width,
        I div Scene.Width]);
end;

function FindItem(const Name, ItemType: string): Pointer;
var
  Items: PPointer;
begin
  Items := PPointer(Table^.Items);
  while Items^ <> nil do
  begin
    if (string(PItem(Items^)^.Name) = Name) and
      (string(PItem(Items^)^.ItemType) = ItemType) then Exit(Items^);
    Inc(Items);
  end;
  raise Exception.Create('Missing item ' + Name);
end;

procedure FindControls;
var
  I: Integer;
begin
  Kind := FindItem('種類', 'select');
  for I := 0 to KindCount - 1 do
    Check((POptions(Kind^.List)^[I].Name <> nil) and
      (POptions(Kind^.List)^[I].Value = I), 'Kind options');
  Check(POptions(Kind^.List)^[KindCount].Name = nil, 'Kind terminator');
  Check(string(POptions(Kind^.List)^[DrumKind].Name) = '洗濯機',
    'Washer display name');
  BodyMaterial := FindItem('本体の材質', 'select');
  LidMaterial := FindItem('蓋・扉の材質', 'select');
  BodyTrim := FindItem('本体外側の色', 'color');
  BodyInside := FindItem('本体内側の色', 'color');
  LidTrim := FindItem('蓋・扉外側の色', 'color');
  LidInside := FindItem('蓋・扉内側の色', 'color');
  WallRange := FindItem('内側の表示範囲', 'track');
  Depth := FindItem('奥行き', 'track');
  Opening := FindItem('開口部の大きさ', 'track');
  OpenAmount := FindItem('開き具合', 'track');
  Darkness := FindItem('内部の暗さ', 'track');
  Delay := FindItem('演出開始までの時間', 'track');
  Duration := FindItem('開くのにかかる時間', 'track');
end;

procedure AddPreview(Bitmap: TBitmap; const Image: TPixels; Step: Integer);
var
  Y, X, Left, Top, Back: Integer;
  Row: PByte;
  P: TPIXEL_RGBA;
begin
  Left := (Kind^.Value mod 2) * (TestW * 3 + 8) + Step * TestW;
  Top := (Kind^.Value div 2) * (TestH + 26);
  if Step = 0 then
    Bitmap.Canvas.TextOut(Left + 4, Top + 4, POptions(Kind^.List)^[Kind^.Value].Name);
  Inc(Top, 24);
  for Y := 0 to TestH - 1 do
  begin
    Row := PByte(Bitmap.ScanLine[Top + Y]) + Left * 3;
    for X := 0 to TestW - 1 do
    begin
      P := Image[Y * TestW + X];
      Back := 112 + 25 * ((X div 13 + Y div 13) mod 2);
      Row[0] := (P.B * P.A + Back * (255 - P.A)) div 255;
      Row[1] := (P.G * P.A + Back * (255 - P.A)) div 255;
      Row[2] := (P.R * P.A + Back * (255 - P.A)) div 255;
      Inc(Row, 3);
    end;
  end;
end;

procedure CheckKinds(Bitmap: TBitmap);
var
  K, Other: Integer;
  Closed, Moving, Open: TPixels;
  Opens: array[0..KindCount - 1] of TPixels;
  Middle, Final: TCounts;
  Start, MidTime, EndTime: Double;
begin
  Start := Delay^.Value;
  MidTime := Start + Duration^.Value * 0.38;
  EndTime := Start + Duration^.Value;
  for K := 0 to KindCount - 1 do
  begin
    Kind^.Value := K;
    Closed := Render(0);
    CheckOpaque(Closed, Format('Closed alpha for kind %d', [K]));
    Check(Same(Closed, Render(Start)), 'Delay boundary');
    Check(Brightness(Closed) > 0, 'Closed black');
    Moving := Render(MidTime);
    Open := Render(EndTime);
    Middle := Transparent(Moving);
    Final := Transparent(Open);
    Check((Middle.Total > 50) and (Final.Total > Middle.Total),
      Format('Motion transparency for kind %d: %d -> %d', [K, Middle.Total, Final.Total]));
    case K of
      0, 1, 2, 3, 5: Check(Middle.Bottom > Middle.Top * 2, 'Top opening ' + IntToStr(K));
      6, DrumKind: Check(Middle.Left > Middle.Right * 2, 'Right-moving opening ' + IntToStr(K));
      7, 9: Check(Middle.Right > Middle.Left * 2, 'Left hinge ' + IntToStr(K));
      OvenKind: Check(Middle.Top > Middle.Bottom * 2, 'Bottom hinge');
    end;
    Check(Open[(Scene.Height div 2) * Scene.Width + Scene.Width div 2].A = 0, 'Open center');
    Check((Open[0].A = 255) and (Open[High(Open)].A = 255), 'Inside walls at frame edge');
    Check(Same(Open, Render(EndTime + 400)), 'Open state must persist');
    Check(Same(Moving, Render(MidTime)), 'Out-of-order render changed');
    for Other := 0 to K - 1 do
      Check(not Same(Opens[Other], Open), 'Kinds share identical open frames');
    Opens[K] := Open;
    if Bitmap <> nil then
    begin
      AddPreview(Bitmap, Closed, 0);
      AddPreview(Bitmap, Moving, 1);
      AddPreview(Bitmap, Open, 2);
    end;
    Writeln(Format('Kind %d: open area %d%%', [K, Final.Total * 100 div Length(Open)]));
  end;
end;

procedure CheckSettings;
var
  A, B: TPixels;
  C: PFILTER_ITEM_COLOR;
  Track: PFILTER_ITEM_TRACK;
  Prior: Double;
  I: Integer;
  Selectors: array[0..1] of PFILTER_ITEM_SELECT;
  Colors: array[0..3] of PFILTER_ITEM_COLOR;
  Geometry: array[0..1] of PFILTER_ITEM_TRACK;
begin
  Kind^.Value := 0;
  A := Render(0.88);
  Selectors[0] := BodyMaterial;
  Selectors[1] := LidMaterial;
  for I := 0 to High(Selectors) do
  begin
    Selectors[I]^.Value := 5;
    Check(Same(A, Render(0.88)), 'Incompatible material fallback');
    Selectors[I]^.Value := I + 1;
    Check(not Same(A, Render(0.88)), 'Compatible material had no effect');
    Selectors[I]^.Value := 0;
  end;
  Colors[0] := BodyTrim;
  Colors[1] := BodyInside;
  Colors[2] := LidTrim;
  Colors[3] := LidInside;
  for C in Colors do
  begin
    C^.R := 36;
    Check(not Same(A, Render(0.88)), 'Color had no effect');
    C^.R := 255;
  end;
  Geometry[0] := Depth;
  Geometry[1] := WallRange;
  for Track in Geometry do
  begin
    Prior := Track^.Value;
    Track^.Value := 0;
    Check(not Same(A, Render(0.88)), 'Wall control had no effect');
    Track^.Value := Prior;
  end;
  A := Render(10);
  Prior := Opening^.Value;
  Opening^.Value := Opening^.S;
  Check(Transparent(Render(10)).Total < Transparent(A).Total, 'Opening size');
  Opening^.Value := Prior;
  Prior := Darkness^.Value;
  Darkness^.Value := Darkness^.E;
  B := Render(10);
  Check((Brightness(B) > 0) and (Brightness(B) < Brightness(A)), 'Darkness range');
  Check(Transparent(A).Total = Transparent(B).Total, 'Darkness changed alpha');
  Darkness^.Value := Prior;
  Prior := Duration^.Value;
  Duration^.Value := 0;
  CheckOpaque(Render(Delay^.Value - 0.001), 'Instant before delay');
  Check(Same(A, Render(Delay^.Value)), 'Instant opening');
  Duration^.Value := Prior;
end;

procedure CheckCardboard;
var
  Closed, Moving: TPixels;
  X, Y, Value, Lowest, Highest: Integer;
  EarlyTime: Double;
begin
  Kind^.Value := 4;
  Closed := Render(0);
  Lowest := 255;
  Highest := 0;
  for Y := Scene.Height * 3 div 10 to Scene.Height * 4 div 10 do
    for X := Scene.Width div 5 to Scene.Width * 4 div 5 do
    begin
      Value := Closed[Y * Scene.Width + X].R;
      if Value < Lowest then Lowest := Value;
      if Value > Highest then Highest := Value;
    end;
  Check((Highest > Lowest) and (Highest - Lowest <= 13),
    'Cardboard face should have low-contrast paper texture');

  EarlyTime := Delay^.Value + Duration^.Value * 0.23;
  Moving := Render(EarlyTime);
  Check((Moving[(Scene.Height div 2) * Scene.Width + Scene.Width * 3 div 8].A = 0) and
    (Moving[(Scene.Height * 3 div 8) * Scene.Width + Scene.Width div 2].A = 255),
    'Landscape cardboard opens first along the top and bottom folds');
  Scene.Width := TestH;
  Scene.Height := TestW;
  CheckOpaque(Render(0), 'Portrait cardboard closed');
  Moving := Render(EarlyTime);
  Check((Moving[(Scene.Height * 3 div 8) * Scene.Width + Scene.Width div 2].A = 0) and
    (Moving[(Scene.Height div 2) * Scene.Width + Scene.Width * 3 div 8].A = 255),
    'Portrait cardboard opens first along the left and right folds');
  Scene.Width := TestW;
  Scene.Height := TestH;
  Writeln('Cardboard paper texture and landscape/portrait opening: PASS');
end;

procedure CheckOpenAmount;
var
  Closed, StandardOpen, WideOpen, NarrowOpen: TPixels;
  Center, LowerOpening: Integer;
begin
  Kind^.Value := OvenKind;
  Check((OpenAmount^.Value = 100) and (OpenAmount^.S = 50) and (OpenAmount^.E = 120),
    'Opening amount range and default');
  Center := (Scene.Height div 2) * Scene.Width + Scene.Width div 2;
  LowerOpening := (Scene.Height * 8 div 10) * Scene.Width + Scene.Width div 2;
  Closed := Render(0);
  StandardOpen := Render(200);
  Check((StandardOpen[Center].A = 0) and (StandardOpen[LowerOpening].A = 255),
    'Oven leaves a visible door at the bottom with a clear center');
  OpenAmount^.Value := OpenAmount^.E;
  WideOpen := Render(200);
  Check(WideOpen[LowerOpening].A = 0, 'Oven door can clear the lower opening');
  OpenAmount^.Value := OpenAmount^.S;
  NarrowOpen := Render(200);
  Check((Transparent(NarrowOpen).Total < Transparent(StandardOpen).Total) and
    (Transparent(StandardOpen).Total < Transparent(WideOpen).Total),
    'Opening amount changes the visible aperture');
  Check(Same(Closed, Render(0)), 'Opening amount should not affect the closed image');
  OpenAmount^.Value := 100;
  Check(Same(StandardOpen, Render(300)), 'Oven returns to the selected stop position');
  Writeln('Oven stop position and opening amount: PASS');
end;

procedure CheckAspectRatio;
var
  I, K, X, Y, ClearWidth, ClearHeight: Integer;
  Open: TPixels;
begin
  for I := 0 to 1 do
  begin
    Scene.Width := 164;
    Scene.Height := 92;
    if I = 1 then
    begin
      Scene.Width := 92;
      Scene.Height := 164;
    end;
    for K := 0 to KindCount - 1 do
    begin
      Kind^.Value := K;
      Opening^.Value := Opening^.E;
      CheckOpaque(Render(0), 'Alternate size closed');
      Open := Render(200);
      Check(Open[(Scene.Height div 2) * Scene.Width + Scene.Width div 2].A = 0,
        'Alternate size open center');
      Check((Open[0].A = 255) and (Open[High(Open)].A = 255), 'Alternate size corners');
      if K = DrumKind then
      begin
        ClearWidth := 0;
        ClearHeight := 0;
        for X := 0 to Scene.Width - 1 do
          if Open[(Scene.Height div 2) * Scene.Width + X].A = 0 then Inc(ClearWidth);
        for Y := 0 to Scene.Height - 1 do
          if Open[Y * Scene.Width + Scene.Width div 2].A = 0 then Inc(ClearHeight);
        Check(Abs(ClearWidth - ClearHeight) <= 2, 'Washer aperture should be circular');
      end;
    end;
  end;
end;

procedure CheckFullHD;
var
  Timer: TStopwatch;
  I: Integer;
begin
  Scene.Width := 1920;
  Scene.Height := 1080;
  Kind^.Value := 0;
  Opening^.Value := 100;
  Render(0);
  Timer := TStopwatch.StartNew;
  for I := 1 to 8 do
    Render(Delay^.Value + Duration^.Value * I / 9);
  Writeln(Format('1080p opening mean (including test image copy): %.1f ms',
    [Timer.Elapsed.TotalMilliseconds / 8]));
end;

procedure Run;
var
  Module: HMODULE;
  GetTable: TGetTable;
  Initialize: TInitialize;
  Required: TRequired;
  Uninitialize: TUninitialize;
  Bitmap: TBitmap;
  Png: TPngImage;
begin
  Module := LoadLibrary(PWideChar(ParamStr(1)));
  if Module = 0 then RaiseLastOSError;
  try
    GetTable := GetProcAddress(Module, 'GetFilterPluginTable');
    Initialize := GetProcAddress(Module, 'InitializePlugin');
    Required := GetProcAddress(Module, 'RequiredVersion');
    Uninitialize := GetProcAddress(Module, 'UninitializePlugin');
    Check(Assigned(GetTable) and Assigned(Initialize) and Assigned(Required) and
      Assigned(Uninitialize), 'Export missing');
    Check((Required() = 2011600) and (Initialize(Required() - 1) = 0) and
      (Initialize(Required()) = 1), 'Version gate');
    Table := GetTable();
    Check((Table <> nil) and (string(Table^.Name) = '内部開閉演出') and
      (string(Table^.Label_) = 'SYNC'), 'Object registration');
    Check((Table^.Flag = FILTER_FLAG_VIDEO or FILTER_FLAG_INPUT or FILTER_FLAG_USERDATA) and
      not Assigned(Table^.Func_Proc_Audio), 'Input object flags');
    FindControls;
    Scene.Width := TestW;
    Scene.Height := TestH;
    Video.Scene := @Scene;
    Video.Object_ := @Obj;
    Video.GetImageData := GetImage;
    Video.SetImageData := SetImage;
    Video.UserData := Table^.Func_Create(1);
    Check(Video.UserData <> nil, 'Create failed');
    Bitmap := nil;
    try
      if ParamCount >= 2 then
      begin
        Bitmap := TBitmap.Create;
        Bitmap.PixelFormat := pf24bit;
        Bitmap.SetSize(TestW * 6 + 8, (TestH + 26) * 6);
        Bitmap.Canvas.Brush.Color := $242424;
        Bitmap.Canvas.FillRect(Rect(0, 0, Bitmap.Width, Bitmap.Height));
        Bitmap.Canvas.Font.Name := 'Yu Gothic UI';
        Bitmap.Canvas.Font.Color := clWhite;
      end;
      CheckKinds(Bitmap);
      CheckSettings;
      CheckCardboard;
      CheckOpenAmount;
      CheckAspectRatio;
      CheckFullHD;
      Scene.Width := 8193;
      Check(Table^.Func_Proc_Video(@Video) = 0, 'Oversized scene accepted');
      if Bitmap <> nil then
      begin
        Png := TPngImage.Create;
        try
          Png.Assign(Bitmap);
          Png.SaveToFile(ParamStr(2));
        finally
          Png.Free;
        end;
      end;
    finally
      Bitmap.Free;
      Table^.Func_Destroy(1, Video.UserData);
      Uninitialize;
    end;
  finally
    FreeLibrary(Module);
  end;
end;

begin
  try
    Run;
    Writeln('PASS');
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      Halt(1);
    end;
  end;
end.
