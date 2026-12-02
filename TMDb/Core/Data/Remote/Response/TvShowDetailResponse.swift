//
//  TvShowDetailResponse.swift
//  TMDb
//
//  Created by Aldi Dwiki Prahasta on 04/07/23.
//

import Foundation

struct TvShowDetailResponse: Decodable {
    let id: Int
    let backdropPath: String?
    let releaseDate: String?
    let title: String
    let overview: String?
    let posterPath: String?
    let tagline: String
    let status: String
    let type: String
    let genres: [GenreResponseModel]
    let rating: Double?
    let voteCount: Int?
    let runtime: [Int]
    let spokenLanguages: [SpokenLanguageResponse]
    let contentRating: ContentRatingResponse
    let videos: VideoResponse
    let credits: TvShowCreditResponse
    let networks: [NetworkResponseModel]
    let externalMedia: ExternalMediaResponse?
    let seasons: [TvShowSeasonResponseModel]
    let creators: [TvShowCreatorResponseModel]?
    let watchProviders: WatchProvidersResponse?
    
    private enum CodingKeys: String, CodingKey {
        case id
        case title = "name"
        case backdropPath = "backdrop_path"
        case releaseDate = "first_air_date"
        case overview
        case posterPath = "poster_path"
        case tagline
        case status
        case type
        case genres
        case rating = "vote_average"
        case voteCount = "vote_count"
        case runtime = "episode_run_time"
        case spokenLanguages = "spoken_languages"
        case contentRating = "content_ratings"
        case videos
        case credits = "aggregate_credits"
        case networks
        case externalMedia = "external_ids"
        case seasons
        case creators = "created_by"
        case watchProviders = "watch/providers"
    }
}

struct TvShowCreatorResponseModel: Decodable {
    let name: String?
}

struct NetworkResponseModel: Decodable {
    let id: Int
    let logoPath: String?
    let name: String
    
    private enum CodingKeys: String, CodingKey {
        case id
        case logoPath = "logo_path"
        case name
    }
}

struct TvShowSeasonResponseModel: Decodable {
    let id: Int
    let airDate: String?
    let episodeCount: Int?
    let seasonName: String?
    let posterPath: String?
    let seasonNumber: Int
    let overview: String?
    let voteAverage: Double?
    
    private enum CodingKeys: String, CodingKey {
        case id
        case airDate = "air_date"
        case episodeCount = "episode_count"
        case seasonName = "name"
        case posterPath = "poster_path"
        case seasonNumber = "season_number"
        case overview
        case voteAverage = "vote_average"
    }
}
