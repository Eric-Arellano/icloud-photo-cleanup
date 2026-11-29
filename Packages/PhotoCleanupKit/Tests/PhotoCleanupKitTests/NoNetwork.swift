import Foundation
import Testing

// Package tests run under this trait, so a test that reaches for the network fails instead of
// sending anything. Swift Testing has no global trait; SourceScanTests.swift fails on any
// top-level suite in the package's tests that doesn't carry it.
struct NoNetwork: SuiteTrait, TestTrait, TestScoping {
    // Registration is process-wide and tests run in parallel, so it happens once and is never
    // undone: unregistering when one suite ends would open the network to another still running.
    //
    // It reaches URLSession.shared but not a session built from its own configuration, which is
    // why the source scan bans URLSession in the package outright.
    private static let registration: Void = {
        _ = URLProtocol.registerClass(FailingURLProtocol.self)
    }()

    func provideScope(
        for test: Test,
        testCase: Test.Case?,
        performing function: @Sendable () async throws -> Void
    ) async throws {
        _ = Self.registration
        try await function()
    }
}

extension Trait where Self == NoNetwork {
    static var noNetwork: Self { NoNetwork() }
}

final class FailingURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        // A code a real failure on a Mac never gives (it means cellular data is off), so a test can
        // tell this switch from a request that failed on its own.
        client?.urlProtocol(self, didFailWithError: URLError(.dataNotAllowed))
    }

    override func stopLoading() {}
}
