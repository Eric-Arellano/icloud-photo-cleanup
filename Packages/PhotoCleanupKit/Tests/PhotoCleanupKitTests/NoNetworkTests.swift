import Foundation
import Testing

@Suite(.noNetwork)
struct NoNetworkTests {
    // `.invalid` never resolves, so with the switch removed this fails on DNS instead.
    @Test func failsARequestThroughTheSharedSession() async throws {
        let url = try #require(URL(string: "https://example.invalid"))
        let error = await #expect(throws: URLError.self) {
            try await URLSession.shared.data(from: url)
        }
        #expect(error?.code == .dataNotAllowed)
    }
}
