#if DEBUG
import SwiftUI

enum NetworkLogStyle {
    static let background = Color(red: 242 / 255, green: 242 / 255, blue: 247 / 255)
    static let surface = Color.white
    static let code = Color(red: 245 / 255, green: 246 / 255, blue: 250 / 255)
    static let search = Color(red: 232 / 255, green: 233 / 255, blue: 239 / 255)
    static let segment = Color(red: 228 / 255, green: 229 / 255, blue: 236 / 255)
    static let border = Color(red: 229 / 255, green: 229 / 255, blue: 234 / 255)
    static let text = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let secondary = Color(red: 99 / 255, green: 99 / 255, blue: 102 / 255)
    static let blue = Color(red: 0, green: 94 / 255, blue: 199 / 255)
    static let blueFill = Color(red: 228 / 255, green: 239 / 255, blue: 1)
    static let green = Color(red: 24 / 255, green: 118 / 255, blue: 71 / 255)
    static let greenFill = Color(red: 231 / 255, green: 245 / 255, blue: 237 / 255)
    static let orange = Color(red: 163 / 255, green: 76 / 255, blue: 6 / 255)
    static let orangeFill = Color(red: 1, green: 240 / 255, blue: 226 / 255)
    static let red = Color(red: 181 / 255, green: 46 / 255, blue: 63 / 255)
    static let redFill = Color(red: 252 / 255, green: 233 / 255, blue: 236 / 255)
    static let purple = Color(red: 115 / 255, green: 58 / 255, blue: 188 / 255)
    static let teal = Color(red: 7 / 255, green: 110 / 255, blue: 119 / 255)
    static let tealFill = Color(red: 226 / 255, green: 244 / 255, blue: 246 / 255)
}

enum NetworkLogFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case success = "Success"
    case error = "Error"
    case pending = "Pending"

    var id: Self { self }

    func matches(_ entry: NetworkLogEntry) -> Bool {
        switch self {
        case .all: true
        case .success: entry.statusCode.map { (200..<400).contains($0) } ?? false
        case .error: entry.failure != nil || (entry.statusCode ?? 0) >= 400
        case .pending: entry.statusCode == nil && entry.failure == nil
        }
    }
}

struct NetworkLogBadge: View {
    let title: String
    let color: Color
    let fill: Color

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(fill, in: RoundedRectangle(cornerRadius: 6))
    }

    static func method(_ method: String?) -> Self {
        let color: Color
        let fill: Color
        switch method {
        case "GET": (color, fill) = (NetworkLogStyle.green, NetworkLogStyle.greenFill)
        case "POST": (color, fill) = (NetworkLogStyle.blue, NetworkLogStyle.blueFill)
        case "PUT", "PATCH": (color, fill) = (NetworkLogStyle.orange, NetworkLogStyle.orangeFill)
        case "DELETE": (color, fill) = (NetworkLogStyle.red, NetworkLogStyle.redFill)
        default: (color, fill) = (NetworkLogStyle.secondary, NetworkLogStyle.search)
        }
        return Self(title: method ?? "—", color: color, fill: fill)
    }

    static func status(_ entry: NetworkLogEntry, includesReason: Bool = false) -> Self {
        let title = includesReason && entry.statusReason != nil
            ? "\(entry.statusText) \(entry.statusReason ?? "")" : entry.statusText
        switch entry.statusCode ?? 0 {
        case 200..<300:
            return Self(title: title, color: NetworkLogStyle.green, fill: NetworkLogStyle.greenFill)
        case 300..<400:
            return Self(title: title, color: NetworkLogStyle.blue, fill: NetworkLogStyle.blueFill)
        case 400..<500:
            return Self(title: title, color: NetworkLogStyle.orange, fill: NetworkLogStyle.orangeFill)
        case 500...:
            return Self(title: title, color: NetworkLogStyle.red, fill: NetworkLogStyle.redFill)
        default:
            return entry.failure == nil
                ? Self(title: title, color: NetworkLogStyle.secondary, fill: NetworkLogStyle.search)
                : Self(title: title, color: NetworkLogStyle.red, fill: NetworkLogStyle.redFill)
        }
    }
}

extension View {
    func networkLogCard(radius: CGFloat = 13, fill: Color = NetworkLogStyle.surface) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(NetworkLogStyle.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct NetworkLogSearchField: View {
    let placeholder: String
    @Binding var query: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16))
                .accessibilityHidden(true)
            TextField(placeholder, text: $query, prompt: Text(placeholder).foregroundStyle(NetworkLogStyle.secondary))
                .font(.system(size: 14))
                .foregroundStyle(NetworkLogStyle.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .foregroundStyle(NetworkLogStyle.secondary)
        .frame(minHeight: 44)
        .padding(.leading, 13)
        .padding(.trailing, query.isEmpty ? 13 : 0)
        .background(NetworkLogStyle.search, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct NetworkLogSegments<Option: CaseIterable & RawRepresentable & Identifiable & Equatable>: View
where Option.RawValue == String, Option.AllCases: RandomAccessCollection {
    @Binding var selection: Option

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Option.allCases) { option in
                Button {
                    selection = option
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 14, weight: option == selection ? .semibold : .regular))
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background {
                            if option == selection {
                                RoundedRectangle(cornerRadius: 7).fill(NetworkLogStyle.surface)
                            }
                        }
                        .frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .background {
            RoundedRectangle(cornerRadius: 10)
                .fill(NetworkLogStyle.segment)
                .frame(height: 38)
        }
    }
}

struct NetworkLogNavigationBar<Trailing: View>: View {
    let title: String
    let backTitle: String
    let back: () -> Void
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        Text(title)
            .font(.system(size: 17, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay(alignment: .leading) {
                Button(action: back) {
                    Label(backTitle, systemImage: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(NetworkLogStyle.blue)
            }
            .overlay(alignment: .trailing, content: trailing)
    }
}

struct NetworkLogIconButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(NetworkLogStyle.blue)
        .accessibilityLabel(label)
    }
}
#endif
