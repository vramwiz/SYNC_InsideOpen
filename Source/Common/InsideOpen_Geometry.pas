unit InsideOpen_Geometry;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 容器内部の断面、開口縁、蓋・扉の裏面を投影用のメッシュに組み立てる。

interface

uses
  InsideOpen_Settings, InsideOpen_Raster;

const
  OUTLINE_STEPS = 48;

type
  TInsideOutlinePoint = record
    X, Y, SideLight, TextureU: Single;
  end;
  TInsideShape = record
    Kind: TInsideKind;
    Profile: TInsideProfile;
    // 半寸法は投影面上の座標で、画面高さの半分を1とする。
    HalfW, HalfH, Aspect, Depth, WallRange: Single;
    Colors: TInsideColors;
    BodyMaterial, LidMaterial: TInsideMaterial;
    Outline: array[0..OUTLINE_STEPS] of TInsideOutlinePoint;
  end;

// 設定を画角と寸法に変換する。アウトラインの末尾は先頭と同じ点。
function MakeInsideShape(const Settings: TInsideSettings; Aspect: Single): TInsideShape;
// カメラから開口縁までの内壁を描く。外側色は開口縁の細い断面に使う。
procedure DrawInsideWalls(Raster: TInsideRaster; const Shape: TInsideShape);
// 時刻と開き具合から求めた移動量で、壁の奥に見える蓋・扉を描く。1は種類の標準位置。
procedure DrawInsideLid(Raster: TInsideRaster; const Shape: TInsideShape; Progress: Single);

implementation

uses
  System.Math;

function MakeInsideShape(const Settings: TInsideSettings; Aspect: Single): TInsideShape;
const
  CornerSteps = OUTLINE_STEPS div 4;
  CornerX: array[0..3] of Integer = (1, 1, -1, -1);
  CornerY: array[0..3] of Integer = (-1, 1, 1, -1);
var
  Slot: TInsideColorSlot;
  I, Corner: Integer;
  Ratio, Angle, NX, NY, Radius, Distance: Single;
begin
  Result.Kind := Settings.Kind;
  Result.Profile := InsideProfiles[Settings.Kind];
  Result.Aspect := Aspect;
  Result.Depth := Settings.Depth;
  Result.WallRange := Settings.WallRange;
  Result.BodyMaterial := Settings.BodyMaterial;
  Result.LidMaterial := Settings.LidMaterial;
  for Slot := Low(TInsideColorSlot) to High(TInsideColorSlot) do
    Result.Colors[Slot] := TintColor(Result.Profile.Colors[Slot], Settings.Tints[Slot]);

  // 円の半径は画面の短辺を基準にして、縦横比が変わっても円形を保つ。
  Ratio := Min(Aspect, 1);
  if Result.Profile.Contour = icRectangle then
  begin
    Result.HalfW := Result.Profile.HalfWidth * Aspect * Settings.Opening;
    Result.HalfH := Result.Profile.HalfHeight * Settings.Opening;
  end else
  begin
    Result.HalfW := Result.Profile.HalfWidth * Ratio * Settings.Opening;
    Result.HalfH := Result.Profile.HalfHeight * Ratio * Settings.Opening;
  end;
  Radius := Result.Profile.Roundness;
  for I := 0 to OUTLINE_STEPS - 1 do
  begin
    Corner := I div CornerSteps;
    Angle := (Corner - 1 + (I mod CornerSteps) / (CornerSteps - 1)) * Pi * 0.5;
    NX := CornerX[Corner] * (1 - Radius) + Radius * Cos(Angle);
    NY := CornerY[Corner] * (1 - Radius) + Radius * Sin(Angle);
    Result.Outline[I].X := NX * Result.HalfW;
    Result.Outline[I].Y := NY * Result.HalfH;
    Result.Outline[I].SideLight := 1 + 0.17 * NY - 0.10 * NX;
  end;
  Result.Outline[OUTLINE_STEPS] := Result.Outline[0];
  Distance := 0;
  Result.Outline[0].TextureU := 0;
  for I := 1 to OUTLINE_STEPS do
  begin
    Distance := Distance + Hypot(Result.Outline[I].X - Result.Outline[I - 1].X,
      Result.Outline[I].Y - Result.Outline[I - 1].Y);
    Result.Outline[I].TextureU := Distance;
  end;
  for I := 1 to OUTLINE_STEPS do
    Result.Outline[I].TextureU := Result.Outline[I].TextureU * (4 / Distance);
