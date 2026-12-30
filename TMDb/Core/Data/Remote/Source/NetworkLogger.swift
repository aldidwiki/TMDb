#if DEBUG
import Alamofire
import Foundation
import Observation

final class NetworkLogger: EventMonitor {
    let queue = DispatchQueue(label: "com.tmdb.network-logger", qos: .utility)

    private struct Start {
        let date = Date()
        let uptime = ProcessInfo.processInfo.systemUptime
    }

    private var starts: [UUID: Start] = [:]

    func request(_ request: Request, didCreateURLRequest urlRequest: URLRequest) {
        guard request is DataRequest, starts[request.id] == nil else { return }
        let start = Start()
        starts[request.id] = start
        let entry = NetworkLogEntry(id: request.id, date: start.date, request: urlRequest)
        DispatchQueue.main.async { NetworkLogStore.shared.insert(entry) }
    }

    func requestDidFinish(_ request: Request) {
        guard let request = request as? DataRequest else { return }
        let start = starts.removeValue(forKey: request.id)
        let seconds = request.metrics?.taskInterval.duration
            ?? start.map { ProcessInfo.processInfo.systemUptime - $0.uptime }
        let entry = NetworkLogEntry(
            id: request.id,
            date: start?.date ?? Date(),
            request: request.firstRequest,
            response: request.response,
            data: request.data,
            duration: seconds.map { $0 * 1_000 },
            failure: request.response == nil ? NetworkLogEntry.Failure(error: request.error) : nil
        )

        DispatchQueue.main.async {
            NetworkLogStore.shared.complete(entry, replacingPending: start != nil)
        }
        print(entry)
    }
}

@MainActor
@Observable
final class NetworkLogStore {
    static let shared = NetworkLogStore()

    private(set) var entries: [NetworkLogEntry] = []
    private let limit = 200

    func insert(_ entry: NetworkLogEntry) {
        entries.insert(entry, at: 0)
        if entries.count > limit {
            entries.removeLast(entries.count - limit)
        }
    }

    func complete(_ entry: NetworkLogEntry, replacingPending: Bool) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else if !replacingPending {
            insert(entry)
        }
    }

    func clear() {
        entries.removeAll()
    }

    func export() throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try NetworkLogExport.file(named: "network-logs.json", data: encoder.encode(entries))
    }
}

enum NetworkLogExport {
    static func file(named name: String, data: Data) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent(name)
        do {
            try data.write(to: file, options: .atomic)
            return file
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }
}

struct NetworkLogEntry: Identifiable, Encodable, CustomStringConvertible {
    struct Failure: Encodable {
        let title: String
        let message: String

        init(error: AFError?) {
            switch (error?.underlyingError as? Foundation.URLError)?.code {
            case .timedOut:
                title = "URLError.timedOut"
                message = "The request timed out before receiving a response."
            case .notConnectedToInternet:
                title = "URLError.notConnectedToInternet"
                message = "The device is offline."
            case .cannotConnectToHost, .cannotFindHost:
                title = "Connection failed"
                message = "The server could not be reached."
            case .cancelled:
                title = "Request cancelled"
                message = "The request ended before receiving a response."
            default:
                if error?.isExplicitlyCancelledError == true {
                    title = "Request cancelled"
                    message = "The request ended before receiving a response."
                } else {
                    title = "Network failure"
                    message = "The request ended before receiving an HTTP response."
                }
            }
        }
    }

    let id: UUID
    let date: Date
    let url: URL?
    let method: String?
    let requestHeaders: [String: String]
    let requestBody: NetworkLogPayload?
    let responseURL: URL?
    let responseHeaders: [String: String]
    let responseBody: NetworkLogPayload?
    let responseTimeMilliseconds: Double?
    let statusCode: Int?
    let failure: Failure?

    init(
        id: UUID, date: Date, request: URLRequest?,
        response: HTTPURLResponse? = nil, data: Data? = nil,
        duration: Double? = nil, failure: Failure? = nil
    ) {
        self.id = id
        self.date = date
        url = request?.url
        method = request?.httpMethod
        requestHeaders = request?.allHTTPHeaderFields ?? [:]
        requestBody = NetworkLogPayload(
            request?.httpBody,
            contentType: request?.value(forHTTPHeaderField: "Content-Type"),
            streamed: request?.httpBodyStream != nil
        )
        responseURL = response?.url
        responseHeaders = response?.headers.dictionary ?? [:]
        responseBody = NetworkLogPayload(data, contentType: response?.value(forHTTPHeaderField: "Content-Type"))
        responseTimeMilliseconds = duration
        statusCode = response?.statusCode
        self.failure = failure
    }

    var endpoint: String {
        guard let url else { return "Unknown URL" }
        return url.path.isEmpty ? "/" : url.path
    }

    var statusText: String {
        if let statusCode { return String(statusCode) }
        return failure == nil ? "Pending" : "Failed"
    }

    var statusReason: String? {
        guard let statusCode else { return nil }
        if statusCode == 200 { return "OK" }
        return HTTPURLResponse.localizedString(forStatusCode: statusCode).capitalized
    }

    var timeText: String {
        responseTimeMilliseconds.map { String(format: "%.0f ms", $0) } ?? "—"
    }

    var description: String {
        """
        ┌─ Network Request ──────────────────────────────
        │ Method: \(method ?? "—")
        │ URL: \(url?.absoluteString ?? "—")
        │ HTTP Status: \(statusText)
        │ Response Time: \(responseTimeMilliseconds.map { String(format: "%.2f ms", $0) } ?? "—")
        ├─ Request Headers
        \(Self.indent(NetworkLogPayload.headers(requestHeaders)?.pretty ?? "—"))
        ├─ Request Body
        \(Self.indent(requestBody?.pretty ?? "—"))
        ├─ Response Headers
        \(Self.indent(NetworkLogPayload.headers(responseHeaders)?.pretty ?? "—"))
        ├─ Response Body
        \(Self.indent(responseBody?.pretty ?? "—"))
        └────────────────────────────────────────────────
        """
    }

    private static func indent(_ text: String) -> String {
        text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { "│   \($0)" }
            .joined(separator: "\n")
    }
}
#endif
