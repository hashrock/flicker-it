import CoreGraphics

/// 指摘を出すかどうかの境目。どれも実録画で確かめていない仮の値。長さは動画のピクセル。
enum FindingThresholds {
    /// 始まりの差がこの秒数以内なら、同時に起きた 1 回の変化と数える
    static let simultaneous = 0.1
    /// 2 つの範囲の重なり(共通部分 ÷ 全体)がこれ以上なら同じ場所とみなす
    static let samePlaceOverlap = 0.5
    /// 縦横ともこれ以下なら、文字カーソルほどの小さな変化とみなす
    static let caretSize = CGSize(width: 32, height: 80)

    /// 操作への反応が終わってから、この秒数以内に次が始まれば続きとみなす
    static let settlingGap = 1.0
    /// 操作からこの秒数を過ぎて始まった変化は、続いていても数えない
    static let settlingLimit = 10.0
    /// 落ち着くまでの変化がこの回数以上なら指摘する
    static let settlingSteps = 3
    /// ポインタの近くで始まった変化のうち、画面のこの割合以下のものはホバーの反応として数えない
    static let settlingHoverArea = 0.02
    /// 同じ場所の変化がこの回数以上、ほぼ等間隔で続けば点滅とみなす。落ち着くまでの変化には数えない
    static let blinkCount = 5
    static let blinkIntervalTolerance = 0.2

    /// 同じ種類の操作がこの秒数以内に続けば、ひと続きの操作とみなす
    static let gestureGap = 0.5

    /// クリック間の距離が、画面の対角線のこの割合以上なら指摘する
    static let clickDistance = 0.5
    /// これより間の空いたクリックは、ひと続きの作業とみなさない
    static let clickInterval = 10.0
}