end;

// 展開時の座標を共用する。回転後も折り蓋の紙目は面に固定される。
procedure SetCardboardUV(var Vertex: TInsideVertex; FlatX, FlatY: Single);
begin
  Vertex.U := FlatX * 0.92 + 2;
  Vertex.V := FlatY * 0.92 + 2;
end;

procedure DrawInsideWalls(Raster: TInsideRaster; const Shape: TInsideShape);
var
  OuterScale, NearScale, Rim, InnerShade, WallDepth: Single;
  Body, Edge, Detail: TInsideSurface;
  Pattern: TInsideDetail;

  function WallVertex(Index: Integer; ScreenScale, Light: Single): TInsideVertex;
  var
    T, Scale: Single;
  begin
    T := (ScreenScale - 1) / (NearScale - 1);
    // 開口枠の投影位置を保ちつつ、手前へ向かう壁の深さを調整する。
    Result.Z := INSIDE_FOCAL / (1 + WallDepth * T);
    Scale := ScreenScale * Result.Z / INSIDE_FOCAL;
    Result.X := Shape.Outline[Index].X * Scale;
    Result.Y := Shape.Outline[Index].Y * Scale;
    if Shape.Kind = ikCardboard then
    begin
      SetCardboardUV(Result, Shape.Outline[Index].X * ScreenScale,
        Shape.Outline[Index].Y * ScreenScale);
      Result.Light := Light * (0.96 + 0.04 * Shape.Outline[Index].SideLight);
    end else
    begin
      Result.U := Shape.Outline[Index].TextureU;
      Result.V := T * (0.75 + Shape.Depth * 0.72);
      Result.Light := Light * Shape.Outline[Index].SideLight;
    end;
  end;

  procedure Band(S0, S1, L0, L1: Single; const Surface: TInsideSurface);
  var
    I: Integer;
    A, B, C, D: TInsideVertex;
  begin
    A := WallVertex(0, S0, L0);
    D := WallVertex(0, S1, L1);
    for I := 1 to OUTLINE_STEPS do
    begin
      B := WallVertex(I, S0, L0);
      C := WallVertex(I, S1, L1);
      Raster.DrawQuad(A, B, C, D, Surface);
      A := B;
      D := C;
    end;
  end;

begin
  Rim := Shape.Profile.Rim;
  OuterScale := Max(Shape.Aspect / Shape.HalfW, 1 / Shape.HalfH) * 1.50;
  NearScale := Max(1 + Rim * 2.60,
    1 + (OuterScale - 1) * (0.25 + 0.73 * Shape.WallRange));
  WallDepth := 0.16 + 2.45 * Shape.Depth;
  InnerShade := 0.61 - 0.21 * Shape.Depth;
  Body := InsideSurface(Shape.Colors[icBodyInside], Shape.BodyMaterial);
  Edge := InsideSurface(Shape.Colors[icBodyTrim], Shape.BodyMaterial);
  if Shape.Kind = ikCardboard then
  begin
    Band(1, 1 + Rim * 0.35, 0.81, 0.74, Edge);
    Band(1 + Rim * 0.35, 1 + Rim, 0.80, 0.95, Body);
    Band(1 + Rim, NearScale, 0.95, InnerShade, Body);
    Band(NearScale, OuterScale, InnerShade, 0.27, Body);
    Exit;
  end;
  Pattern := idPlain;
  case Shape.Kind of
    ikMicrowave: Pattern := idVents;
    ikOven, ikFridge: Pattern := idRibs;
    ikDrumWasher: Pattern := idPerforated;
  end;
  Detail := InsideSurface(Shape.Colors[icBodyInside], Shape.BodyMaterial, Pattern);

  Band(1, 1 + Rim * 0.30, 0.65, 1.08, Edge);
  Band(1 + Rim * 0.30, 1 + Rim, 1.08, 0.58, Edge);
  Band(1 + Rim, 1 + Rim * 1.64, 0.56, 0.90, Body);
  if Shape.Kind in [ikPot, ikRiceCooker, ikMicrowave, ikOven, ikFridge, ikDrumWasher] then
  begin
    Band(1 + Rim * 1.64, 1 + Rim * 2.12, 0.36, 0.39, Edge);
    Band(1 + Rim * 2.12, 1 + Rim * 2.50, 0.63, 0.92, Body);
    Band(1 + Rim * 2.50, NearScale, 0.90, InnerShade, Detail);
  end else
    Band(1 + Rim * 1.64, NearScale, 0.90, InnerShade, Detail);
  Band(NearScale, OuterScale, InnerShade, 0.27, Body);
