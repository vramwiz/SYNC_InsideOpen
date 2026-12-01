unit InsideOpen_Renderer;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// オブジェクト単位で内壁と直近のフレームを保持し、時刻を描画へ反映する。

interface

uses
  InsideOpen_Settings, InsideOpen_Geometry, InsideOpen_Raster;

type
  TInsideRenderer = class
  private
    FRaster: TInsideRaster;
    FShape: TInsideShape;
    FSettings: TInsideSettings;
    FOutput: TInsidePixels;
    FWidth, FHeight: Integer;
    FReady, FOutputReady: Boolean;
    FProgress, FLidProgress: Single;
  public
    constructor Create;
    destructor Destroy; override;
    // 規定内の寸法へ描画する。返す配列は描画器所有で、次の描画で再利用する。
    function Render(Width, Height: Integer; Seconds: Double;
      const Settings: TInsideSettings): TInsidePixels;
  end;

implementation

constructor TInsideRenderer.Create;
begin
  inherited;
  FRaster := TInsideRaster.Create;
end;

destructor TInsideRenderer.Destroy;
begin
  FRaster.Free;
  inherited;
end;

function TInsideRenderer.Render(Width, Height: Integer; Seconds: Double;
  const Settings: TInsideSettings): TInsidePixels;
var
  Progress, LidProgress, Illumination: Single;
begin
  // 明るさは経過時間に、蓋の位置は経過時間と目標の開き具合に従う。
  Progress := OpeningProgress(Seconds, Settings.Delay, Settings.Duration);
  LidProgress := Progress * Settings.OpenAmount;
  if not FReady or (Width <> FWidth) or (Height <> FHeight) or
    not SameAppearance(Settings, FSettings) then
  begin
    // 再生成に失敗した場合、途中のバッファを次回に再利用しない。
    FOutputReady := False;
    FReady := False;
    FShape := MakeInsideShape(Settings, Width / Height);
    FRaster.BeginWalls(Width, Height);
    DrawInsideWalls(FRaster, FShape);
    FWidth := Width;
    FHeight := Height;
    FSettings := Settings;
    FReady := True;
  end;
  if not FOutputReady or (Progress <> FProgress) or (LidProgress <> FLidProgress) then
  begin
    FOutputReady := False;
    FRaster.BeginLid;
    DrawInsideLid(FRaster, FShape, LidProgress);
    Illumination := (1 - 0.69 * Settings.Darkness) * (0.40 + 0.60 * Progress);
    FRaster.Finish(Illumination, Progress > 0, FOutput);
    FProgress := Progress;
    FLidProgress := LidProgress;
    FOutputReady := True;
  end;
  Result := FOutput;
end;

end.
