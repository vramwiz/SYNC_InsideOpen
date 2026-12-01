# ライセンスと共通基盤の由来

内部開閉演出（SYNC_InsideOpen） Copyright (c) 2026 VRAMの魔術師

本体は GNU General Public License v3.0（GPL-3.0-only）です。全文は [LICENSE](LICENSE) を参照してください。

AviUtl2との接続には、VRAMの魔術師が作成したDelphi用SDKを使用しています。

## 継承元

- SYNC_WeatherFX から Delphi プロジェクトと Win64 Debug / Release ビルド設定、ビルドイベント、SDK ABI 定義、登録ユニット、リソースおよび作業手順を継承しました。配布用 `setup` も同プロジェクトからコピーしています。
- 継承元の共通基盤は SYNC_AquaFX、SYNC_ParticleFX、SYNC_Mine、SYNC_Nicomea、SYNC_PhotoShot に由来します。`PluginFilterTable.pas` の登録処理は Syncroh2 / SYNC_Lyrics に由来します。
- 描画には Delphi RTL とプログラムで生成した質感パターンを使っています。
