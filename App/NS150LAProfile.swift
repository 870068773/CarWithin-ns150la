import Foundation

/// NS150LA 投屏适配的可调参数。
///
/// 车型：新大洲本田 NS150LA Pro（2026 款），5 寸 TFT 仪表，仪表自带 Wi‑Fi Direct 热点。
/// 这里只放"参数"，不放协议逻辑；协议实现在 `PxcConnection` 的 `variant == .ns150la` 分支，
/// 独立身份在 `NS150LAIdentity`。改动画质/帧率/包名只需要动本文件，不会碰到握手代码。
///
/// 参数基线来自上游 PR #105（作者 yin8086，实车 SDH-XXXXXX 单次 5 分 23 秒 / 6780 帧）：
/// 仪表协商出的投屏区域是 448×384，此处取 2 倍画布编码后再由仪表缩放。
enum NS150LAProfile {
    // MARK: - 编码画布与画质

    /// 编码画布宽度。仪表协商值为 448，取 2 倍是为缩小后保留细节；若实车出现卡顿可降为 448。
    static let canvasWidth = 896

    /// 编码画布高度。仪表协商值为 384，取 2 倍；须为偶数（H.264 4:2:0 要求）。
    static let canvasHeight = 768

    /// 目标帧率。仪表是逐帧拉取的，真实帧率由拉取节奏决定，这里只作为编码器与节拍上限。
    static let targetFPS = 30

    /// H.264 码率（bit/s）。2.4GHz Wi‑Fi Direct 带宽有限，码率过高会转成延迟；
    /// 4 Mbps 是 PR #105 的实测基线，花屏/卡顿时可下调到 3 Mbps。
    static let bitrate = 4_000_000

    /// H.264 Profile/Level。NS150LA 的仪表解码器只稳定接受 Baseline 3.1，
    /// 用默认的 Auto 档会出现协商通过但不出画，因此单独指定。取值在 CfmotoOutput 中使用。
    static let requiresBaselineLevel31 = true

    // MARK: - 连接与握手

    /// 仪表热点名前缀，完整热点名形如 `DIRECT-go-SDH-XXXXXX`，后缀 3 字节取自仪表 MAC。
    /// 仅用于界面提示与自检，代码不依赖具体后缀。
    static let hotspotPrefix = "DIRECT-go-SDH-"

    /// 向仪表声明的 Android 包名。仪表握手会校验来源包，NS150LA 只认官方互联 App 的包名；
    /// 声明成 iOS 或不声明包名都会在通道握手阶段被拒。
    static let declarePackageName = "com.sundirohonda.app"

    /// 是否对每一次仪表拉帧都回一帧长度（没有新画面时回 4 字节空帧）。
    /// NS150LA 的固件会为每次拉帧等待一个长度回复，漏回一次就卡死在等待，因此恒为 true。
    static let replyEveryPull = true
}
