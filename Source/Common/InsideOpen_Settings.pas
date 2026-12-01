unit InsideOpen_Settings;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 種類ごとの開口形状・開き方・色・材質と、オブジェクト時刻の進行を定義する。

interface

uses
  AviUtl2FilterTypes;

type
  TInsideKind = (ikGift, ikChest, ikPot, ikRiceCooker, ikCardboard, ikDome,
    ikWoodBox, ikMicrowave, ikOven, ikFridge, ikDrumWasher);
  TInsideMaterial = (imAuto, imDecorPaper, imThickPaper, imCardboard, imWood,
    imMetal, imPlastic, imCeramic);
  TInsideMaterials = set of TInsideMaterial;
  TInsideMotion = (ioLift, ioTopHinge, ioFlaps, ioSlide, ioLeftHinge,
    ioBottomHinge, ioRightHinge);
  TInsideLidShape = (ilFlat, ilBarrel, ilDome);
  TInsideContour = (icRectangle, icOval);
  TInsideColorSlot = (icBodyTrim, icBodyInside, icLidTrim, icLidInside);
  TInsideColors = array[TInsideColorSlot] of Cardinal;
  TInsideProfile = record
    Motion: TInsideMotion;
    LidShape: TInsideLidShape;
    Contour: TInsideContour;
    HalfWidth, HalfHeight, Roundness, Rim: Single;
    Bow, Angle: Single;
    Colors: TInsideColors; // $RRGGBB
    BodyMaterial, LidMaterial: TInsideMaterial;
    Materials: TInsideMaterials;
  end;
  TInsideSettings = record
    Kind: TInsideKind;
    BodyMaterial, LidMaterial: TInsideMaterial;
    Tints: TInsideColors;
    WallRange, Depth, Opening, OpenAmount, Darkness: Single;
    Delay, Duration: Double; // 秒
  end;

const
  INSIDE_MAX_PIXELS = 16777216;
  INSIDE_MAX_SIDE = 8192;
  InsideKindNames: array[TInsideKind] of PWideChar = (
    'プレゼント箱', '宝箱', '鍋', '炊飯器', '段ボール箱', '料理用ドームカバー',
    '木箱', '電子レンジ', 'オーブン', '冷蔵庫', '洗濯機');
  InsideMaterialNames: array[TInsideMaterial] of PWideChar = (
    '種類に合わせる', '化粧紙', '厚紙', '段ボール', '木材', '金属', '樹脂', '陶器');
  InsideProfiles: array[TInsideKind] of TInsideProfile = (
    (Motion: ioLift; LidShape: ilFlat; Contour: icRectangle; HalfWidth: 0.76;
      HalfHeight: 0.69; Roundness: 0.055; Rim: 0.032; Bow: 0; Angle: 12;
      Colors: ($92394B, $BB5D6A, $AD4355, $E39891); BodyMaterial: imThickPaper;
      LidMaterial: imDecorPaper; Materials: [imDecorPaper, imThickPaper]),
    (Motion: ioTopHinge; LidShape: ilBarrel; Contour: icRectangle; HalfWidth: 0.80;
      HalfHeight: 0.65; Roundness: 0.065; Rim: 0.043; Bow: 0.43; Angle: 113;
      Colors: ($A88850, $8F5E42, $B58F58, $AA7350); BodyMaterial: imWood;
      LidMaterial: imWood; Materials: [imWood, imMetal]),
    (Motion: ioLift; LidShape: ilFlat; Contour: icOval; HalfWidth: 0.79;
      HalfHeight: 0.79; Roundness: 1; Rim: 0.048; Bow: 0; Angle: 8;
      Colors: ($C2CBCB, $A0ACB2, $BFC7C8, $B7C0C4); BodyMaterial: imMetal;
      LidMaterial: imMetal; Materials: [imMetal, imCeramic]),
    (Motion: ioTopHinge; LidShape: ilFlat; Contour: icOval; HalfWidth: 0.84;
      HalfHeight: 0.72; Roundness: 0.90; Rim: 0.054; Bow: 0; Angle: 112;
      Colors: ($8C8E96, $696F76, $988F86, $B8AC9D); BodyMaterial: imMetal;
      LidMaterial: imPlastic; Materials: [imMetal, imPlastic]),
    (Motion: ioFlaps; LidShape: ilFlat; Contour: icRectangle; HalfWidth: 0.78;
      HalfHeight: 0.72; Roundness: 0.018; Rim: 0.021; Bow: 0; Angle: 145;
      Colors: ($A4774E, $BB9063, $A4774E, $BB9063); BodyMaterial: imCardboard;
      LidMaterial: imCardboard; Materials: [imCardboard]),
    (Motion: ioLift; LidShape: ilDome; Contour: icOval; HalfWidth: 0.81;
      HalfHeight: 0.81; Roundness: 1; Rim: 0.028; Bow: 0.85; Angle: 17;
      Colors: ($B6A081, $918776, $C5AE8C, $C0AC91); BodyMaterial: imMetal;
      LidMaterial: imMetal; Materials: [imMetal]),
    (Motion: ioSlide; LidShape: ilFlat; Contour: icRectangle; HalfWidth: 0.77;
      HalfHeight: 0.67; Roundness: 0.035; Rim: 0.033; Bow: 0; Angle: 0;
      Colors: ($B39B77, $A18361, $AB936D, $BA9B74); BodyMaterial: imWood;
      LidMaterial: imWood; Materials: [imWood]),
    (Motion: ioLeftHinge; LidShape: ilFlat; Contour: icRectangle; HalfWidth: 0.83;
      HalfHeight: 0.65; Roundness: 0.21; Rim: 0.056; Bow: 0; Angle: 111;
      Colors: ($88888A, $9B9994, $777674, $716E68); BodyMaterial: imMetal;
      LidMaterial: imPlastic; Materials: [imMetal, imPlastic]),
    (Motion: ioBottomHinge; LidShape: ilFlat; Contour: icRectangle; HalfWidth: 0.83;
      HalfHeight: 0.67; Roundness: 0.17; Rim: 0.046; Bow: 0; Angle: 95;
      Colors: ($585C60, $686A70, $777B7E, $6E7174); BodyMaterial: imMetal;
      LidMaterial: imMetal; Materials: [imMetal]),
    (Motion: ioLeftHinge; LidShape: ilFlat; Contour: icRectangle; HalfWidth: 0.72;
      HalfHeight: 0.82; Roundness: 0.20; Rim: 0.050; Bow: 0; Angle: 110;
      Colors: ($CBCCBF, $A8C2CE, $BFC5C4, $C8D5D8); BodyMaterial: imPlastic;
      LidMaterial: imPlastic; Materials: [imPlastic]),
    (Motion: ioRightHinge; LidShape: ilFlat; Contour: icOval; HalfWidth: 0.79;
      HalfHeight: 0.79; Roundness: 1; Rim: 0.064; Bow: 0; Angle: 110;
      Colors: ($8E9EA6, $94A8B2, $73838B, $869EA9); BodyMaterial: imMetal;
      LidMaterial: imPlastic; Materials: [imPlastic, imMetal]));