end;

procedure DrawFlaps(Raster: TInsideRaster; const Shape: TInsideShape; Progress: Single);
var
  Face, Edge: TInsideSurface;
  PrimaryAxisY: Boolean;
  SideProgress: Single;

  procedure Flap(AxisY, Primary: Boolean; Side, Opening, Offset: Single);
  var
    Hinge, Width, Length, A, B: Single;

    function Vertex(Across, Along, Light: Single): TInsideVertex;
    var
      Moving: Single;
    begin
      Moving := Side * (Hinge - Along * A);
      if AxisY then
      begin
        Result.X := Across;
        Result.Y := Moving;
        SetCardboardUV(Result, Across, Side * (Hinge - Along));
      end else
      begin
        Result.X := Moving;
        Result.Y := Across;
        SetCardboardUV(Result, Side * (Hinge - Along), Across);
      end;
      Result.Z := INSIDE_FOCAL + Offset + Along * B;
      Result.Light := Light * (0.90 + 0.10 * A);
    end;

    procedure Strip(FromEdge, ToEdge, L0, L1: Single; const Surface: TInsideSurface);
    begin
      Raster.DrawQuad(Vertex(-Width, FromEdge, L0), Vertex(Width, FromEdge, L0),
        Vertex(Width, ToEdge, L1), Vertex(-Width, ToEdge, L1), Surface);
    end;

  begin
    if AxisY then
    begin
      Hinge := Shape.HalfH;
      Width := Shape.HalfW;
    end else
    begin
      Hinge := Shape.HalfW;
      Width := Shape.HalfH;
    end;
    Width := Width * 1.035;
    Hinge := Hinge * 1.025;
    // 長辺側の蓋で中央を覆い、短辺側の補助蓋は中央まで届かない。
    if Primary then Length := Hinge * 1.001
    else Length := Min(Shape.HalfW, Shape.HalfH) * 0.93;
    A := Cos(DegToRad(Shape.Profile.Angle) * Opening);
    B := Sin(DegToRad(Shape.Profile.Angle) * Opening);
    Strip(-Length * 0.02, Length * 0.025, 0.74, 0.90, Edge);
    Strip(Length * 0.025, Length * 0.985, 0.94, 0.92, Face);
    Strip(Length * 0.985, Length, 0.84, 0.62, Edge);
  end;

begin
  Face := InsideSurface(Shape.Colors[icLidInside], Shape.LidMaterial);
  Edge := InsideSurface(Shape.Colors[icLidTrim], Shape.LidMaterial);
  PrimaryAxisY := Shape.HalfW >= Shape.HalfH;
  SideProgress := Max(0, (Progress - 0.13) / 0.87);
  Flap(not PrimaryAxisY, False, -1, SideProgress, 0.038);
  Flap(not PrimaryAxisY, False, 1, SideProgress, 0.038);
  Flap(PrimaryAxisY, True, -1, Progress, 0.008);
  Flap(PrimaryAxisY, True, 1, Progress, 0.008);
end;

procedure DrawInsideLid(Raster: TInsideRaster; const Shape: TInsideShape; Progress: Single);
const
  OuterRadius = 1.010;
