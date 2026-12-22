import CoreMedia

/// 録画フレームのタイムスタンプと操作時刻に共通の時計。
enum HostClock {
    static var now: CMTime { CMClockGetTime(CMClockGetHostTimeClock()) }
}
