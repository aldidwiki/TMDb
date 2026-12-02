extension Mapper {
    static func mapWatchProviders(_ response: WatchProvidersResponse?) -> [WatchProvider] {
        guard let availability = response?.results?["ID"] else { return [] }

        let categories = [availability.flatrate, availability.free, availability.ads, availability.rent, availability.buy]
        let providers = categories.compactMap { $0 }
            .flatMap { $0 }
            .sorted { ($0.displayPriority ?? .max) < ($1.displayPriority ?? .max) }
            .map { WatchProvider(id: $0.id, name: $0.name, logoPath: $0.logoPath) }

        var seenIDs = Set<Int>()
        return seenIDs.unseenItems(providers)
    }
}
