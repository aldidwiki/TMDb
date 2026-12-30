#if DEBUG
import SwiftUI

struct NetworkLogDetailView: View {
    private enum Section: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case request = "Request"
        case response = "Response"

        var id: Self { self }
    }

    @State private var selectedID: UUID
    @State private var section: Section = .overview
    let entries: [NetworkLogEntry]
    let orderedIDs: [UUID]
    let back: () -> Void
    let copy: (String) -> Void
    let openPayload: (UUID, NetworkLogDirection) -> Void

    init(
        selectedID: UUID, entries: [NetworkLogEntry], orderedIDs: [UUID],
        back: @escaping () -> Void, copy: @escaping (String) -> Void,
        openPayload: @escaping (UUID, NetworkLogDirection) -> Void
    ) {
        _selectedID = State(initialValue: selectedID)
        self.entries = entries
        self.orderedIDs = orderedIDs
        self.back = back
        self.copy = copy
        self.openPayload = openPayload
    }

    var body: some View {
        VStack(spacing: 6) {
            NetworkLogNavigationBar(title: "Request Detail", backTitle: "Logs", back: back) {
                HStack(spacing: 0) {
                    stepButton("chevron.up", label: "Previous request", offset: -1)
                    stepButton("chevron.down", label: "Next request", offset: 1)
                }
            }

            if let entry = entries.first(where: { $0.id == selectedID }) {
                summary(entry)
                    .padding(.horizontal, 16)
                NetworkLogSegments(selection: $section)
                    .padding(.horizontal, 16)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if section != .response { request(entry) }
                        if section != .request { response(entry) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 3)
                    .padding(.bottom, 16)
                }
                .id(InspectorPosition(id: selectedID, section: section))
            } else {
                ContentUnavailableView("Request unavailable", systemImage: "doc")
            }
        }
        .background(NetworkLogStyle.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private struct InspectorPosition: Hashable {
        let id: UUID
        let section: Section
    }

    private func stepButton(_ icon: String, label: String, offset: Int) -> some View {
        let next = neighbor(offset)
        return NetworkLogIconButton(icon: icon, label: label) {
            if let next { selectedID = next }
        }
        .disabled(next == nil)
        .opacity(next == nil ? 0.35 : 1)
    }

    private func neighbor(_ offset: Int) -> UUID? {
        guard let index = orderedIDs.firstIndex(of: selectedID) else { return nil }
        let candidates = offset < 0
            ? Array(orderedIDs[..<index].reversed())
            : Array(orderedIDs.dropFirst(index + 1))
        return candidates.first { id in entries.contains { $0.id == id } }
    }

    private func summary(_ entry: NetworkLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                NetworkLogBadge.method(entry.method)
                Text(entry.endpoint)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Text(entry.url?.absoluteString ?? "—")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(NetworkLogStyle.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: 7) {
                NetworkLogBadge.status(entry)
                if let reason = entry.statusReason {
                    Text(reason)
                        .font(.system(size: 14, weight: .semibold))
                }
                Spacer()
                Label(entry.timeText, systemImage: "clock")
                    .font(.system(size: 12))
                    .foregroundStyle(NetworkLogStyle.secondary)
                    .monospacedDigit()
            }

            HStack(spacing: 4) {
                Text(entry.date, format: .dateTime.month(.abbreviated).day().year())
                Text("·")
                Text(entry.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).second(.twoDigits))
            }
            .font(.system(size: 12))
            .foregroundStyle(NetworkLogStyle.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .networkLogCard(radius: 14)
    }

    private func request(_ entry: NetworkLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Request", icon: "arrow.up.right", fill: NetworkLogStyle.blueFill, color: NetworkLogStyle.blue)
            urlCard("URL", url: entry.url)
            disclosure(
                "Headers", metadata: "\(entry.requestHeaders.count) headers",
                payload: .headers(entry.requestHeaders), empty: "No request headers",
                isExpanded: section == .request
            )
            bodyCard(.request, entry: entry, isExpanded: section == .request)
        }
    }

    private func response(_ entry: NetworkLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Response", icon: "arrow.down.left", fill: NetworkLogStyle.tealFill, color: NetworkLogStyle.teal)

            if NetworkLogFilter.pending.matches(entry) {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Waiting for response…")
                        .font(.system(size: 14, weight: .medium))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .networkLogCard()
                metrics(entry)
                urlCard("URL", url: nil)
            } else if let failure = entry.failure {
                failureCard(failure, time: entry.timeText)
                bodyCard(.response, entry: entry, isExpanded: true)
            } else {
                urlCard(entry.responseURL == entry.url ? "URL" : "Final URL", url: entry.responseURL)
                metrics(entry)
                bodyCard(.response, entry: entry, isExpanded: true)
                if !entry.responseHeaders.isEmpty {
                    disclosure(
                        "Headers", metadata: "\(entry.responseHeaders.count) headers",
                        payload: .headers(entry.responseHeaders), empty: "No response headers",
                        isExpanded: false
                    )
                }
            }
        }
    }

    private func sectionHeader(_ title: String, icon: String, fill: Color, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 30, height: 30)
                .background(fill, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func urlCard(_ label: String, url: URL?) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.system(size: 12))
                    .foregroundStyle(NetworkLogStyle.secondary)
                Text(url?.absoluteString ?? "—")
                    .font(.system(size: 12, design: .monospaced))
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            if let url {
                NetworkLogIconButton(icon: "doc.on.doc", label: "Copy \(label)") {
                    copy(url.absoluteString)
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, url == nil ? 12 : 6)
        .networkLogCard()
    }

    private func metrics(_ entry: NetworkLogEntry) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("HTTP Status Code")
                    .font(.system(size: 12))
                    .foregroundStyle(NetworkLogStyle.secondary)
                if entry.statusCode == nil {
                    Text("—").font(.system(size: 14, weight: .semibold))
                } else {
                    NetworkLogBadge.status(entry, includesReason: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle()
                .fill(NetworkLogStyle.border)
                .frame(width: 1, height: 31)
            VStack(alignment: .leading, spacing: 4) {
                Text("Response Time")
                    .font(.system(size: 12))
                    .foregroundStyle(NetworkLogStyle.secondary)
                Label(entry.timeText, systemImage: "clock")
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .networkLogCard()
    }

    private func failureCard(_ failure: NetworkLogEntry.Failure, time: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(failure.title, systemImage: "exclamationmark.circle")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(NetworkLogStyle.red)
            Text(failure.message)
                .font(.system(size: 14))
            Divider()
            HStack {
                Text("Elapsed request duration")
                    .foregroundStyle(NetworkLogStyle.secondary)
                Spacer()
                Text(time).fontWeight(.semibold).monospacedDigit()
            }
            .font(.system(size: 12))
        }
        .padding(12)
        .networkLogCard()
    }

    private func bodyCard(_ direction: NetworkLogDirection, entry: NetworkLogEntry, isExpanded: Bool) -> some View {
        let payload = direction.payload(in: entry)
        return disclosure(
            direction.rawValue, metadata: payload?.metadata, payload: payload,
            empty: direction == .request ? "No request body" : "No response body",
            isExpanded: isExpanded || payload == nil,
            expand: payload?.isShareable == true ? { openPayload(entry.id, direction) } : nil
        )
    }

    private func disclosure(
        _ title: String, metadata: String?, payload: NetworkLogPayload?, empty: String,
        isExpanded: Bool, expand: (() -> Void)? = nil
    ) -> some View {
        NetworkLogDisclosure(
            title: title, metadata: metadata, payload: payload, empty: empty,
            initiallyExpanded: isExpanded, copy: copy, expand: expand
        )
    }
}

