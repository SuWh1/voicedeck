import SwiftUI
import VoicedeckCore

struct PillView: View {
    static let areaSize = CGSize(width: 124, height: 38)
    private static let morph = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.16)

    let dictation: Dictation
    let hover: PillHover
    let openSettings: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Look { case hidden, resting, hovered, holding, handsFree, processing }

    private var look: Look {
        switch dictation.phase {
        case .recording: dictation.isHandsFree ? .handsFree : .holding
        case .transcribing: .processing
        case .setup, .loading, .ready:
            dictation.settings.preferences.showsIdlePill ? (hover.isInside ? .hovered : .resting) : .hidden
        }
    }

    private var size: CGSize {
        switch look {
        case .hidden, .resting: CGSize(width: 40, height: 8)
        case .hovered: CGSize(width: 50, height: 30)
        case .holding: CGSize(width: 73, height: 30)
        case .handsFree: CGSize(width: 103, height: 30)
        case .processing: CGSize(width: 98, height: 30)
        }
    }

    var body: some View {
        ZStack {
            Capsule()
                .fill(look == .resting ? Color.black.opacity(0.5) : Color(white: 0.07))
                .overlay(Capsule().strokeBorder(.white.opacity(look == .resting ? 0.5 : 0.18), lineWidth: 1))
            content
        }
        .frame(width: size.width, height: size.height)
        .opacity(look == .hidden ? 0 : 1)
        .animation(reduceMotion ? nil : Self.morph, value: look)
        .frame(width: Self.areaSize.width, height: Self.areaSize.height, alignment: .bottom)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var content: some View {
        switch look {
        case .hidden:
            EmptyView()
        case .resting, .hovered:
            Button(action: startOrSetUp) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .opacity(look == .hovered ? 1 : 0)
                    .frame(width: size.width, height: size.height)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start dictating")
        case .holding:
            WaveformView(dictation: dictation)
        case .handsFree:
            HStack(spacing: 7) {
                PillButton(symbol: "xmark", label: "Discard", isBright: false) { dictation.handle(.discard) }
                WaveformView(dictation: dictation)
                PillButton(symbol: "stop.fill", label: "Finish", isBright: true) { dictation.handle(.stop) }
            }
        case .processing:
            HStack(spacing: 8) {
                WaveformView(dictation: nil)
                SpinnerView()
            }
        }
    }

    private func startOrSetUp() {
        if dictation.phase == .ready, dictation.permissions.microphone {
            dictation.handle(.startHandsFree)
        } else {
            openSettings()
        }
    }
}

private struct PillButton: View {
    let symbol: String
    let label: String
    let isBright: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(isBright ? Color.black : .white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(isBright ? Color.white : Color(white: 0.27)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct WaveformView: View {
    let dictation: Dictation?

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: dictation == nil)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let level = dictation?.level ?? 0
            HStack(spacing: 2) {
                ForEach(0..<Waveform.barCount, id: \.self) { bar in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(.white.opacity(dictation == nil ? 0.4 : 1))
                        .frame(width: 2, height: dictation == nil ? 3 : Waveform.height(bar: bar, level: level, time: time))
                }
            }
            .animation(.linear(duration: 0.06), value: level)
        }
        .frame(height: 18)
        .accessibilityElement()
        .accessibilityLabel(dictation == nil ? "Writing" : "Listening")
    }
}

private struct SpinnerView: View {
    private static let secondsPerTurn = 0.8

    var body: some View {
        TimelineView(.animation) { context in
            let turn = context.date.timeIntervalSinceReferenceDate / Self.secondsPerTurn
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .rotationEffect(.degrees(turn.truncatingRemainder(dividingBy: 1) * 360))
        }
        .frame(width: 13, height: 13)
        .accessibilityHidden(true)
    }
}

struct NoticeView: View {
    static let maximumSize = CGSize(width: 320, height: 200)

    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.07)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.18), lineWidth: 1))
    }
}
