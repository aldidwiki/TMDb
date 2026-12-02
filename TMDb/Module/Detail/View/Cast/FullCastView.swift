import SwiftUI

struct FullCastView: View {
    enum Media {
        case movie
        case tv

        var label: String {
            switch self {
            case .movie: "Movie"
            case .tv: "TV series"
            }
        }
    }

    let title: String
    let media: Media
    let cast: [CreditModel]

    @State private var query = ""
    private let router = DetailRouter()

    private var searchTerm: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredCast: [CreditModel] {
        let term = searchTerm
        guard !term.isEmpty else { return cast }

        return cast.filter { credit in
            credit.name.localizedStandardContains(term) || credit.characterName.localizedStandardContains(term)
        }
    }

    var body: some View {
        let results = filteredCast

        GeometryReader { geometry in
            let inset = max(16, (geometry.size.width - DashboardDesign.contentWidth) / 2)

            VStack(spacing: 0) {
                DetailToolbar(title: "Full Cast")
                    .padding(.horizontal, inset)

                VStack(alignment: .leading, spacing: 8) {
                    header(castCount: results.count)

                    if !cast.isEmpty {
                        SearchField(query: $query, placeholder: "Search actor or character", cornerRadius: 14)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .padding(.horizontal, inset)
                .padding(.vertical, 8)

                castList(results, inset: inset)
            }
        }
        .background(DashboardDesign.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func header(castCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .foregroundStyle(DashboardDesign.text)
                .accessibilityAddTraits(.isHeader)

            Text("\(media.label) · \(castCount) cast")
                .font(.caption)
                .foregroundStyle(DashboardDesign.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func castList(_ results: [CreditModel], inset: CGFloat) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if results.isEmpty {
                        emptyState
                    } else {
                        ForEach(results) { credit in
                            NavigationLink {
                                router.makePersonDetailView(for: credit.id)
                            } label: {
                                FullCastRow(credit: credit, media: media)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, inset)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: searchTerm) { _, _ in
                if let firstResult = results.first {
                    scroll.scrollTo(firstResult.id, anchor: .top)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text(cast.isEmpty ? "No cast available" : "No matching cast")
                .font(.headline)
                .foregroundStyle(DashboardDesign.text)

            if !cast.isEmpty {
                Text("Try another actor or character name.")
                    .font(.caption)
                    .foregroundStyle(DashboardDesign.secondaryText)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 32)
    }
}

#if DEBUG
#Preview("FullCastView") {
    NavigationStack { FullCastView(title: "The Last Horizon", media: .movie, cast: [PreviewFixtures.credit]) }
}
#endif
