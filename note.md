# SYNC_InsideOpen 作業ノート

## プロジェクト

- 作業フォルダーは `D:\DelphiProg\MyApp\SYNC_InsideOpen`。プロジェクト名は `SYNC_InsideOpen`、グループは `SYNC`、日本語プラグイン名は「内部開閉演出」。
- `D:\DelphiProg\MyApp\SYNC_WeatherFX` から Delphi プロジェクト設定、SDK 型、フィルターテーブル登録処理、Win64 リソース、ライセンスを引き継いだ。プラグインの登録はオブジェクト入力用。
- 仕様は [docs/SPECIFICATION.md](docs/SPECIFICATION.md)、使い方は [README.md](README.md) を参照する。

## ビルド

- Delphi 37.0 / Win64。IDE では `SYNC_InsideOpen.dproj` を直接開く。
- プロジェクトルートで `rsvars.bat` を呼び、MSBuild で Debug / Release の両方を実行する。警告0・エラー0と AUF2 の更新を確認し、最後に Release を配置する。

```powershell
cmd /c 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild SYNC_InsideOpen.dproj /t:Build /p:Config=Debug /p:Platform=Win64'
cmd /c 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild SYNC_InsideOpen.dproj /t:Build /p:Config=Release /p:Platform=Win64'
```

全体を再ビルドしてログを残す場合は、次のコマンドを使う。

```powershell
New-Item -ItemType Directory -Path Win64\BuildLogs -Force | Out-Null
cmd /c 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild SYNC_InsideOpen.dproj /t:Rebuild /p:Config=Debug /p:Platform=Win64 /fl /flp:"logfile=Win64\BuildLogs\Debug.log;verbosity=normal;encoding=UTF-8"'
cmd /c 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild SYNC_InsideOpen.dproj /t:Rebuild /p:Config=Release /p:Platform=Win64 /fl /flp:"logfile=Win64\BuildLogs\Release.log;verbosity=normal;encoding=UTF-8"'
```

## ビルド後イベントとプロジェクト登録

- 出力先は Debug / Release 共通で `C:\ProgramData\aviutl2\Plugin\SYNC_InsideOpen\`。DLL を `SYNC_InsideOpen.auf2` へコピーし、成功後に DLL を削除する。Release では RSM も削除する。構成別に検査する場合は各ビルド直後に AUF2 を退避する。
- コピー元と同じ一行の `copy ... && del ...` のイベントを維持する。DCU は `Win64\Debug\DCU` / `Win64\Release\DCU`。AUF2 の更新時刻・サイズと、DLL / Release RSM の有無を確認する。
- デバッガーホストは両構成とも `D:\aviutl2_v2.1.16\aviutl2.exe`。
- ユニット追加時は `.dpr` の `in` と `.dproj` の `DCCReference` を両方更新する。検索パスは `Source\Common`、`Source\Lib`、`Source\Lib\FilterTable`、`Source\Plugin\Filter`。
- 開いている `.dpr` / `.dproj` を外部更新した場合は、IDE で開き直して参照を読み込む。MSBuild 成功と IDE の Code Insight・メッセージ表示は区別する。

## ソース配置とコード規則

- `SYNC_InsideOpen.dpr` は DLL の公開関数、`Source/Plugin/Filter` は SDK 登録とパラメータの読み取り、`Source/Common` は形状・描画・進行度を担当する。
- `Source/Lib` の SDK 型と登録ユニットは参照元と同じ。SDK 型の順序・サイズ・配置を変更するときは公式定義と照合する。
- ユニット先頭に目的と責務を書く。公開処理には入出力、重要な副作用、必要に応じて状態の有効範囲・所有権・保存対象を書く。
- 日本語を含む `.pas` / `.dpr` / Windows PowerShell 用 `.ps1` は UTF-8 BOM 付き、CRLF にする。1ユニット約1,500行を目安に責務で分割する。UI・描画・データ処理を分け、フォームの `.pas` と `.dfm` は同じフォルダーへ置く。
- ホスト所有のポインターはコールバック中に借用する。描画器とバッファは `func_create` / `func_destroy` の間、オブジェクトのエフェクトインスタンスが所有する。Delphi 例外は DLL 境界で捕捉する。

## 検査とアプリ操作

- 通常のビルド・検査では AviUtl2 と IDE を起動・操作せず、本番 AUF2 を検査用 EXE から読み込む。画面操作は明示依頼を受けて行う。
- `Tests\run_tests.ps1` は既定で配置済みの本番 AUF2 を検査する。`-PluginPath` で構成別の AUF2、`-PreviewPath` で全種類の描画一覧 PNG の出力先を指定できる。
- 2026-12-01 の初回検証で Win64 Debug / Release とも警告0・エラー0。検査用 EXE から登録、全12種類の閉状態・開く方向・開口部の透過、色・材質・形状・時間の設定反映を確認した。ログは `Win64\BuildLogs`、描画一覧は `Win64\Verification\InsideOpen.png`。
- 2026-12-01 に段ボール箱の紙目と折り蓋を調整し、洗濯機を円形扉の「ドラム式洗濯機」に統一した。オーブンは開口部下端に扉が残る位置を標準とし、各種類の停止位置を調整する「開き具合」を追加した。Win64 Debug / Release は警告0・エラー0で、全11種類の描画検査が通過。ログとプレビューは `Win64\CardboardVerification`。検査済み Release を標準のプラグインフォルダーに配置した。
- 種類一覧の表記を「洗濯機」に変更した。AUP2 は種類を名称で保持するため、旧名を使う既存オブジェクトでは「洗濯機」を選び直す。再検証は Win64 Debug / Release とも警告0・エラー0で、検査済み Release を配置した。ログとプレビューは `Win64\WasherNameVerification`。

## setup と AviUtl2 カタログ

- `setup` はコピー元の配布スクリプト、カタログ、README、ZIP を含め、フォルダー全体をそのままコピーした。2026-12-01 に InsideOpen のAUF2・ZIP・カタログ用へ変更。配布では自作SDKを外部製として扱わない。旧ひな形のZIPは Win64/ReleasePreparation/WeatherFX-template に保存。リリース公開日は公開前に確認する。
- 概要は表示文字列として35文字以内に収める。詳しい操作や機能は README へ記載する。
- タグは公開カタログで近い用途の既存表記を確認し、用途を表すものだけを使う。[公開カタログの index.json](https://github.com/Neosku/aviutl2-catalog-data/blob/main/index.json)
- 配布物は製品専用フォルダー単位でまとめ、インストールはそのフォルダーのコピー1件、削除は専用フォルダーを指定する1件を基本とする。共有フォルダーやユーザー素材を含むフォルダーは個別に扱う。
- 正式配布の際は本体のバージョン、公開タグ、カタログの先頭バージョンを揃え、公開日とハッシュは実際の配布物に合わせる。
- v1.0.0 の配布用にコードの責務・所有権のコメント、ライセンス表記、全11種類の描画例を整えた。ZIP は検査済み Release の AUF2 を格納し、同じバイト列の XXH3-128 をカタログに設定する。ZIP内の更新日は公開日に、同梱 README の画像参照はバージョンタグに揃える。ビルドと描画の検査記録は `Win64\ReleaseV100`。
