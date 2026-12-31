import Alamofire
import Combine
#if DEBUG
import NetworkLogKit
#endif

enum TMDbRequest {
    #if DEBUG
    private static let session = Session(eventMonitors: [NetworkLogger.shared])
    #else
    private static let session = Session.default
    #endif

    static func value<Response: Decodable>(
        _ path: String,
        parameters: Parameters? = nil,
        mapError: @escaping (AFError) -> Error = { _ in URLError.invalidResponse }
    ) -> AnyPublisher<Response, Error> {
        session.request(API.baseUrl + path, parameters: parameters, headers: API.headers)
            .validate()
            .publishDecodable(type: Response.self)
            .value()
            .mapError(mapError)
            .eraseToAnyPublisher()
    }
}
