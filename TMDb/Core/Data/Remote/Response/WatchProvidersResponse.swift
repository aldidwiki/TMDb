struct WatchProvidersResponse: Decodable {
    let results: [String: Availability]?

    struct Availability: Decodable {
        let flatrate: [Provider]?
        let free: [Provider]?
        let ads: [Provider]?
        let rent: [Provider]?
        let buy: [Provider]?
    }

    struct Provider: Decodable {
        let id: Int
        let name: String
        let logoPath: String?
        let displayPriority: Int?

        private enum CodingKeys: String, CodingKey {
            case id = "provider_id"
            case name = "provider_name"
            case logoPath = "logo_path"
            case displayPriority = "display_priority"
        }
    }
}