var
  Face, Edge, Panel: TInsideSurface;
  Angle, A, B, HalfW, HalfH, Facing, PanelRadius, PanelLight: Single;
  Point: TInsideOutlinePoint;
  I: Integer;

  function LidVertex(const P: TInsideOutlinePoint; Radius, Light: Single;
    AddBow: Boolean = True): TInsideVertex;
  var
    X, Y, Z, H: Single;
  begin
    X := P.X * Radius;
    Y := P.Y * Radius;
    Z := 0;
    if AddBow then
      case Shape.Profile.LidShape of
        ilBarrel: Z := Shape.Profile.Bow * Sqrt(Max(0, 1 - Sqr(Y / HalfH)));
        ilDome: Z := Shape.Profile.Bow * Sqrt(Max(0, 1 - Sqr(Radius / OuterRadius)));
      end;
    Result.U := X * 0.60 + 0.5;
    Result.V := Y * 0.90 + 0.5;
    Result.Light := Light * Facing * P.SideLight;
    case Shape.Profile.Motion of
      ioLift:
        begin
          H := Y;
          Y := Y * A - Z * B - (HalfH * 2.6 + 0.10) * Progress;
          Z := H * B + Z * A + 1.02 * Progress;
        end;
      ioTopHinge:
        begin
          H := Y + HalfH;
          Y := -HalfH + H * A - Z * B;
          Z := H * B + Z * A;
        end;
      ioBottomHinge:
        begin
          H := HalfH - Y;
          Y := HalfH - H * A + Z * B;
          Z := H * B + Z * A;
        end;
      ioLeftHinge:
        begin
          H := X + HalfW;
          X := -HalfW + H * A - Z * B;
          Z := H * B + Z * A;
        end;
      ioRightHinge:
        begin
          H := HalfW - X;
          X := HalfW - H * A + Z * B;
          Z := H * B + Z * A;
        end;
      ioSlide: X := X + HalfW * 2.36 * Progress;
    end;
    Result.X := X;
    Result.Y := Y;
    Result.Z := INSIDE_FOCAL + 0.005 + Z;
  end;

  procedure Ring(R0, R1, L0, L1: Single; const Surface: TInsideSurface);
  var
    J: Integer;
    V0, V1, V2, V3: TInsideVertex;
  begin
    V0 := LidVertex(Shape.Outline[0], R0, L0);
    V3 := LidVertex(Shape.Outline[0], R1, L1);
    for J := 1 to OUTLINE_STEPS do
    begin
      V1 := LidVertex(Shape.Outline[J], R0, L0);
      V2 := LidVertex(Shape.Outline[J], R1, L1);
      Raster.DrawQuad(V0, V1, V2, V3, Surface);
      V0 := V1;
      V3 := V2;
    end;
  end;

begin
  if Shape.Profile.Motion = ioFlaps then
  begin
    DrawFlaps(Raster, Shape, Progress);
    Exit;
  end;
  if (Progress >= 1) and (Shape.Profile.Motion in [ioLift, ioSlide]) then Exit;

  Angle := DegToRad(Shape.Profile.Angle) * Progress;
  A := Cos(Angle);
  B := Sin(Angle);
  HalfW := Shape.HalfW * OuterRadius;
  HalfH := Shape.HalfH * OuterRadius;
  Facing := 0.76 + 0.24 * Abs(A);
  Face := InsideSurface(Shape.Colors[icLidInside], Shape.LidMaterial);
  Edge := InsideSurface(Shape.Colors[icLidTrim], Shape.LidMaterial);
  PanelRadius := 0.89;
  PanelLight := 0.99;
  Panel := Face;
  case Shape.Kind of
    ikChest, ikDome: PanelLight := 0.76;
    ikPot, ikRiceCooker: PanelLight := 0.80;
    ikMicrowave:
      begin
        Panel := InsideSurface(Shape.Colors[icLidInside], Shape.LidMaterial, idPerforated);
        PanelRadius := 0.77;
        PanelLight := 0.67;
      end;
    ikOven, ikDrumWasher:
      begin
        PanelRadius := 0.74;
        PanelLight := 0.57;
      end;
    ikFridge:
      begin
        Panel := InsideSurface(Shape.Colors[icLidInside], Shape.LidMaterial, idRibs);
        PanelRadius := 0.86;
      end;
  end;
  Point := Default(TInsideOutlinePoint);
  Point.SideLight := 1.05;
  for I := 1 to OUTLINE_STEPS do
    Raster.DrawTriangle(LidVertex(Point, 0, 1.04 * PanelLight),
      LidVertex(Shape.Outline[I - 1], PanelRadius * 0.5, PanelLight),
      LidVertex(Shape.Outline[I], PanelRadius * 0.5, PanelLight), Panel);
  Ring(PanelRadius * 0.5, PanelRadius, PanelLight, 0.83 * PanelLight, Panel);
  Ring(PanelRadius, 0.96, 0.78, 1.00, Face);
  Ring(0.96, OuterRadius, 1.02, 0.60, Edge);

  // 宝箱の樽形の両脇を内側から見える側板で塞ぐ。
  if Shape.Profile.LidShape = ilBarrel then
    for I := 1 to OUTLINE_STEPS do
      Raster.DrawQuad(LidVertex(Shape.Outline[I - 1], OuterRadius, 0.69, False),
        LidVertex(Shape.Outline[I], OuterRadius, 0.69, False),
        LidVertex(Shape.Outline[I], OuterRadius, 0.56),
        LidVertex(Shape.Outline[I - 1], OuterRadius, 0.56), Face);
end;

end.