private struct NetworkLogDisclosure: View {
    let title: String
    let metadata: String?
    let payload: NetworkLogPayload?
    let empty: String
    let copy: (String) -> Void
    let expand: (() -> Void)?
    @State private var isExpanded: Bool

    init(
        title: String, metadata: String?, payload: NetworkLogPayload?, empty: String,
        initiallyExpanded: Bool, copy: @escaping (String) -> Void, expand: (() -> Void)?
    ) {
        self.title = title
        self.metadata = metadata
        self.payload = payload
        self.empty = empty
        self.copy = copy
        self.expand = expand
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(NetworkLogStyle.secondary)
                            .frame(width: 10)
                        Text(title)
                            .font(.system(size: 14, weight: .semibold))
                        if let metadata {
                            Text(metadata)
                                .font(.system(size: 11))
                                .foregroundStyle(NetworkLogStyle.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                    .padding(.leading, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                if let payload, payload.isShareable {
                    NetworkLogIconButton(icon: "doc.on.doc", label: "Copy \(title)") {
                        copy(payload.pretty)
                    }
                }
                if let expand {
                    NetworkLogIconButton(icon: "arrow.up.left.and.arrow.down.right", label: "Open \(title) full screen", action: expand)
                }
            }
            .padding(.trailing, 8)

            if isExpanded {
                if let payload {
                    NetworkPayloadPreview(payload: payload)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                } else {
                    Text(empty)
                        .font(.system(size: 13))
                        .foregroundStyle(NetworkLogStyle.secondary)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                }
            }
        }
        .networkLogCard()
    }
}
#endif
