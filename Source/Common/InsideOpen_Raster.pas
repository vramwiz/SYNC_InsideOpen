unit InsideOpen_Raster;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 透視投影した内壁と蓋の三角形をRGBAバッファへ描画する。テクスチャは手続き生成する。

interface

uses
  AviUtl2FilterTypes, InsideOpen_Settings;

type
  TInsidePixels = TArray<TPIXEL_RGBA>;
  TInsideDetail = (idPlain, idPerforated, idVents, idRibs);
  TInsideVertex = record
    X, Y, Z, U, V, Light: Single;
  end;
  TInsideSurface = record
    Material: TInsideMaterial;
    Detail: TInsideDetail;
    Shades: array[0..255] of TPIXEL_RGBA;
  end;
  TInsideProjected = record
    X, Y, InvZ, UOverZ, VOverZ, LightOverZ: Single;
  end;
  TInsideRaster = class
  private
    FWidth, FHeight: Integer;
    FWallPass: Boolean;
    // 壁の画素は寸法や設定が変わるまで保持する。FRawは現在の蓋を含む合成用。
    FWalls, FRaw: TInsidePixels;
    FDepth: TArray<Single>;
    function Project(const Vertex: TInsideVertex): TInsideProjected;
    procedure Triangle(const A, B, C: TInsideProjected; const Surface: TInsideSurface);
  public
    // 内壁を描く前に寸法を設定する。蓋の描画ではキャッシュ済みの壁を遮蔽物に使う。
    procedure BeginWalls(Width, Height: Integer);
    procedure BeginLid;
    // モデル上の頂点を投影し、現在の壁または蓋のバッファに合成する。
    procedure DrawTriangle(const A, B, C: TInsideVertex; const Surface: TInsideSurface);
    procedure DrawQuad(const A, B, C, D: TInsideVertex; const Surface: TInsideSurface);
    // 照明と輪郭のカバレッジを反映したストレートアルファ画像を出力する。
    procedure Finish(Illumination: Single; SmoothSilhouette: Boolean; var Output: TInsidePixels);
  end;

const
  INSIDE_FOCAL = 2.6;

// RGB、材質、微細パターンを三角形描画用に変換する。
function InsideSurface(Color: Cardinal; Material: TInsideMaterial;
  Detail: TInsideDetail = idPlain): TInsideSurface;

implementation

uses
  System.Math;

{$POINTERMATH ON}

const
  TEX_SIZE = 128;
  TEX_MASK = TEX_SIZE - 1;

type
  TTexture = array[0..TEX_MASK, 0..TEX_MASK] of Byte;
  PTexture = ^TTexture;

var
  // DLL読み込み時に生成し、以後の描画では共有の読み取り専用テーブルとして扱う。
  Textures: array[TInsideMaterial, TInsideDetail] of TTexture;

procedure MakeTextures;
var
  X, Y, Noise, Extra: Integer;
  U, V, Grain, Tone, DX, DY: Double;
  Material: TInsideMaterial;
  Detail: TInsideDetail;
begin
  for Y := 0 to TEX_MASK do
    for X := 0 to TEX_MASK do
    begin
      U := X / TEX_SIZE * 2 * Pi;
      V := Y / TEX_SIZE * 2 * Pi;
      Noise := (X * 137 + Y * 149) xor ((X * 199 + 11) * (Y * 113 + 17));
      Grain := ((Noise xor (Noise shr 7)) and 255) / 255 - 0.5;
      for Material := Low(TInsideMaterial) to High(TInsideMaterial) do
      begin
        case Material of
          imDecorPaper: Tone := 9 * Sin(U + V) + 8 * Sin(16 * U) * Sin(16 * V) + 14 * Grain;
          imThickPaper: Tone := 7 * Sin(13 * U + 9 * V) + 30 * Grain;
          imCardboard: Tone := 4 * Sin(2 * U + V) * Cos(3 * V - U) +
            3 * Sin(U - 2 * V) + 10 * Grain;
          imWood: Tone := 24 * Sin(10 * V + Sin(2 * U) + 0.65 * Sin(U + 3 * V)) +
            11 * Sin(21 * V + Sin(U + V)) + 20 * Grain;
          imMetal: Tone := 17 * Cos(U) + 7 * Sin(21 * V) + 3 * Sin(43 * V) + 10 * Grain;
          imPlastic: Tone := 14 * Cos(V + 0.45 * Sin(U)) + 12 * Grain;
          imCeramic: Tone := 20 * Sqr(Sqr(0.5 + 0.5 * Cos(U - V))) + 9 * Grain;
        else
          Tone := 0;
        end;
        for Detail := Low(TInsideDetail) to High(TInsideDetail) do
        begin
          Extra := 0;
          case Detail of
            idPerforated:
              begin
                DX := (X mod 16) - 7.5;
                DY := (Y mod 16) - 7.5;
                if Sqr(DX) + Sqr(DY) < 11 then Extra := -103
                else if Sqr(DX) + Sqr(DY - 0.9) < 16 then Extra := 42;
              end;
            idVents:
              if (X mod 32 >= 5) and (X mod 32 <= 27) then
              begin
                if Y mod 16 <= 2 then Extra := -105
                else if Y mod 16 = 3 then Extra := 48;
              end;
            idRibs:
              Extra := Round(44 * Sin(4 * V) + 14 * Cos(8 * V));
          end;
          Textures[Material, Detail][Y, X] := EnsureRange(168 + Round(Tone) + Extra, 0, 255);
        end;
      end;
    end;
