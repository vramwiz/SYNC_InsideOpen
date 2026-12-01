# SYNC_InsideOpen のZIP配布

`make_release_zip.bat`を実行すると、ビルド済みの`SYNC_InsideOpen.auf2`を`SYNC_InsideOpen.zip`へ梱包し、`SYNC_InsideOpen.catalog.json`の末尾バージョンへ実物のXXH3-128を設定します。

## 作成前の準備

- Win64 Release構成の本体を用意します。標準の参照先は`C:\ProgramData\aviutl2\Plugin\SYNC_InsideOpen`です。
- 初回の正式バージョンは**v1.0.0**です。本体の表示バージョンとJSONを合わせ、JSONの`release_date`を実際の公開日へ設定します。コピー元や内部検証版の履歴は引き継ぎません。
- ハッシュ計算には[xxHash公式v0.8.4のWindows版](https://github.com/Cyan4973/xxHash/releases/download/v0.8.4/xxhsum_win64_v0_8_4.zip)の`xxhsum.exe`を使用します。`Win64\Dependencies\xxHash-0.8.4\xxhsum.exe`へ配置するか、PATHへ登録します。

```bat
setup\make_release_zip.bat
```

参照先を明示する場合:

```bat
setup\make_release_zip.bat -ReleaseDirectory "D:\Release\SYNC_InsideOpen" -XxhsumPath "D:\Tools\xxhsum.exe"
```

## ZIPの内容

```text
SYNC_InsideOpen/
  SYNC_InsideOpen.auf2
  README.md
  LICENSE
  COMPONENT_NOTICES.md
```

同梱READMEはプロジェクトルートの`README.md`から生成します。画像・GIFは該当バージョンのGitタグを参照します。インストール・アンインストールは製品専用フォルダー単位です。

ZIP内の更新日はカタログの公開日で揃えます。作成したZIPとカタログJSONは、同じバージョンのGitHubリリースに登録します。
