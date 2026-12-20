import Foundation

/// The sizes inside an app (proposal #66): the werkbank page fills the window but for a
/// 40 px peek strip, and the sessions sit below it, reached by scrolling down.
/// `size` is the main area between the top bar and the footer.
public struct ProjectLayout: Equatable {
    public static let gutter: CGFloat = 16
    public static let topSpace: CGFloat = 20
    public static let strip: CGFloat = 40
    public static let pageFloor: CGFloat = 400

    public let sessionCount: Int
    public let pageWidth: CGFloat
    public let pageHeight: CGFloat
    /// The peek strip under the page that holds the "sessions below" bar; 0 without sessions.
    public let stripHeight: CGFloat
    /// The part below the strip where the edges run down to the panels.
    public let edgeHeight: CGFloat
    public let panelSize: CGSize
    /// Panel width plus the gap between two panels.
    public let pitch: CGFloat
    /// Width of the session row; wider than the window when many sessions are open.
    public let rowWidth: CGFloat

    public init(size: CGSize, sessionCount n: Int) {
        sessionCount = max(n, 0)
        pageWidth = max(size.width - 2 * Self.gutter, 0)
        stripHeight = sessionCount == 0 ? 0 : Self.strip
        pageHeight = max(size.height - Self.topSpace - stripHeight, Self.pageFloor)
        edgeHeight = max(size.height * 0.1, 60)
        // The #59 design's proportions for the panels: 23.6% x 34%, 80 px apart at 1440 wide.
        panelSize = CGSize(width: max(size.width * 0.236, 260), height: max(size.height * 0.34, 280))
        pitch = panelSize.width + 80 * size.width / 1440
        rowWidth = max(size.width, CGFloat(sessionCount) * pitch)
    }

    /// Where edge `i` leaves the page's bottom edge, in session-row coordinates:
    /// spread evenly over the page's width (over the row when it is wider than the window).
    public func edgeStart(_ i: Int) -> CGFloat {
        let span = rowWidth - 2 * Self.gutter
        return Self.gutter + span * CGFloat(i + 1) / CGFloat(sessionCount + 1)
    }

    /// The middle of panel `i`, where its edge ends, in session-row coordinates.
    public func edgeEnd(_ i: Int) -> CGFloat {
        rowWidth / 2 + (CGFloat(i) - CGFloat(sessionCount - 1) / 2) * pitch
    }
}