end;

function InsideSurface(Color: Cardinal; Material: TInsideMaterial;
  Detail: TInsideDetail): TInsideSurface;
var
  I, R, G, B: Integer;
begin
  Result.Material := Material;
  Result.Detail := Detail;
  R := (Color shr 16) and $FF;
  G := (Color shr 8) and $FF;
  B := Color and $FF;
  for I := 0 to 255 do
  begin
    Result.Shades[I].R := Min(255, 7 + R * I div 168);
    Result.Shades[I].G := Min(255, 7 + G * I div 168);
    Result.Shades[I].B := Min(255, 7 + B * I div 168);
    Result.Shades[I].A := 255;
  end;
end;

procedure TInsideRaster.BeginWalls(Width, Height: Integer);
begin
  FWidth := Width;
  FHeight := Height;
  FWallPass := True;
  SetLength(FWalls, Width * Height);
  SetLength(FRaw, Width * Height);
  SetLength(FDepth, Width * Height);
  FillChar(FWalls[0], Length(FWalls) * SizeOf(TPIXEL_RGBA), 0);
  FillChar(FDepth[0], Length(FDepth) * SizeOf(Single), 0);
end;

procedure TInsideRaster.BeginLid;
begin
  FWallPass := False;
  Move(FWalls[0], FRaw[0], Length(FWalls) * SizeOf(TPIXEL_RGBA));
  FillChar(FDepth[0], Length(FDepth) * SizeOf(Single), 0);
end;

function TInsideRaster.Project(const Vertex: TInsideVertex): TInsideProjected;
var
  Scale: Single;
begin
  Result.InvZ := 1 / Vertex.Z;
  Scale := FHeight * 0.5 * INSIDE_FOCAL * Result.InvZ;
  Result.X := FWidth * 0.5 + Scale * Vertex.X;
  Result.Y := FHeight * 0.5 + Scale * Vertex.Y;
  Result.UOverZ := Vertex.U * Result.InvZ;
  Result.VOverZ := Vertex.V * Result.InvZ;
  Result.LightOverZ := Vertex.Light * Result.InvZ;
end;

procedure TInsideRaster.Triangle(const A, B, C: TInsideProjected;
  const Surface: TInsideSurface);
var
  Area, L0, L1, L2, Row0, Row1, Row2, Dx0, Dx1, Dx2, Dy0, Dy1, Dy2: Double;
  InvZ, Depth, U, V, Light: Double;
  X0, X1, Y0, Y1, X, Y, Index, Shade: Integer;
  Texture: PTexture;
  Target: PPIXEL_RGBA;
