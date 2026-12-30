#if DEBUG
import Foundation

struct NetworkLogPayload: Encodable {
    enum Format: String, Encodable {
        case json = "JSON"
        case text = "Plain Text"
        case html = "HTML"
        case form = "Form"
        case binary = "Binary"
        case stream = "Stream"
    }

    let format: Format
    let byteCount: Int?
    let raw: String

    init?(_ data: Data?, contentType: String?, streamed: Bool = false) {
        guard let data, !data.isEmpty else {
            guard streamed else { return nil }
            self.init(format: .stream, byteCount: nil, raw: "Streamed request body")
            return
        }

        let mime = contentType?.lowercased() ?? ""
        let text = String(data: data, encoding: .utf8)
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let looksLikeJSON = mime.contains("json") || trimmed.hasPrefix("{") || trimmed.hasPrefix("[")
        if looksLikeJSON, let object = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) {
            let raw = text ?? Self.serialize(object)
            self.init(format: .json, byteCount: data.count, raw: raw ?? "Payload unavailable")
        } else if let text {
            let format: Format
            if mime.contains("html") || trimmed.lowercased().hasPrefix("<!doctype html") {
                format = .html
            } else if mime.contains("x-www-form-urlencoded") {
                format = .form
            } else {
                format = .text
            }
            self.init(format: format, byteCount: data.count, raw: text)
        } else {
            self.init(format: .binary, byteCount: data.count, raw: "Binary payload")
        }
    }

    private init(format: Format, byteCount: Int?, raw: String) {
        self.format = format
        self.byteCount = byteCount
        self.raw = raw
    }

    var pretty: String {
        guard format == .json,
              let object = try? JSONSerialization.jsonObject(with: Data(raw.utf8), options: .fragmentsAllowed)
        else { return raw }
        return Self.serialize(object, pretty: true) ?? raw
    }

    var metadata: String {
        guard let byteCount else { return format.rawValue }
        let size = byteCount < 1_000 ? "\(byteCount) B" : byteCount.formatted(.byteCount(style: .file))
        return "\(format.rawValue) · \(size)"
    }

    var isShareable: Bool { format != .binary && format != .stream }

    var filename: String {
        switch format {
        case .json: "network-payload.json"
        case .html: "network-payload.html"
        default: "network-payload.txt"
        }
    }

    static func headers(_ values: [String: String]) -> Self? {
        guard !values.isEmpty, let raw = serialize(values) else { return nil }
        return Self(format: .json, byteCount: nil, raw: raw)
    }

    private static func serialize(_ value: Any, pretty: Bool = false) -> String? {
        var options: JSONSerialization.WritingOptions = [.fragmentsAllowed, .sortedKeys, .withoutEscapingSlashes]
        if pretty { options.insert(.prettyPrinted) }
        return (try? JSONSerialization.data(withJSONObject: value, options: options))
            .map { String(decoding: $0, as: UTF8.self) }
    }
}
#endif
