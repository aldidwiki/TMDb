#if DEBUG
import SwiftUI
import UIKit

enum NetworkLogDirection: String, Hashable {
    case request = "Request Body"
    case response = "Response Body"

    func payload(in entry: NetworkLogEntry) -> NetworkLogPayload? {
        switch self {
        case .request: entry.requestBody
        case .response: entry.responseBody
        }
    }
}

struct NetworkLogView: View {
    private enum Route: Hashable {
        case detail(UUID, [UUID])
        case payload(UUID, NetworkLogDirection)
    }

    private struct Share: Identifiable {
        let id = UUID()
        let file: URL
        let showsExportFeedback: Bool
    }

    @Environment(\.dismiss) private var dismiss
    @State private var path: [Route] = []
    @State private var filter = NetworkLogFilter.all
    @State private var query = ""
    @State private var confirmsClear = false
    @State private var share: Share?
    @State private var exportFile: URL?
    @State private var exportFailed = false
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

    let store: NetworkLogStore

    private var shownEntries: [NetworkLogEntry] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.entries.filter { entry in
            filter.matches(entry) && (search.isEmpty || [
                entry.url?.absoluteString, entry.responseURL?.absoluteString,
                entry.method, entry.statusText, entry.statusReason
            ].compactMap { $0 }.contains { $0.localizedCaseInsensitiveContains(search) })
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            logList
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .detail(let id, let orderedIDs):
                        NetworkLogDetailView(
                            selectedID: id,
                            entries: store.entries,
                            orderedIDs: orderedIDs,
                            back: pop,
                            copy: copy,
                            openPayload: { entry, direction in path.append(.payload(entry, direction)) }
                        )
                    case .payload(let id, let direction):
                        if let entry = store.entries.first(where: { $0.id == id }),
                           let payload = direction.payload(in: entry) {
                            NetworkPayloadView(
                                direction: direction, payload: payload, back: pop, copy: copy,
                                share: { sharePayload($0, named: payload.filename) }
                            )
                        } else {
                            VStack {
                                NetworkLogNavigationBar(title: direction.rawValue, backTitle: "Detail", back: pop) {
                                    EmptyView()
                                }
                                ContentUnavailableView("Payload unavailable", systemImage: "doc")
                            }
                            .toolbar(.hidden, for: .navigationBar)
                        }
                    }
                }
        }
        .foregroundStyle(NetworkLogStyle.text)
        .presentationDragIndicator(path.isEmpty ? .visible : .hidden)
        .overlay(alignment: .bottom) {
            if let toastMessage {
                Label(toastMessage, systemImage: "checkmark.circle")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(red: 37 / 255, green: 41 / 255, blue: 51 / 255), in: Capsule())
                    .padding(.bottom, path.isEmpty ? 58 : 16)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .sheet(item: $share, onDismiss: removeExportFile) { item in
            NetworkLogActivityView(file: item.file) { completed in
                if completed, item.showsExportFeedback { showToast("Export ready") }
            }
        }
        .alert("Clear Network Logs?", isPresented: $confirmsClear) {
            Button("Cancel", role: .cancel) {}
            Button("Clear All", role: .destructive) { store.clear() }
        } message: {
            Text("All recorded network requests and responses will be permanently removed.")
        }
        .alert("Export unavailable", isPresented: $exportFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The network logs could not be saved.")
        }
    }

    private var logList: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                header.padding(.bottom, 4)
                NetworkLogSearchField(placeholder: "Search URL, status, or method", query: $query)
                filters
            }
            .padding(.top, 12)
            .padding(.horizontal, 16)

            if shownEntries.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(shownEntries) { entry in
                            Button {
                                path.append(.detail(entry.id, shownEntries.map(\.id)))
                            } label: {
                                row(entry)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
                .scrollDismissesKeyboard(.interactively)
            }

            footer
        }
        .background(NetworkLogStyle.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(NetworkLogStyle.blue)
                .frame(width: 46, height: 46)
                .background(NetworkLogStyle.blueFill, in: RoundedRectangle(cornerRadius: 15))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Network Log")
                    .font(.system(size: 28, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text("Monitor network requests & responses")
                    .font(.system(size: 14))
                    .foregroundStyle(NetworkLogStyle.secondary)
            }
            Spacer(minLength: 0)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(NetworkLogStyle.secondary)
                    .frame(width: 32, height: 32)
                    .background(NetworkLogStyle.search, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close network log")
        }
        .frame(minHeight: 60)
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(NetworkLogFilter.allCases) { item in
                    let count = store.entries.filter(item.matches).count
                    Button {
                        filter = item
                    } label: {
                        HStack(spacing: 5) {
                            Text(item.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                            Text(count.formatted())
                                .font(.system(size: 11, weight: .medium))
                                .monospacedDigit()
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(filter == item ? .white : NetworkLogStyle.search, in: Capsule())
                        }
                        .foregroundStyle(filter == item ? NetworkLogStyle.blue : NetworkLogStyle.text)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(filter == item ? NetworkLogStyle.blueFill : .white, in: Capsule())
                        .overlay { Capsule().strokeBorder(filter == item ? NetworkLogStyle.blue : NetworkLogStyle.border) }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(filter == item ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func row(_ entry: NetworkLogEntry) -> some View {
        let status = NetworkLogBadge.status(entry)
        return HStack(spacing: 10) {
            NetworkLogBadge.method(entry.method)
                .frame(width: 57, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.endpoint)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 5) {
                    Image(systemName: "clock").accessibilityHidden(true)
                    Text(entry.timeText)
                    Text("·").accessibilityHidden(true)
                    Text(entry.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).second(.twoDigits))
                }
                .font(.system(size: 12))
                .foregroundStyle(NetworkLogStyle.secondary)
                .lineLimit(1)
                .monospacedDigit()
            }
            Spacer(minLength: 2)
            status
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(NetworkLogStyle.secondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 60)
        .networkLogCard(radius: 11)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(status.color)
                .frame(width: 3, height: 32)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var emptyState: some View {
        let hasLogs = !store.entries.isEmpty
        return VStack(spacing: 10) {
            Image(systemName: hasLogs ? "magnifyingglass" : "waveform")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(NetworkLogStyle.blue)
                .frame(width: 54, height: 54)
                .background(NetworkLogStyle.blueFill, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)
            Text(hasLogs ? "No Results Found" : "No Network Logs")
                .font(.system(size: 17, weight: .semibold))
            Text(hasLogs ? "Try a different URL, method, or status code." : "Network requests will appear here automatically.")
                .font(.system(size: 14))
                .foregroundStyle(NetworkLogStyle.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack(spacing: 20) {
            Text(store.entries.count == 1 ? "1 request" : "\(store.entries.count) requests")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            Button(role: .destructive) { confirmsClear = true } label: {
                Label("Clear", systemImage: "trash")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(NetworkLogStyle.red)
            Button(action: export) {
                Label("Export", systemImage: "square.and.arrow.up")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(NetworkLogStyle.blue)
        }
        .font(.system(size: 15, weight: .medium))
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 3)
        .background { Color.white.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { NetworkLogStyle.border.frame(height: 1) }
        .disabled(store.entries.isEmpty)
    }

    private func pop() {
        if !path.isEmpty { path.removeLast() }
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
        showToast("Copied to clipboard")
    }

    private func showToast(_ message: String) {
        UIAccessibility.post(notification: .announcement, argument: message)
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { toastMessage = message }
        toastTask = Task {
            do {
                try await Task.sleep(for: .seconds(1.7))
                withAnimation(.easeOut(duration: 0.2)) { toastMessage = nil }
            } catch {}
        }
    }

    private func export() {
        do {
            let file = try store.export()
            exportFile = file
            share = Share(file: file, showsExportFeedback: true)
        } catch {
            exportFailed = true
        }
    }

    private func sharePayload(_ payload: String, named name: String) {
        do {
            let file = try NetworkLogExport.file(named: name, data: Data(payload.utf8))
            exportFile = file
            share = Share(file: file, showsExportFeedback: false)
        } catch {
            exportFailed = true
        }
    }

    private func removeExportFile() {
        guard let exportFile else { return }
        try? FileManager.default.removeItem(at: exportFile.deletingLastPathComponent())
        self.exportFile = nil
    }
}

private struct NetworkLogActivityView: UIViewControllerRepresentable {
    let file: URL
    let completed: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, success, _, _ in completed(success) }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