// 白を中立色として、種類ごとの下地色に設定色を掛け合わせる。
function TintColor(Base, Tint: Cardinal): Cardinal;
// オブジェクト開始からの時刻（秒）を、閉状態0〜開状態1へ変換する。
function OpeningProgress(Seconds, Delay, Duration: Double): Single;
// 壁のキャッシュと配色に関わる設定を比較する。蓋の位置は進行度で比較する。
function SameAppearance(const A, B: TInsideSettings): Boolean;

implementation

function TintColor(Base, Tint: Cardinal): Cardinal;
var
  Shift: Integer;
  Component: Cardinal;
begin
  Result := 0;
  for Shift := 0 to 2 do
  begin
    Component := (((Base shr (Shift * 8)) and $FF) *
      ((Tint shr (Shift * 8)) and $FF) + 127) div 255;
    Result := Result or (Component shl (Shift * 8));
  end;
end;

function OpeningProgress(Seconds, Delay, Duration: Double): Single;
var
  P: Double;
begin
  Seconds := Seconds - Delay;
  if Seconds < 0 then Exit(0);
  if (Duration <= 0) or (Seconds >= Duration) then Exit(1);
  P := Seconds / Duration;
  Result := P * P * (3 - 2 * P);
end;

function SameAppearance(const A, B: TInsideSettings): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.BodyMaterial = B.BodyMaterial) and
    (A.LidMaterial = B.LidMaterial) and
    (A.Tints[icBodyTrim] = B.Tints[icBodyTrim]) and
    (A.Tints[icBodyInside] = B.Tints[icBodyInside]) and
    (A.Tints[icLidTrim] = B.Tints[icLidTrim]) and
    (A.Tints[icLidInside] = B.Tints[icLidInside]) and
    (A.WallRange = B.WallRange) and (A.Depth = B.Depth) and
    (A.Opening = B.Opening) and (A.Darkness = B.Darkness);
end;

end.
