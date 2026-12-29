public struct TalkControl: Equatable, Sendable {
    public enum Input: Sendable { case talkKeyDown, talkKeyUp, otherInput, startHandsFree, stop, discard }
    public enum Action: Sendable { case none, start, finish, cancel }

    private enum Mode: Equatable {
        case idle(lastTap: Double?)
        case holding(since: Double)
        case handsFree
    }

    static let shortestHold = 0.3
    static let doubleTapGap = 0.4

    private let mode: Mode

    public init() {
        self.init(.idle(lastTap: nil))
    }

    private init(_ mode: Mode) {
        self.mode = mode
    }

    public var isHandsFree: Bool { mode == .handsFree }

    public func handling(_ input: Input, at time: Double) -> (TalkControl, Action) {
        switch (mode, input) {
        case (.idle(let lastTap?), .talkKeyDown) where time - lastTap < Self.doubleTapGap:
            (TalkControl(.handsFree), .start)
        case (.idle, .talkKeyDown):
            (TalkControl(.holding(since: time)), .start)
        case (.idle, .startHandsFree):
            (TalkControl(.handsFree), .start)
        case (.holding(let start), .talkKeyUp) where time - start < Self.shortestHold:
            (TalkControl(.idle(lastTap: time)), .cancel)
        case (.holding, .talkKeyUp), (.handsFree, .talkKeyDown), (.handsFree, .stop):
            (TalkControl(), .finish)
        case (.holding, .otherInput), (.holding, .discard), (.handsFree, .discard):
            (TalkControl(), .cancel)
        default:
            (self, .none)
        }
    }
}
