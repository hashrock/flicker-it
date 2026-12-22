# flicker-it(仮称)

録画したウィンドウから「操作していないのに動いた箇所」を探す macOS アプリ。

動画を開くか録画すると、次の 3 つを指摘します。押すとその時刻へ飛び、場所を動画に重ねて示します。

- 操作していないのに動いた
- 操作の後、落ち着くまでに何度も変化した
- 続けてクリックした場所が離れている

境目の値は仮のもので、`Sources/FlickerCore/FindingThresholds.swift` にまとめています。操作の記録がない動画では指摘を出しません。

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
- 操作の記録(時刻と、移動・クリックの位置)に追加の権限は要りません。どのキーを押したかは取得も記録もしません