begin
  Area := (B.X - A.X) * (C.Y - A.Y) - (B.Y - A.Y) * (C.X - A.X);
  if Abs(Area) < 0.00001 then Exit;
  X0 := Max(0, Ceil(Min(A.X, Min(B.X, C.X)) - 0.5));
  X1 := Min(FWidth - 1, Floor(Max(A.X, Max(B.X, C.X)) - 0.5));
  Y0 := Max(0, Ceil(Min(A.Y, Min(B.Y, C.Y)) - 0.5));
  Y1 := Min(FHeight - 1, Floor(Max(A.Y, Max(B.Y, C.Y)) - 0.5));
  if (X0 > X1) or (Y0 > Y1) then Exit;

  Dx0 := (B.Y - C.Y) / Area;
  Dx1 := (C.Y - A.Y) / Area;
  Dx2 := (A.Y - B.Y) / Area;
  Dy0 := (C.X - B.X) / Area;
  Dy1 := (A.X - C.X) / Area;
  Dy2 := (B.X - A.X) / Area;
  Row0 := Dx0 * (X0 + 0.5 - B.X) + Dy0 * (Y0 + 0.5 - B.Y);
  Row1 := Dx1 * (X0 + 0.5 - C.X) + Dy1 * (Y0 + 0.5 - C.Y);
  Row2 := Dx2 * (X0 + 0.5 - A.X) + Dy2 * (Y0 + 0.5 - A.Y);
  Texture := @Textures[Surface.Material, Surface.Detail];
  if FWallPass then Target := @FWalls[0] else Target := @FRaw[0];
  for Y := Y0 to Y1 do
  begin
    L0 := Row0;
    L1 := Row1;
    L2 := Row2;
    Index := Y * FWidth + X0;
    for X := X0 to X1 do
    begin
      // 共有辺を丸め誤差で両方の三角形から落とさない。
      if (L0 >= -0.000001) and (L1 >= -0.000001) and (L2 >= -0.000001) and
        (FWallPass or (FWalls[Index].A = 0)) then
      begin
        InvZ := L0 * A.InvZ + L1 * B.InvZ + L2 * C.InvZ;
        if InvZ > FDepth[Index] then
        begin
          // 逆深度で補正し、蓋が回転しても紙目が面の上でずれないようにする。
          Depth := 1 / InvZ;
          U := (L0 * A.UOverZ + L1 * B.UOverZ + L2 * C.UOverZ) * Depth;
          V := (L0 * A.VOverZ + L1 * B.VOverZ + L2 * C.VOverZ) * Depth;
          Light := (L0 * A.LightOverZ + L1 * B.LightOverZ + L2 * C.LightOverZ) * Depth;
          Shade := Round(Light * Texture^[Trunc(V * TEX_SIZE) and TEX_MASK,
            Trunc(U * TEX_SIZE) and TEX_MASK]);
          Target[Index] := Surface.Shades[EnsureRange(Shade, 0, 255)];
          FDepth[Index] := InvZ;
        end;
      end;
      Inc(Index);
      L0 := L0 + Dx0;
      L1 := L1 + Dx1;
      L2 := L2 + Dx2;
    end;
    Row0 := Row0 + Dy0;
    Row1 := Row1 + Dy1;
    Row2 := Row2 + Dy2;
  end;
end;

procedure TInsideRaster.DrawTriangle(const A, B, C: TInsideVertex;
  const Surface: TInsideSurface);
begin
  Triangle(Project(A), Project(B), Project(C), Surface);
end;

procedure TInsideRaster.DrawQuad(const A, B, C, D: TInsideVertex;
  const Surface: TInsideSurface);
var
  PA, PC: TInsideProjected;
begin
  PA := Project(A);
  PC := Project(C);
  Triangle(PA, Project(B), PC, Surface);
  Triangle(PA, PC, Project(D), Surface);
end;

procedure TInsideRaster.Finish(Illumination: Single; SmoothSilhouette: Boolean;
  var Output: TInsidePixels);
var
  Tone: array[Byte] of Byte;
  I, X, Y, D, Coverage, SumR, SumG, SumB: Integer;
  P: TPIXEL_RGBA;

  procedure AddNeighbor(Index: Integer);
  var
    Q: TPIXEL_RGBA;
  begin
    Q := FRaw[Index];
    if Q.A = 0 then Exit;
    Inc(Coverage, 24);
    Inc(SumR, Q.R * 24);
    Inc(SumG, Q.G * 24);
    Inc(SumB, Q.B * 24);
  end;

begin
  for D := 0 to 255 do
    Tone[D] := EnsureRange(7 + Round((D - 7) * Illumination), 0, 255);
  SetLength(Output, Length(FRaw));
  I := 0;
  for Y := 0 to FHeight - 1 do
    for X := 0 to FWidth - 1 do
    begin
      P := FRaw[I];
      if SmoothSilhouette and (X > 0) and (X < FWidth - 1) and
        (Y > 0) and (Y < FHeight - 1) and
        ((FRaw[I - 1].A <> P.A) or (FRaw[I + 1].A <> P.A) or
          (FRaw[I - FWidth].A <> P.A) or (FRaw[I + FWidth].A <> P.A)) then
      begin
        // 不透明なサンプルでRGBを正規化し、透明側の黒が輪郭に混ざるのを防ぐ。
        Coverage := (P.A div 255) * 159;
        SumR := P.R * Coverage;
        SumG := P.G * Coverage;
        SumB := P.B * Coverage;
        AddNeighbor(I - 1);
        AddNeighbor(I + 1);
        AddNeighbor(I - FWidth);
        AddNeighbor(I + FWidth);
        P.R := SumR div Coverage;
        P.G := SumG div Coverage;
        P.B := SumB div Coverage;
        P.A := Coverage;
      end;
      if P.A <> 0 then
      begin
        P.R := Tone[P.R];
        P.G := Tone[P.G];
        P.B := Tone[P.B];
      end;
      Output[I] := P;
      Inc(I);
    end;
end;

initialization
  MakeTextures;

end.
