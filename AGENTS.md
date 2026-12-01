# SYNC_InsideOpen の作業規則

- 作業開始時に `note.md` を読む。仕様は `docs/SPECIFICATION.md`、使い方は `README.md` を参照する。
- 本番は `SYNC_InsideOpen.dproj` / `SYNC_InsideOpen.auf2` の1つ。検査用 EXE は本番 AUF2 を読み込む。
- プロジェクトルートで Delphi 37.0 の `rsvars.bat` を呼び、MSBuild で Win64 Debug / Release の両方をビルドする。警告・エラー件数と AUF2 の更新を確認する。
- ユニット追加時は `.dpr` の `in` と `.dproj` の `DCCReference` を両方更新し、検索パスへ必要なフォルダーを登録する。
- ビルド設定・ビルドイベント・デバッガー設定は必要な修正に限って変更する。MSBuild 成功と IDE の表示確認を区別する。
- IDE と AviUtl2 の起動・画面操作はユーザーの明示依頼がある場合に行う。通常のビルド・検査はコマンドラインで行う。
- 日本語を含む `.pas` / `.dpr` / `.ps1` は UTF-8 BOM 付き、CRLF にする。ユニットの責務と、公開処理の入出力・副作用を書く。
- SDK の型順序・サイズ・配置を変更する場合は公式定義と照合する。ホスト所有ポインターはコールバックの間だけ借用し、DLL 境界で Delphi 例外を捕捉する。
- コピー元のプロジェクト、ユーザーの AUP2、他のプラグインのファイルを保護する。
- `setup` はユーザー指定で SYNC_WeatherFX のフォルダーをそのまま引き継いだ。InsideOpen 向けの変更や配布処理は別途依頼があったときに行う。
