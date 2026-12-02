import SwiftUI

struct WatchProvidersSection: View {
    let providers: [WatchProvider]

    var body: some View {
        if !providers.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Where to watch")
                    .font(.caption)
                    .foregroundStyle(DashboardDesign.secondaryText)

                WatchProviderLayout {
                    ForEach(providers) { provider in
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 10) {
                                Rectangle()
                                    .fill(DashboardDesign.border)
                                    .frame(width: 1, height: 14)
                                    .accessibilityHidden(true)
                                logo(for: provider)
                            }
                            .padding(.leading, 10)
                            .fixedSize()

                            logo(for: provider)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func logo(for provider: WatchProvider) -> some View {
        let initials = String(provider.name.split(whereSeparator: \.isWhitespace).prefix(2).compactMap(\.first))

        return DashboardDesign.surfaceDim
            .overlay {
                Text(initials.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DashboardDesign.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(2)
            }
            .overlay {
                RemoteArtwork(path: provider.logoPath, baseURL: API.logoImageBaseUrl, placeholder: .clear)
            }
            .frame(width: 24, height: 24)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(provider.name)
            .accessibilityAddTraits(.isImage)
    }
}

private struct WatchProviderLayout: Layout {
    private let logoSize: CGFloat = 24
    private let separatorWidth: CGFloat = 21
    private let rowSpacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let naturalWidth = CGFloat(subviews.count) * (logoSize + separatorWidth) - separatorWidth
        let width = max(logoSize, min(proposal.width ?? naturalWidth, naturalWidth))
        let columns = columnCount(width: width, count: subviews.count)
        let rows = (subviews.count + columns - 1) / columns
        return CGSize(width: width, height: CGFloat(rows) * (logoSize + rowSpacing) - rowSpacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = columnCount(width: bounds.width, count: subviews.count)
        for (index, view) in subviews.enumerated() {
            let column = index % columns
            let row = index / columns
            let width = column == 0 ? logoSize : logoSize + separatorWidth
            let x = column == 0 ? 0 : CGFloat(column) * (logoSize + separatorWidth) - separatorWidth

            // A row's first provider fits only the logo, so ViewThatFits omits its leading divider.
            view.place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY + CGFloat(row) * (logoSize + rowSpacing)),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: width, height: logoSize)
            )
        }
    }

    private func columnCount(width: CGFloat, count: Int) -> Int {
        max(1, Int(min(CGFloat(count), (width + separatorWidth) / (logoSize + separatorWidth))))
    }
}

#if DEBUG
#Preview("One provider") {
    WatchProvidersSection(providers: Array(PreviewFixtures.watchProviders.prefix(1)))
        .padding(13)
}

#Preview("Wrapped providers") {
    WatchProvidersSection(providers: PreviewFixtures.watchProviders)
        .padding(13)
        .frame(width: 140)
}

#Preview("No providers") {
    WatchProvidersSection(providers: [])
        .padding(13)
}
#endif
