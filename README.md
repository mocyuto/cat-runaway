# おふろはイヤ！

[リリース一覧](https://github.com/mocyuto/cat-runaway/releases) · [設計書](DESIGN.md)

リリースの `Cat-Runaway-macOS.zip` を展開し、Appleシリコン搭載のMacで「Cat Runaway Sound.app」を開き、Returnで開始します。Godotのインストールは不要です。アドホック署名のみで、Appleの公証は受けていません。

**逃げると毎秒1点、飼い主から5m以内なら毎秒2点です。** 壁や家具越しでも距離で判定します。画面上部には得点、現在の倍率、逃げた時間が並びます。たとえば30秒逃げて、そのうち12秒が2倍なら42点です。

逃げた時間が30秒、75秒、120秒になると飼い主が本気になり、足が速く、猫を見つけるのが早く、走る音にも気づきやすくなります。歩きながら左右も見回し、見失った場所や物音がした場所へ急いで向かいます。画面上部のメッセージが合図です。

休憩中やほかのアプリを操作している間は加点されません。捕まったときに最高スコアをMac（ブラウザ版ではブラウザ）に保存します。以前の最長時間は別ファイルに残ります。

ソファ裏からWで前に進み、左を向いてキッチンや廊下へ。画面の足跡で飼い主の方向と距離、目の開き具合で見つかりそうな度合いが分かります。飼い主が家具の前でかがんだら、反対側に抜けるチャンスです。黄色い枠に肉球マークが付いた穴は猫だけが通れます。

| 操作 | 内容 |
| --- | --- |
| WASD | 歩く。低い場所では自動で腹ばいになる |
| Shift ＋ 移動 | 走る。近くの飼い主が足音に反応する。続けて8秒走ると息切れして、少しの間走れない |
| マウス、トラックパッド、左右キー | 見回す |
| Esc | 休憩・地図・再開。スライダーで「BGM」と「効果音・声」の音量を調整。左右キーで感度調整、Rでやり直し |
| M | 消音・解除 |
| Return | 捕まったらもう一度遊ぶ |
| 「Xで共有」 | 捕まった後の画面でクリックすると、得点とゲームのURLが入ったXの投稿画面をブラウザで開く |

走ると体力が減り、歩くか止まると回復します。隠れている間は2倍の速さで回復します。体力は画面左上に出ます。

飼い主は猫を発見すると「見つけた！」、見失うと「どこ行ったの？」と声をかけます。追跡中はテンポの速い曲に切り替わります。飼い主が近づくとBGMが小さくなり、スリッパの音で方向と距離が分かります。家具の前で衣擦れが聞こえたら、のぞき込む合図です。

消音中も飼い主は猫が走る音やカーテンの音に反応します。音量設定はアプリを閉じるまで有効です。

## 開発

[Godot 4.8](https://godotengine.org/) と同じバージョンのmacOS・Web書き出しテンプレートを使います。プロジェクトのルートで以下を実行します。

```sh
godot --headless --import
godot --headless --script tests/play.gd
godot --headless --script tests/sound.gd
mkdir -p dist
godot --headless --export-release macOS "dist/Cat Runaway Sound.app"
```

画面確認には `mkdir -p .tools` の後に `godot --script tests/views.gd` を実行します。12場面のPNGを `.tools/` に保存します。

## ブラウザ版

キーボードのあるパソコンのブラウザで <https://yutosuzuki.com/games/cat-runaway/> を開くと遊べます。mainにマージすると自動で公開されます。公開時に、フォントは `game/*.gd` に書かれている文字と半角英数字・記号だけに絞ります。

ローカルで動かす場合は次のコマンドを実行し、<http://localhost:8060> を開きます。`index.html` を直接開いても動きません。

```sh
mkdir -p dist/web
godot --headless --export-release Web dist/web/index.html
python3 -m http.server 8060 --bind 127.0.0.1 --directory dist/web
```

Escで休憩し、Returnか「つづける」で再開します。別のタブやアプリに移ると自動で休憩になります。マウスで見回せないときは画面をクリックします。

## Mac版のリリース

公開せずに確認する場合は、[macOS リリース](https://github.com/mocyuto/cat-runaway/actions/workflows/release.yml) の「Run workflow」を実行します。ゲームと音声のテスト後、ZIPを展開し、アプリの署名、実行ファイル、ゲームデータを検証します。手動実行では配布ファイルをアップロードしません。

ローカルでは `bash scripts/package-macos.sh` で同じ検証を行い、`dist/` にZIPとSHA-256チェックサムを作成できます。`godot` がパスにない場合は環境変数 `GODOT` に実行ファイルのパスを指定します。

公開する場合は、対象コミットに `vX.Y.Z` 形式のタグを付け、そのタグをプッシュします。タグの番号がアプリのバージョンになり、検証に成功するとGitHub ReleasesにZIPとチェックサムが公開されます。以下は `v2.3.2` の例です。

```sh
git tag v2.3.2
git push origin v2.3.2
```

[Godotのライセンス](GODOT-LICENSE.txt) · [ブラウザ版のフォント（Zen Maru Gothic）のライセンス](fonts/OFL.txt)
