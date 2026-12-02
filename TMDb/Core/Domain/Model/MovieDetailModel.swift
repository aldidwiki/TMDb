//
//  MovieDetailModel.swift
//  TMDb
//
//  Created by Aldi Dwiki Prahasta on 24/11/22.
//

import Foundation

struct MovieDetailModel: Identifiable {
    let id: Int
    let title: String
    let rating: Double
    let posterPath: String
    let overview: String
    let tagline: String
    let releaseDate: String
    let backdropPath: String
    let runtime: Int
    let certification: String
    let genre: String
    let cast: [CreditModel]
    let budget: Int64
    let revenue: Int64
    let status: String
    let spokenLanguage: String
    let instagramId: String
    let facebookId: String
    let twitterId: String
    let imdbId: String
    let videos: [VideoModel]
    let voteCount: Int?
    let director: String?
    let usReleaseDate: String?
    let composer: String?
    let watchProviders: [WatchProvider]
}
