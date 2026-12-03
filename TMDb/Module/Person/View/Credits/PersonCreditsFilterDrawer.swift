import SwiftUI

struct PersonCreditsFilters: Equatable {
    enum ContentType: String, CaseIterable {
        case movies = "Movies"
        case shows = "TV Shows"
        case all = "All"

        var media: ExploreMedia? {
            switch self {
            case .movies: .movie
            case .shows: .tv
            case .all: nil
            }
        }
    }

    var contentType: ContentType = .all
    var genres: Set<String> = []

    var isActive: Bool { contentType != .all || !genres.isEmpty }
}

struct PersonCreditsFilterDrawer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var filters: PersonCreditsFilters
    let genres: [String]
    let isLoadingGenres: Bool
    let showsGenreRetry: Bool
    let onSelectContentType: (PersonCreditsFilters.ContentType) -> Void
    let onRetry: () -> Void
    let onClose: () -> Void
    let onReset: () -> Void
    let onApply: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header

            if !genres.isEmpty || isLoadingGenres || showsGenreRetry {
                ZStack(alignment: .topLeading) {
                    ViewThatFits(in: .vertical) {
                        genreOptions.fixedSize(horizontal: false, vertical: true)
                        ScrollView { genreOptions }
                            .scrollBounceBehavior(.basedOnSize)
                    }
                    .id(filters.contentType)
                    .transition(genreTransition)
                }
                .clipped()
                .transition(.opacity)
            }

            HStack(spacing: 12) {
                DrawerActionButton(title: "Reset Filters", prominent: false, action: onReset)
                DrawerActionButton(title: "Apply Filters", prominent: true, action: onApply)
            }
        }
        .frame(maxWidth: DashboardDesign.contentWidth, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                .fill(DashboardDesign.surface)
                .ignoresSafeArea(edges: [.horizontal, .bottom])
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Capsule()
                .fill(DashboardDesign.border)
                .frame(width: 48, height: 4)
                .frame(width: 88, height: 20)
                .contentShape(Rectangle())
                .gesture(DragGesture().onEnded { value in
                    if value.translation.height > 40 { onClose() }
                })
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)

            HStack {
                Text("Filter credits")
                    .font(.title3.bold())
                    .foregroundStyle(DashboardDesign.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .foregroundStyle(DashboardDesign.secondaryText)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            Text("Refine credits by type and genre.")
                .font(.footnote)
                .foregroundStyle(DashboardDesign.secondaryText)

            contentTypes
        }
    }

    private var contentTypes: some View {
        group("Content type") {
            ForEach(PersonCreditsFilters.ContentType.allCases, id: \.self) { type in
                ExploreChip(title: type.rawValue, selected: filters.contentType == type) {
                    onSelectContentType(type)
                }
            }
        }
    }

    private var genreOptions: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !genres.isEmpty {
                group("Genre") {
                    ForEach(genres, id: \.self) { genre in
                        ExploreChip(title: genre, selected: filters.genres.contains(genre)) {
                            if !filters.genres.insert(genre).inserted {
                                filters.genres.remove(genre)
                            }
                        }
                    }
                }
            }

            if isLoadingGenres {
                ProgressView("Loading genres…")
                    .font(.footnote)
            }
            if showsGenreRetry {
                HStack {
                    Text("Couldn’t load genres.")
                        .foregroundStyle(DashboardDesign.secondaryText)
                    Button("Retry", action: onRetry)
                }
                .font(.footnote)
            }
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DashboardDesign.text)
                .accessibilityAddTraits(.isHeader)
            FilterChipLayout { content() }
        }
    }

    private var genreTransition: AnyTransition {
        guard !reduceMotion else { return .identity }

        return .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.16).delay(0.1)),
            removal: .opacity.animation(.easeOut(duration: 0.1))
        )
    }
}
