# flicker-it(仮称)

録画したウィンドウから「操作していないのに動いた箇所」を探す macOS アプリ。

## 起動

```sh
scripts/build-app.sh && open build/flicker-it.app
```

録画は `~/Movies/flicker-it/` に、動画・操作時刻(`.operations.json`)・解析結果(`.changes.json`)の 3 つで保存します。

コマンドラインで解析だけする場合(結果は JSON):

```sh
swift run -c release flicker-analyze 動画.mov
```

テストは `scripts/test.sh`。

## 権限

- **画面収録**: 録画するときに macOS が求めたら許可してください。動画を開くだけなら不要です
- 操作の記録(時刻と、ポインタを動かした位置)に追加の権限は要りません。どのキーを押したかは取得も記録もしません
