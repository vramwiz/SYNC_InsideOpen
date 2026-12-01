unit InsideOpen_Parameters;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// AviUtl2へ設定項目を登録し、描画時はホストが持つ値を読み取る。

interface

uses
  InsideOpen_Settings;

// DLL 所有の項目を登録する。登録テーブルは事前に初期化しておく。
procedure RegisterInsideOpenParameters;
// 設定値をホストから読み取り、数値範囲と種類ごとの材質を正規化する。
function ReadInsideOpenSettings: TInsideSettings;

implementation

uses
  System.Math, AviUtl2FilterTypes, PluginFilterTable;

type
  TInsideTrack = (itWallRange, itDepth, itOpening, itOpenAmount, itDarkness, itDelay,
    itDuration);

const
  ColorNames: array[TInsideColorSlot] of PWideChar = (
    '本体外側の色', '本体内側の色', '蓋・扉外側の色', '蓋・扉内側の色');
  TrackNames: array[TInsideTrack] of PWideChar = (
    '内側の表示範囲', '奥行き', '開口部の大きさ', '開き具合', '内部の暗さ',
    '演出開始までの時間', '開くのにかかる時間');
  TrackDefault: array[TInsideTrack] of Double = (58, 56, 100, 100, 20, 0.50, 1.0);
  TrackMin: array[TInsideTrack] of Double = (0, 0, 55, 50, 0, 0, 0);
  TrackMax: array[TInsideTrack] of Double = (100, 100, 115, 120, 100, 120, 120);
  TrackStep: array[TInsideTrack] of Double = (1, 1, 1, 1, 1, 0.01, 0.01);

var
  KindItem, BodyMaterialItem, LidMaterialItem: TFILTER_ITEM_SELECT;
  KindOptions: array[0..Ord(High(TInsideKind)) + 1] of TFILTER_ITEM_SELECT_ITEM;
  MaterialOptions: array[0..Ord(High(TInsideMaterial)) + 1] of TFILTER_ITEM_SELECT_ITEM;
  StyleGroup, ShapeGroup, TimeGroup: TFILTER_ITEM_GROUP;
  Colors: array[TInsideColorSlot] of TFILTER_ITEM_COLOR;
  Tracks: array[TInsideTrack] of TFILTER_ITEM_TRACK;

procedure RegisterInsideOpenParameters;
var
  Kind: TInsideKind;
  Material: TInsideMaterial;
  Slot: TInsideColorSlot;
  Track: TInsideTrack;
begin
  for Kind := Low(TInsideKind) to High(TInsideKind) do
  begin
    KindOptions[Ord(Kind)].Name := InsideKindNames[Kind];
    KindOptions[Ord(Kind)].Value := Ord(Kind);
  end;
  for Material := Low(TInsideMaterial) to High(TInsideMaterial) do
  begin
    MaterialOptions[Ord(Material)].Name := InsideMaterialNames[Material];
    MaterialOptions[Ord(Material)].Value := Ord(Material);
  end;
  AddSelect(KindItem, '種類', Ord(ikGift), @KindOptions[0]);
  AddGroup(StyleGroup, '色・材質', 1);
  for Slot := Low(TInsideColorSlot) to High(TInsideColorSlot) do
    AddColor(Colors[Slot], ColorNames[Slot], 255, 255, 255, 0);
  AddSelect(BodyMaterialItem, '本体の材質', Ord(imAuto), @MaterialOptions[0]);
  AddSelect(LidMaterialItem, '蓋・扉の材質', Ord(imAuto), @MaterialOptions[0]);
  for Track := Low(TInsideTrack) to High(TInsideTrack) do
  begin
    case Track of
      itWallRange: AddGroup(ShapeGroup, '形状・明るさ', 1);
      itDelay: AddGroup(TimeGroup, '時間（秒）', 1);
    end;
    AddTrack(Tracks[Track], TrackNames[Track], TrackDefault[Track],
      TrackMin[Track], TrackMax[Track], TrackStep[Track]);
  end;
end;

function TrackValue(Track: TInsideTrack): Double;
begin
  Result := Tracks[Track].Value;
  if IsNan(Result) or IsInfinite(Result) then Exit(TrackDefault[Track]);
  Result := EnsureRange(Result, TrackMin[Track], TrackMax[Track]);
end;

function ChosenMaterial(Value: Integer; Allowed: TInsideMaterials;
  Fallback: TInsideMaterial): TInsideMaterial;
begin
  Result := Fallback;
  if (Value > Ord(imAuto)) and (Value <= Ord(High(TInsideMaterial))) and
    (TInsideMaterial(Value) in Allowed) then
    Result := TInsideMaterial(Value);
end;

function ReadInsideOpenSettings: TInsideSettings;
var
  Profile: TInsideProfile;
  Slot: TInsideColorSlot;
begin
  Result.Kind := ikGift;
  if (KindItem.Value >= 0) and (KindItem.Value <= Ord(High(TInsideKind))) then
    Result.Kind := TInsideKind(KindItem.Value);
  Profile := InsideProfiles[Result.Kind];
  Result.BodyMaterial := ChosenMaterial(BodyMaterialItem.Value, Profile.Materials,
    Profile.BodyMaterial);
  Result.LidMaterial := ChosenMaterial(LidMaterialItem.Value, Profile.Materials,
    Profile.LidMaterial);
  for Slot := Low(TInsideColorSlot) to High(TInsideColorSlot) do
    Result.Tints[Slot] := (Cardinal(Colors[Slot].R) shl 16) or
      (Cardinal(Colors[Slot].G) shl 8) or Colors[Slot].B;
  Result.WallRange := TrackValue(itWallRange) * 0.01;
  Result.Depth := TrackValue(itDepth) * 0.01;
  Result.Opening := TrackValue(itOpening) * 0.01;
  Result.OpenAmount := TrackValue(itOpenAmount) * 0.01;
  Result.Darkness := TrackValue(itDarkness) * 0.01;
  Result.Delay := TrackValue(itDelay);
  Result.Duration := TrackValue(itDuration);
end;

end.
