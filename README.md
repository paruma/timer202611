# 集中タイマー

付箋のようにデスクトップの片隅に置いて使う、Windows 向けの小さなタイマーです。作業時間と、その時間でやることを一緒に確認できます。

時間は分単位で指定し、開始・一時停止できます。計測終了時には音で知らせます。また、休憩後などに開始を忘れたことに気づけるよう、停止が5分続くと色の変化と音で知らせます。

タスクはチェックリストとして追加でき、文章をクリックして編集できます。残り時間を大きく表示し、コンパクトな画面で時間の確認と操作ができることを重視しています。

Windows 版では、右クリックメニューから最前面表示・通知音の切り替えやタイマーのリセットができます。

![Windows 版のタイマー画面](docs/images/timer-windows.png)

## 名前付きパイプ

Windows 版の起動中、同じ Windows ユーザーのプログラムから `\\.\pipe\paruma.focus-timer.<Windows ユーザー SID>` に接続できます。複数のタイマーを開いた場合、この名前を最初に確保したウインドウが操作対象です。そのウインドウを閉じた後は、タイマーを新しく起動するとパイプを開きます。

1 接続につき、改行で終わる BOM なしの UTF-8 JSON を 1 行送り、JSON を 1 行受け取ります。要求は改行込みで最大 64 KiB、受信待ちは 5 秒、画面の応答待ちは 10 秒です。リモート接続は受け付けません。

| `op` | 引数と操作 |
|---|---|
| `timer_get` | `state`（`stopped` / `running` / `finished`）、`remainingMs`（残りミリ秒）、`configuredMinutes`（設定分数。入力値が無効なら `null`）を返す |
| `timer_set_minutes` | `minutes`（整数の 1〜999）を設定する。計時中はエラー |
| `timer_start` | 残り時間から開始する。終了済みなら設定時間から開始する。計時中はそのまま |
| `timer_stop` | 残り時間を保持して停止する。停止済みならそのまま |
| `timer_reset` | 停止して残り時間を設定時間に戻す |
| `task_list` | 表示順に `{id, text, done}` の配列を返す |
| `task_add` | `text` を末尾に追加し、新しい ID を返す |
| `task_update` | `id` で指定したタスクの `text` または `done`（真偽値）を更新する |
| `task_move` | `id` のタスクを `beforeId` の直前に移す。省略または `null` で末尾に移す |
| `task_remove` | `id` のタスクを削除する |

タスク名は前後の空白を除いて 1〜500 文字です。成功応答は `{"ok":true}` です。取得と追加には `result` が付きます。失敗応答は `{"ok":false,"error":"..."}` です。タスクの書き込みは画面と同じ保存先に保存してから応答します。タイムアウトや切断の後は、`timer_get` または `task_list` で状態を確認してから再送してください。

PowerShell で計時状態を取得する例です。

```powershell
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$pipe = [IO.Pipes.NamedPipeClientStream]::new('.', "paruma.focus-timer.$sid", [IO.Pipes.PipeDirection]::InOut)
try {
    $pipe.Connect(3000)
    $utf8 = [Text.UTF8Encoding]::new($false)
    $writer = [IO.StreamWriter]::new($pipe, $utf8, 1024, $true)
    $reader = [IO.StreamReader]::new($pipe, $utf8, $false, 1024, $true)
    $writer.WriteLine('{"op":"timer_get"}')
    $writer.Flush()
    $reader.ReadLine()
} finally {
    if ($writer) { $writer.Dispose() }
    if ($reader) { $reader.Dispose() }
    $pipe.Dispose()
}
```

## ダウンロード

[Releases](https://github.com/paruma/timer202611/releases) から Windows 版の ZIP をダウンロードし、展開して `focus-timer.exe` を実行してください。

## Windows 版の作成

利用対象は Windows です。Windows PowerShell でプロジェクトのルートから次のコマンドを実行してください。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\windows.ps1 -Run
```

Windows 側の Rust と Microsoft C++ Build Tools を使い、`%TEMP%\timer202611-windows-build` でビルドします。生成した実行ファイルはプロジェクトの `windows-app\focus-timer.exe` にもコピーします。`-Run` を省略するとビルドだけ行います。ソースが WSL 内にあっても使用できます。

## 開発用の起動

Windows 側に Node.js（LTS 推奨）、pnpm 12.15.0、Rust（stable・MSVC 版）、Microsoft C++ Build Tools の「C++ によるデスクトップ開発」、WebView2 が必要です。導入手順は [Tauri の前提環境](https://v2.tauri.app/start/prerequisites/)を参照してください。pnpm は `npm install --global pnpm@12.15.0` で導入できます。

Windows 側のターミナルで、プロジェクトのルートから次のコマンドを実行してください。

```sh
pnpm install --frozen-lockfile
pnpm run desktop
```

## 配布用ビルド

配布用の ZIP は GitHub Actions で生成します。`1.2.3` のようなバージョンタグを付けると、Windows 版をビルドし、実行ファイル・第三者ライセンス・対応ソースをまとめて Releases に公開します。

配布時は、ライセンス表記と対応ソースを含む ZIP 一式を使ってください。

## 画面の編集

開発時は `pnpm run hooks:install` を一度実行すると、コミット前に変更対象に応じた検査が動きます。hook は作業ツリーを検査し、自動整形はしません。部分的にステージした場合は、検査結果に未ステージの変更も含まれます。

Rust の変更後は `pnpm run format:rust` で整形し、`pnpm run check:rust` で整形確認と Clippy を実行してください。

変更後は `pnpm run check` で、HTML 内の JavaScript と `scripts/*.mjs` の構文・未定義変数などを検査できます。同じ検査を Windows ビルドの CI でも実行します。画面の見た目や操作は別途確認してください。

依存パッケージは `pnpm-workspace.yaml` の設定で、公開から7日以上経過したバージョンに制限しています。条件を満たすバージョンがない場合や公開日時を確認できない場合は、インストールを失敗させます。

画面のソースは `timer.html` です。起動・ビルド前に `scripts/prepare-frontend.mjs` がこのファイルを `dist/index.html` へコピーします。

ブラウザ版は `timer.html` を直接開いて使えます。HTML の変更は再読み込みで反映されます。

デスクトップ版では HTML を実行ファイルに組み込むため、変更を反映するには再ビルドが必要です。`pnpm run desktop` で開発している場合は、このコマンドを実行し直してください。Windows 版の実行ファイルを更新する場合は、アプリを閉じてから `scripts/windows.ps1 -Run` を実行してください。
