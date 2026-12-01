unit SYNC_InsideOpen_Plugin;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// オブジェクトプラグインの登録と描画コールバック。描画資源は配置ごとに所有する。

interface

uses
  AviUtl2FilterTypes;

const
  INSIDEOPEN_REQUIRED_VERSION = 2011600;

// 初回にオブジェクトを登録する。返すテーブルはDLL所有。
function GetInsideOpenTable: PFILTER_PLUGIN_TABLE;

implementation

uses
  System.Math, System.SyncObjs, System.SysUtils, Winapi.Windows,
  PluginFilterTable, InsideOpen_Settings, InsideOpen_Parameters, InsideOpen_Raster,
  InsideOpen_Renderer;

type
  TInsideSession = class
  private
    FLock: TCriticalSection;
    FRenderer: TInsideRenderer;
  public
    constructor Create;
    destructor Destroy; override;
    // シーン寸法のRGBA画像を出力する。ホストのポインターは呼び出し中だけ借りる。
    function Render(Video: PFILTER_PROC_VIDEO): Byte;
  end;

var
  TableReady: Boolean;

constructor TInsideSession.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FRenderer := TInsideRenderer.Create;
end;

destructor TInsideSession.Destroy;
begin
  FRenderer.Free;
  FLock.Free;
  inherited;
end;

function TInsideSession.Render(Video: PFILTER_PROC_VIDEO): Byte;
var
  Width, Height: Integer;
  Seconds: Double;
  Pixels: TInsidePixels;
begin
  Result := 0;
  if not Assigned(Video^.SetImageData) then Exit;
  if Video^.Scene <> nil then
  begin
    Width := Video^.Scene^.Width;
    Height := Video^.Scene^.Height;
  end else
  begin
    Width := Video^.Object_^.Width;
    Height := Video^.Object_^.Height;
  end;
  if (Width <= 0) or (Height <= 0) or (Width > INSIDE_MAX_SIDE) or
    (Height > INSIDE_MAX_SIDE) or (Int64(Width) * Height > INSIDE_MAX_PIXELS) then Exit;
  Seconds := Video^.Object_^.Time;
  if IsNan(Seconds) or IsInfinite(Seconds) then Exit;

  // 同じ配置のキャッシュを、ホストへの画素転送が終わるまで確保する。
  FLock.Acquire;
  try
    Pixels := FRenderer.Render(Width, Height, Seconds, ReadInsideOpenSettings);
    Video^.SetImageData(@Pixels[0], Width, Height);
    Result := 1;
  finally
    FLock.Release;
  end;
end;

function InsideOpenVideo(Video: PFILTER_PROC_VIDEO): Byte; cdecl;
begin
  Result := 0;
  if (Video = nil) or (Video^.Object_ = nil) or (Video^.UserData = nil) then Exit;
  try
    Result := TInsideSession(Video^.UserData).Render(Video);
  except
    on E: Exception do OutputDebugString(PWideChar('SYNC_InsideOpen render: ' + E.Message));
  end;
end;

function InsideOpenCreate(EffectID: Int64): Pointer; cdecl;
begin
  Result := nil;
  try
    Result := TInsideSession.Create;
  except
    // 確保できない場合はnilを返す。
  end;
end;

procedure InsideOpenDestroy(EffectID: Int64; UserData: Pointer); cdecl;
begin
  try
    TInsideSession(UserData).Free;
  except
    // Delphiの例外をホストに渡さない。
  end;
end;

function GetInsideOpenTable: PFILTER_PLUGIN_TABLE;
begin
  if not TableReady then
  begin
    // シーンに配置するオブジェクトとして、設定と描画資源の入口を登録する。
    SetupPluginTable(FILTER_FLAG_VIDEO or FILTER_FLAG_INPUT or FILTER_FLAG_USERDATA,
      '内部開閉演出', 'SYNC', '内部開閉演出 / SYNC_InsideOpen v1.0.0',
      InsideOpenVideo, nil);
    RegisterInsideOpenParameters;
    GetPluginTable^.Func_Create := InsideOpenCreate;
    GetPluginTable^.Func_Destroy := InsideOpenDestroy;
    TableReady := True;
  end;
  Result := GetPluginTable;
end;

end.
