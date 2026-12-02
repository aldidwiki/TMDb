//
//  TvShowDetailModel.swift
//  TMDb
//
//  Created by Aldi Dwiki Prahasta on 04/07/23.
//

import Foundation

struct TvShowDetailModel: Identifiable {
    let id: Int
    let backdropPath: String
    let releaseDate: String
    let title: String
    let overview: String
    let posterPath: String
    let tagline: String
    let status: String
    let type: String
    let genre: String
    let rating: Double
    let runtime: Int
    let spokenLanguage: String
    let contentRating: String
    let instagramId: String
    let facebookId: String
    let twitterId: String
    let imdbId: String
    let videos: [VideoModel]
    let credits: [CreditModel]
    let networks: [NetworkModel]
    let seasons: [TvShowSeasonModel]
    let voteCount: Int?
    let creators: String?
    let executiveProducers: String?
    let watchProviders: [WatchProvider]
}
