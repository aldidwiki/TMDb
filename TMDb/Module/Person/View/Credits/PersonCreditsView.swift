import Combine
import SwiftUI

struct PersonCreditsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isSearchFocused: Bool
    @State private var query = ""
    @State private var filters = PersonCreditsFilters()
    @State private var draftFilters = PersonCreditsFilters()
    @State private var showsFilters = false
    @State private var genreCatalogs: [ExploreMedia: Result<[GenreModel], Error>] = [:]
    @State private var genreRetry = 0

    let personName: String
    let items: [PersonPresenter.CreditListItem]
    let genreUseCase: ExploreUseCase

    private let router = PersonRouter()
    private let contentInset: CGFloat = 20

    init(personName: String, items: [PersonPresenter.CreditListItem],
         genreUseCase: ExploreUseCase = Injection().provideExploreUseCase()) {
        self.personName = personName
        self.items = items
        self.genreUseCase = genreUseCase
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            personHeading

            if items.isEmpty {
                ContentUnavailableView("No credits available", systemImage: "film")
                    .frame(maxHeight: .infinity)
            } else {
                insetContent {
                    SearchField(query: $query, placeholder: "Search title or character", cornerRadius: 14,
                                focus: $isSearchFocused)
                    .autocorrectionDisabled()
                }
                .padding(.bottom, 8)

                let results = filteredItems
                if results.isEmpty {
                    ContentUnavailableView {
                        Label("No matching credits", systemImage: "magnifyingglass")
                    } description: {
                        Text("Try another search or change filters.")
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    creditsList(results)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DashboardDesign.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityHidden(showsFilters)
        .overlay { drawerOverlay }
        .task(id: genreRetry) {
            async let movies: Void = loadGenres(for: .movie)
            async let shows: Void = loadGenres(for: .tv)
            _ = await (movies, shows)
        }
    }

    private var header: some View {
        insetContent {
            HStack(spacing: 0) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 44, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")

                Text("All credits")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 8)

                if !items.isEmpty {
                    Button {
                        draftFilters = filters
                        isSearchFocused = false
                        presentFilters(true)
                    } label: {
                        Label("Filter", systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(filters.isActive ? DashboardDesign.surface : DashboardDesign.accent)
                            .padding(.horizontal, 12)
                            .frame(minWidth: 100, minHeight: 32)
                            .background(filters.isActive ? DashboardDesign.accent : DashboardDesign.surfaceDim,
                                        in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(filters.isActive ? .isSelected : [])
                }
            }
            .foregroundStyle(DashboardDesign.text)
            .frame(minHeight: 52)
        }
    }

    private var personHeading: some View {
        insetContent {
            VStack(alignment: .leading, spacing: 4) {
                Text(personName)
                    .font(.title2.bold())
                    .foregroundStyle(DashboardDesign.text)
                    .accessibilityAddTraits(.isHeader)

                Text("Movies and TV shows")
                    .font(.subheadline)
                    .foregroundStyle(DashboardDesign.secondaryText)
            }
            .padding(.vertical, 16)
        }
        .background(DashboardDesign.surface)
    }

    private func creditsList(_ results: [PersonPresenter.CreditListItem]) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                insetContent {
                    LazyVStack(spacing: 8) {
                        ForEach(results) { item in
                            NavigationLink {
                                router.destination(for: item.id)
                            } label: {
                                PersonCreditRow(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: query) {
                if let first = results.first {
                    scroll.scrollTo(first.id, anchor: .top)
                }
            }
            .onChange(of: filters) {
                if let first = results.first {
                    scroll.scrollTo(first.id, anchor: .top)
                }
            }
        }
    }

    private var filteredItems: [PersonPresenter.CreditListItem] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let selectedIDs = genreCatalogs.mapValues { result in
            Set(((try? result.get()) ?? []).filter { filters.genres.contains($0.name) }.map(\.id))
        }
        return items.filter { item in
            let media = item.id.genreMedia
            return (filters.contentType.media == nil || filters.contentType.media == media)
                && (filters.genres.isEmpty || !item.genreIDs.isDisjoint(with: selectedIDs[media, default: []]))
                && (term.isEmpty || item.title.localizedStandardContains(term)
                    || item.roles.contains { $0.localizedStandardContains(term) })
        }
    }

    private var drawerOverlay: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                if showsFilters {
                    DashboardDesign.text.opacity(0.42)
                        .ignoresSafeArea()
                        .onTapGesture { presentFilters(false) }
                        .accessibilityHidden(true)
                        .transition(.opacity)

                    filterDrawer
                        .frame(maxHeight: geometry.size.height * 0.85, alignment: .bottom)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                        .zIndex(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .allowsHitTesting(showsFilters)
    }

    private func presentFilters(_ isPresented: Bool) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            showsFilters = isPresented
        }
    }

    private var filterDrawer: some View {
        let creditGenreIDs = genreIDs(for: draftFilters.contentType)
        let availableGenres = genreOptions(for: creditGenreIDs)
        let failedMedia = creditGenreIDs.keys.filter { media in
            if case .failure = genreCatalogs[media] { return true }
            return false
        }

        return PersonCreditsFilterDrawer(
            filters: $draftFilters,
            genres: availableGenres,
            isLoadingGenres: creditGenreIDs.keys.contains { genreCatalogs[$0] == nil },
            showsGenreRetry: !failedMedia.isEmpty,
            onSelectContentType: selectContentType,
            onRetry: {
                for media in failedMedia { genreCatalogs.removeValue(forKey: media) }
                genreRetry += 1
            },
            onClose: { presentFilters(false) },
            onReset: {
                filters = PersonCreditsFilters()
                presentFilters(false)
            },
            onApply: {
                filters = draftFilters
                presentFilters(false)
            }
        )
    }

    private func selectContentType(_ type: PersonCreditsFilters.ContentType) {
        guard draftFilters.contentType != type else { return }

        var updated = draftFilters
        updated.contentType = type
        updated.genres.formIntersection(genreOptions(for: genreIDs(for: type)))

        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
            draftFilters = updated
        }
    }

    private func genreIDs(for type: PersonCreditsFilters.ContentType) -> [ExploreMedia: Set<Int>] {
        var ids: [ExploreMedia: Set<Int>] = [:]
        for item in items where !item.genreIDs.isEmpty {
            let media = item.id.genreMedia
            if type.media == nil || type.media == media {
                ids[media, default: []].formUnion(item.genreIDs)
            }
        }
        return ids
    }

    private func genreOptions(for ids: [ExploreMedia: Set<Int>]) -> [String] {
        let names = ids.flatMap { media, ids in
            (genreCatalogs[media].flatMap { try? $0.get() } ?? [])
                .filter { ids.contains($0.id) }.map(\.name)
        }
        return Set(names).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func loadGenres(for media: ExploreMedia) async {
        guard genreCatalogs[media] == nil, genreIDs(for: .all)[media] != nil else { return }

        do {
            let catalog = try await genreUseCase.genres(for: media).values.first { _ in true }
            guard !Task.isCancelled else { return }
            genreCatalogs[media] = .success(catalog ?? [])
        } catch {
            guard !Task.isCancelled else { return }
            genreCatalogs[media] = .failure(error)
        }
    }

    private func insetContent<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: DashboardDesign.contentWidth, alignment: .leading)
            .padding(.horizontal, contentInset)
            .frame(maxWidth: .infinity)
    }
}

private extension PersonRouter.CreditRoute {
    var genreMedia: ExploreMedia {
        switch self {
        case .movie: .movie
        case .tv: .tv
        }
    }
}

#if DEBUG
#Preview("PersonCreditsView") {
    NavigationStack {
        PersonCreditsView(personName: "Alex Morgan", items: [PreviewFixtures.creditItem],
                          genreUseCase: PreviewFixtures.UseCases())
    }
}
#endif
