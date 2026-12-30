#if DEBUG
import SwiftUI
import UIKit

struct NetworkPayloadView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case pretty = "Pretty"
        case raw = "Raw"

        var id: Self { self }
    }

    private struct Match {
        let line: Int
        let range: NSRange
    }

    let direction: NetworkLogDirection
    let payload: NetworkLogPayload
    let back: () -> Void
    let copy: (String) -> Void
    let share: (String) -> Void
    private let prettyDocument: NetworkCodeDocument
    private let rawDocument: NetworkCodeDocument

    @State private var mode: Mode = .pretty
    @State private var wraps = false
    @State private var query = ""
    @State private var folded: Set<Int> = []
    @State private var matches: [Match] = []
    @State private var matchIndicesByLine: [Int: [Int]] = [:]
    @State private var activeMatch = 0

    init(
        direction: NetworkLogDirection, payload: NetworkLogPayload,
        back: @escaping () -> Void, copy: @escaping (String) -> Void, share: @escaping (String) -> Void
    ) {
        self.direction = direction
        self.payload = payload
        self.back = back
        self.copy = copy
        self.share = share
        prettyDocument = NetworkCodeDocument(text: payload.pretty, canFold: payload.format == .json)
        rawDocument = NetworkCodeDocument(text: payload.raw, canFold: false)
        if payload.format != .json {
            _mode = State(initialValue: .raw)
        }
    }

    private var document: NetworkCodeDocument { mode == .pretty ? prettyDocument : rawDocument }
    private var activeText: String { mode == .pretty ? prettyDocument.text : rawDocument.text }

    var body: some View {
        VStack(spacing: 6) {
            NetworkLogNavigationBar(title: direction.rawValue, backTitle: "Detail", back: back) {
                HStack(spacing: 0) {
                    NetworkLogIconButton(icon: "doc.on.doc", label: "Copy payload") { copy(activeText) }
                    NetworkLogIconButton(icon: "square.and.arrow.up", label: "Share payload") { share(activeText) }
                }
            }

            VStack(spacing: 5) {
                NetworkLogSearchField(placeholder: "Find in payload", query: $query)
                HStack(spacing: 8) {
                    if payload.format == .json {
                        NetworkLogSegments(selection: $mode)
                            .frame(maxWidth: 214)
                    }
                    Spacer(minLength: 0)
                    Toggle(isOn: $wraps) {
                        Label("Wrap", systemImage: "text.alignleft")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(NetworkLogStyle.secondary)
                    }
                    .toggleStyle(.switch)
                    .tint(NetworkLogStyle.blue)
                    .fixedSize()
                    .frame(minHeight: 44)
                }

                codePanel
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .background(NetworkLogStyle.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var codePanel: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                codeHeader { offset in
                    guard !matches.isEmpty else { return }
                    activeMatch = (activeMatch + offset + matches.count) % matches.count
                    folded.removeAll()
                    let line = matches[activeMatch].line
                    withAnimation(.easeInOut(duration: 0.18)) { proxy.scrollTo(line, anchor: .topLeading) }
                }

                GeometryReader { geometry in
                    let width = wraps ? geometry.size.width : max(geometry.size.width, document.unwrappedWidth)

                    ScrollView(wraps ? .vertical : [.vertical, .horizontal]) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(document.visibleLines(folded: folded)) { line in
                                codeRow(line)
                                    .id(line.id)
                            }
                        }
                        .frame(width: width, alignment: .leading)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .contentShape(Rectangle())
                    .scrollDismissesKeyboard(.interactively)
                    .defaultScrollAnchor(.topLeading)
                    .background(alignment: .leading) {
                        NetworkLogStyle.search.frame(width: NetworkCodeDocument.gutterWidth)
                    }
                }
            }
            .onChange(of: query) { refreshSearch(proxy) }
            .onChange(of: mode) { refreshSearch(proxy) }
        }
        .background(NetworkLogStyle.code)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay {
            RoundedRectangle(cornerRadius: 13)
                .strokeBorder(NetworkLogStyle.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func codeHeader(moveMatch: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.text")
                .foregroundStyle(NetworkLogStyle.secondary)
                .accessibilityHidden(true)
            Text(payload.metadata)
                .fontWeight(.medium)
            Spacer(minLength: 3)
            if query.isEmpty {
                Text(document.lines.count == 1 ? "1 line" : "\(document.lines.count) lines")
                    .foregroundStyle(NetworkLogStyle.secondary)
            } else {
                Text(matches.isEmpty ? "No matches" : "\(activeMatch + 1) of \(matches.count)")
                    .foregroundStyle(NetworkLogStyle.secondary)
                    .monospacedDigit()
                if !matches.isEmpty {
                    NetworkLogIconButton(icon: "chevron.up", label: "Previous match") { moveMatch(-1) }
                    NetworkLogIconButton(icon: "chevron.down", label: "Next match") { moveMatch(1) }
                }
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 12)
        .frame(minHeight: 39)
        .background(NetworkLogStyle.surface)
        .overlay(alignment: .bottom) { NetworkLogStyle.border.frame(height: 1) }
    }

    private func codeRow(_ line: NetworkCodeDocument.Line) -> some View {
        let lineMatches = (matchIndicesByLine[line.id] ?? []).map { (matches[$0].range, $0 == activeMatch) }
        let isFolded = line.end != nil && folded.contains(line.id)
        let source = isFolded ? line.text + " …" : line.text

        return HStack(alignment: .top, spacing: 0) {
            HStack(spacing: 2) {
                Text(String(line.id + 1))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(NetworkLogStyle.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityHidden(true)
                if line.end != nil {
                    Button {
                        if isFolded { folded.remove(line.id) } else { folded.insert(line.id) }
                    } label: {
                        Image(systemName: isFolded ? "chevron.right" : "chevron.down")
                            .font(.system(size: 8))
                            .foregroundStyle(NetworkLogStyle.secondary)
                            .frame(width: 15, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(isFolded ? "Expand" : "Collapse") JSON at line \(line.id + 1)")
                } else {
                    Color.clear.frame(width: 15)
                }
            }
            .frame(width: NetworkCodeDocument.gutterWidth, height: 24)
            .background(NetworkLogStyle.search)

            Text(NetworkCodeSyntax.highlight(source, json: payload.format == .json, matches: lineMatches))
                .font(.system(size: NetworkCodeDocument.fontSize, design: .monospaced))
                .fixedSize(horizontal: !wraps, vertical: true)
                .frame(minHeight: 24, alignment: .leading)
                .padding(.horizontal, NetworkCodeDocument.lineInset)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func refreshSearch(_ proxy: ScrollViewProxy) {
        activeMatch = 0
        matches = []
        matchIndicesByLine = [:]
        guard !query.isEmpty else { return }
        folded.removeAll()
        for line in document.lines {
            let text = line.text as NSString
            var remaining = NSRange(location: 0, length: text.length)
            while remaining.length > 0 {
                let found = text.range(of: query, options: .caseInsensitive, range: remaining)
                guard found.location != NSNotFound, found.length > 0 else { break }
                matchIndicesByLine[line.id, default: []].append(matches.count)
                matches.append(Match(line: line.id, range: found))
                let afterMatch = NSMaxRange(found)
                remaining = NSRange(location: afterMatch, length: text.length - afterMatch)
            }
        }
        if let line = matches.first?.line {
            withAnimation(.easeInOut(duration: 0.18)) { proxy.scrollTo(line, anchor: .topLeading) }
        }
    }
}

private struct NetworkCodeDocument {
    static let fontSize: CGFloat = 13
    static let gutterWidth: CGFloat = 43
    static let lineInset: CGFloat = 9

    struct Line: Identifiable {
        let id: Int
        let text: String
        var end: Int?
    }

    let text: String
    let lines: [Line]
    let unwrappedWidth: CGFloat

    init(text: String, canFold: Bool) {
        self.text = text
        var lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .enumerated().map { Line(id: $0.offset, text: String($0.element)) }
        if canFold {
            var openings: [Int] = []
            for line in lines.indices {
                let trimmed = lines[line].text.trimmingCharacters(in: .whitespaces)
                if trimmed.first == "}" || trimmed.first == "]", let start = openings.popLast() {
                    lines[start].end = line
                }
                if trimmed.last == "{" || trimmed.last == "[" {
                    openings.append(line)
                }
            }
        }
        self.lines = lines
        // Size the canvas from all lines so the lazy rows cannot shrink its horizontal range.
        let font = UIFont.monospacedSystemFont(ofSize: Self.fontSize, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let widestLine = lines.map { line in
            let text = line.end == nil ? line.text : line.text + " …"
            return (text as NSString).size(withAttributes: attributes).width
        }.max() ?? 0
        unwrappedWidth = ceil(widestLine) + Self.gutterWidth + Self.lineInset * 2
    }

    func visibleLines(folded: Set<Int>) -> [Line] {
        guard !folded.isEmpty else { return lines }
        var visible: [Line] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            visible.append(line)
            index = folded.contains(index) ? (line.end ?? index) + 1 : index + 1
        }
        return visible
    }
}

struct NetworkPayloadPreview: View {
    let payload: NetworkLogPayload

    var body: some View {
        let lines = payload.pretty.split(maxSplits: 10, omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let snippet = lines.count > 10 ? lines.prefix(10).joined(separator: "\n") + "\n…" : lines.joined(separator: "\n")
        Text(NetworkCodeSyntax.highlight(snippet, json: payload.format == .json))
            .font(.system(size: 12, design: .monospaced))
            .lineSpacing(4)
            .lineLimit(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .networkLogCard(radius: 9, fill: NetworkLogStyle.code)
    }
}

private enum NetworkCodeSyntax {
    private static let tokens = try! NSRegularExpression(
        pattern: #"("(?:\\.|[^"\\])*")(\s*:)?|\b(true|false|null)\b|(?<![\w.])-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?"#
    )

    static func highlight(_ source: String, json: Bool, matches: [(NSRange, Bool)] = []) -> AttributedString {
        var result = AttributedString(source)
        if json {
            let range = NSRange(source.startIndex..., in: source)
            for token in tokens.matches(in: source, range: range) {
                let isString = token.range(at: 1).location != NSNotFound
                let color: Color
                if isString {
                    color = token.range(at: 2).location == NSNotFound ? NetworkLogStyle.green : NetworkLogStyle.purple
                } else {
                    color = token.range(at: 3).location == NSNotFound ? NetworkLogStyle.orange : NetworkLogStyle.blue
                }
                let range = isString ? token.range(at: 1) : token.range
                if let indices = attributedRange(range, source: source, result: result) {
                    result[indices].foregroundColor = color
                }
            }
        }

        for (range, active) in matches {
            if let indices = attributedRange(range, source: source, result: result) {
                result[indices].backgroundColor = Color.yellow.opacity(active ? 0.63 : 0.30)
            }
        }
        return result
    }

    private static func attributedRange(
        _ range: NSRange, source: String, result: AttributedString
    ) -> Range<AttributedString.Index>? {
        guard let range = Range(range, in: source),
              let start = AttributedString.Index(range.lowerBound, within: result),
              let end = AttributedString.Index(range.upperBound, within: result) else { return nil }
        return start..<end
    }
}
#endif
