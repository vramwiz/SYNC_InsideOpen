library SYNC_InsideOpen;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// AviUtl2向けDLLの入口。最低対応バージョンと登録テーブルを公開する。

{$ALIGN 8}

uses
  AviUtl2FilterTypes in 'Source\Lib\AviUtl2FilterTypes.pas',
  PluginFilterTable in 'Source\Lib\FilterTable\PluginFilterTable.pas',
  InsideOpen_Settings in 'Source\Common\InsideOpen_Settings.pas',
  InsideOpen_Raster in 'Source\Common\InsideOpen_Raster.pas',
  InsideOpen_Geometry in 'Source\Common\InsideOpen_Geometry.pas',
  InsideOpen_Renderer in 'Source\Common\InsideOpen_Renderer.pas',
  InsideOpen_Parameters in 'Source\Plugin\Filter\InsideOpen_Parameters.pas',
  SYNC_InsideOpen_Plugin in 'Source\Plugin\Filter\SYNC_InsideOpen_Plugin.pas';

{$R *.res}

// 対応ホストで登録に成功した場合に1を返す。
function InitializePlugin(Version: Cardinal): Byte; cdecl;
begin
  Result := 0;
  try
    if Version < INSIDEOPEN_REQUIRED_VERSION then Exit;
    GetInsideOpenTable;
    Result := 1;
  except
    // 初期化失敗は戻り値でホストへ伝える。
  end;
end;

// 描画資源は各エフェクトのfunc_destroyで解放する。
procedure UninitializePlugin; cdecl;
begin
end;

// AviUtl2のSDK形式で最低対応バージョンを返す。
function RequiredVersion: Cardinal; cdecl;
begin
  Result := INSIDEOPEN_REQUIRED_VERSION;
end;

// DLL所有の登録テーブルを返す。取得失敗時はnilを返す。
function GetFilterPluginTable: PFILTER_PLUGIN_TABLE; cdecl;
begin
  Result := nil;
  try
    Result := GetInsideOpenTable;
  except
    // Delphiの例外をホストに渡さない。
  end;
end;

exports
  RequiredVersion name 'RequiredVersion',
  InitializePlugin name 'InitializePlugin',
  UninitializePlugin name 'UninitializePlugin',
  GetFilterPluginTable name 'GetFilterPluginTable';

begin
end.
