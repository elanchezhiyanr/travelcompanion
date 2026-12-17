import PlayCore
import SwiftUI
import UIKit

struct LetterRushScreen: View {
    @State private var session: GameSession<LetterRush>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            LetterRushBoard(session: session)
        }
    }
}

private struct LetterRushBoard: View {
    let session: GameSession<LetterRush>
    @State private var deadline: Date?
    @State private var secondsLeft = 0
    @State private var path: [Int] = []
    @State private var words: [String] = []
    @State private var rejectedWord: String?
    @State private var isShaken = false
    @State private var didSubmit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var state: LetterRush.State { session.view }
    private var canPlay: Bool { session.actingSeat != nil && session.handoffSeat == nil && !didSubmit }
    private var currentWord: String { path.map { state.tiles[$0] }.joined().uppercased() }

    var body: some View {
        ScrollView {
            VStack(spacing: PlayTheme.spacing) {
                if session.status.isFinished {
                    results
                } else if canPlay {
                    if deadline == nil {
                        Button("Start") {
                            secondsLeft = state.seconds
                            deadline = Date.now.addingTimeInterval(TimeInterval(state.seconds))
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        activeBoard
                    }
                }
            }
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
        }
        .safeAreaPadding(.bottom, session.status.isFinished ? 200 : 0)
        .onChange(of: session.setup.round) { reset() }
        .onChange(of: session.actingSeat) { reset() }
        .task(id: deadline) {
            guard let deadline else { return }
            while !Task.isCancelled && canPlay {
                secondsLeft = max(0, Int(ceil(deadline.timeIntervalSinceNow)))
                if secondsLeft == 0 {
                    submit()
                    return
                }
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
        .task(id: rejectedWord) {
            guard rejectedWord != nil else { return }
            if !reduceMotion {
                for offset in [true, false, true, false] {
                    withAnimation(.linear(duration: 0.07)) { isShaken = offset }
                    try? await Task.sleep(for: .milliseconds(70))
                    guard !Task.isCancelled else { return }
                }
            }
            try? await Task.sleep(for: .milliseconds(450))
            if !Task.isCancelled { rejectedWord = nil }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: words.count) { old, new in new > old }
        .sensoryFeedback(.impact(weight: .light), trigger: session.revision)
    }

    private var activeBoard: some View {
        VStack(spacing: PlayTheme.spacing) {
            Text(Duration.seconds(secondsLeft).formatted(.time(pattern: .minuteSecond)))
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(secondsLeft < 10 ? Color.red : Color.primary)
                .accessibilityLabel("\(secondsLeft) seconds left")
            grid
                .offset(x: isShaken ? 5 : 0)
            Text(rejectedWord ?? (currentWord.isEmpty ? " " : currentWord))
                .font(.headline)
                .foregroundStyle(rejectedWord == nil ? Color.primary : Color.red)
                .accessibilityHidden(rejectedWord == nil && currentWord.isEmpty)
            HStack {
                Button("Check word", action: checkWord)
                    .disabled(path.isEmpty)
                Spacer()
                Button("Done", action: submit)
                    .buttonStyle(.borderedProminent)
            }
            Text("\(words.reduce(0) { $0 + LetterRush.points(for: $1) }) points")
                .font(.headline)
            wordList(words, shared: [])
        }
    }

    private var grid: some View {
        GeometryReader { geometry in
            let gap: CGFloat = 5
            let size = state.size
            let side = max(0, (geometry.size.width - CGFloat(size - 1) * gap) / CGFloat(size))
            let stride = side + gap
            ZStack {
                VStack(spacing: gap) {
                    ForEach(0..<size, id: \.self) { row in
                        HStack(spacing: gap) {
                            ForEach(0..<size, id: \.self) { column in
                                let index = row * size + column
                                Button {
                                    select(index)
                                } label: {
                                    Text(state.tiles[index])
                                        .font(.largeTitle.bold())
                                        .minimumScaleFactor(0.4)
                                        .lineLimit(1)
                                        .frame(width: side, height: side)
                                        .background(
                                            path.contains(index) ? Color.accentColor.opacity(0.2) : PlayTheme.surface,
                                            in: RoundedRectangle(cornerRadius: Theme.radius)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Row \(row + 1), column \(column + 1), \(state.tiles[index])")
                                .accessibilityAddTraits(path.contains(index) ? .isSelected : [])
                            }
                        }
                    }
                }
                Path { line in
                    for (offset, index) in path.enumerated() {
                        let center = CGPoint(x: CGFloat(index % size) * stride + side / 2,
                                             y: CGFloat(index / size) * stride + side / 2)
                        if offset == 0 { line.move(to: center) } else { line.addLine(to: center) }
                    }
                }
                .stroke(Color.accentColor.opacity(0.75), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        selectTile(at: value.startLocation, stride: stride, side: side, onlyIfEmpty: true)
                        selectTile(at: value.location, stride: stride, side: side)
                    }
                    .onEnded { _ in checkWord() }
            )
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func selectTile(at point: CGPoint, stride: CGFloat, side: CGFloat, onlyIfEmpty: Bool = false) {
        guard stride > 0, point.x >= 0, point.y >= 0, !onlyIfEmpty || path.isEmpty else { return }
        let row = Int(point.y / stride)
        let column = Int(point.x / stride)
        guard row < state.size, column < state.size, point.x - CGFloat(column) * stride <= side,
              point.y - CGFloat(row) * stride <= side else { return }
        select(row * state.size + column)
    }

    private func select(_ index: Int) {
        guard canPlay else { return }
        if path.count >= 2 && path[path.count - 2] == index {
            path.removeLast()
        } else if !path.contains(index), path.last.map({ LetterRush.touches($0, index, size: state.size) }) ?? true {
            rejectedWord = nil
            isShaken = false
            path.append(index)
        }
    }

    private func checkWord() {
        guard canPlay, !path.isEmpty else { return }
        let word = currentWord
        path.removeAll()
        let lower = word.lowercased()
        let range = NSRange(lower.startIndex..<lower.endIndex, in: lower)
        if word.count >= 3, !words.contains(word),
           UITextChecker().rangeOfMisspelledWord(in: lower, range: range, startingAt: 0, wrap: false, language: "en").location == NSNotFound {
            words.append(word)
        } else {
            rejectedWord = word
        }
    }

    private var results: some View {
        let shared = LetterRush.sharedWords(in: state)
        return VStack(alignment: .leading, spacing: PlayTheme.spacing) {
            ForEach(state.order, id: \.self) { seat in
                Text(session.name(of: seat)).font(.headline)
                wordList(state.words[seat.index], shared: shared)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func wordList(_ words: [String], shared: Set<String>) -> some View {
        LetterRushWordFlow(spacing: 8) {
            ForEach(words, id: \.self) { word in
                Text(word)
                    .strikethrough(shared.contains(word))
                    .accessibilityValue(shared.contains(word) ? "Shared word" : "")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func submit() {
        guard canPlay else { return }
        didSubmit = true
        session.send(.submit(words: words))
    }

    private func reset() {
        deadline = nil
        path = []
        words = []
        rejectedWord = nil
        isShaken = false
        didSubmit = false
    }
}

private struct LetterRushWordFlow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = arrange(subviews, width: bounds.width).positions
        for (view, position) in zip(subviews, positions) {
            view.place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (size: CGSize, positions: [CGPoint]) {
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            widest = max(widest, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: widest, height: y + rowHeight), positions)
    }
}
