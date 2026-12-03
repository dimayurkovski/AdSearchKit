import XCTest
@testable import AdSearchKit

// MARK: - Mock URL Protocol

final class MockURLProtocol: URLProtocol {

    enum Stub {
        case response(statusCode: Int, body: Data)
        case failure(URLError)
    }

    private static let lock = NSLock()
    private static var stubs: [Stub] = []
    private static var recorded: [URLRequest] = []

    static func configure(_ stubs: [Stub]) {
        lock.lock()
        defer { lock.unlock() }
        self.stubs = stubs
        recorded = []
    }

    static var requests: [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    private static func next(for request: URLRequest) -> Stub? {
        lock.lock()
        defer { lock.unlock() }
        recorded.append(request)
        return stubs.isEmpty ? nil : stubs.removeFirst()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        switch Self.next(for: request) {
        case let .response(statusCode, body):
            let response = HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        case let .failure(error):
            client?.urlProtocol(self, didFailWithError: error)
        case nil:
            client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
        }
    }

    override func stopLoading() {}
}

// MARK: - Fixtures

enum Fixture {

    static let tapThrough = Data("""
    {
      "attribution": true,
      "orgId": 40669820,
      "campaignId": 542370539,
      "conversionType": "Download",
      "clickDate": "2024-10-08T17:17Z",
      "claimType": "Click",
      "adGroupId": 542317095,
      "countryOrRegion": "US",
      "keywordId": 87675432,
      "adId": 542317136,
      "supplyPlacement": "APPSTORE_SEARCH_RESULTS"
    }
    """.utf8)

    static let viewThrough = Data("""
    {
      "attribution": true,
      "orgId": 40669820,
      "campaignId": 542370539,
      "conversionType": "PreOrder",
      "impressionDate": "2024-10-08T17:17Z",
      "claimType": "Impression",
      "adGroupId": 542317095,
      "countryOrRegion": "US",
      "adId": 542317136,
      "supplyPlacement": "APPSTORE_TODAY_TAB",
      "creativeSetId": 542317200
    }
    """.utf8)

    static let noAttribution = Data(#"{"attribution": false}"#.utf8)

    static let sandbox = Data(#"{"attribution": true, "orgId": 1234567890}"#.utf8)

    static let invalid = Data("not json".utf8)
}

// MARK: - Attribution Model Tests

final class AttributionModelTests: XCTestCase {

    func testDecodesTapThroughPayload() throws {
        let attribution = try JSONDecoder().decode(AdSearch.Attribution.self, from: Fixture.tapThrough)

        XCTAssertTrue(attribution.attribution)
        XCTAssertEqual(attribution.orgId, 40669820)
        XCTAssertEqual(attribution.campaignId, 542370539)
        XCTAssertEqual(attribution.conversionType, "Download")
        XCTAssertEqual(attribution.claimType, "Click")
        XCTAssertEqual(attribution.clickDate, "2024-10-08T17:17Z")
        XCTAssertNil(attribution.impressionDate)
        XCTAssertEqual(attribution.adGroupId, 542317095)
        XCTAssertEqual(attribution.countryOrRegion, "US")
        XCTAssertEqual(attribution.keywordId, 87675432)
        XCTAssertEqual(attribution.adId, 542317136)
        XCTAssertEqual(attribution.supplyPlacement, "APPSTORE_SEARCH_RESULTS")
        XCTAssertNil(attribution.creativeSetId)
        XCTAssertFalse(attribution.isSandbox)
    }

    func testDecodesViewThroughPayload() throws {
        let attribution = try JSONDecoder().decode(AdSearch.Attribution.self, from: Fixture.viewThrough)

        XCTAssertEqual(attribution.conversionType, "PreOrder")
        XCTAssertEqual(attribution.claimType, "Impression")
        XCTAssertEqual(attribution.impressionDate, "2024-10-08T17:17Z")
        XCTAssertNil(attribution.clickDate)
        XCTAssertNil(attribution.keywordId)
        XCTAssertEqual(attribution.supplyPlacement, "APPSTORE_TODAY_TAB")
        XCTAssertEqual(attribution.creativeSetId, 542317200)
    }

    func testDecodesPayloadWithoutAttribution() throws {
        let attribution = try JSONDecoder().decode(AdSearch.Attribution.self, from: Fixture.noAttribution)

        XCTAssertFalse(attribution.attribution)
        XCTAssertNil(attribution.orgId)
        XCTAssertNil(attribution.campaignId)
        XCTAssertNil(attribution.supplyPlacement)
        XCTAssertFalse(attribution.isSandbox)
    }

    func testSandboxOrgId() throws {
        let attribution = try JSONDecoder().decode(AdSearch.Attribution.self, from: Fixture.sandbox)

        XCTAssertEqual(AdSearch.Attribution.sandboxOrgId, 1234567890)
        XCTAssertTrue(attribution.isSandbox)
    }

    func testEncodesAndDecodesRoundTrip() throws {
        let attribution = try JSONDecoder().decode(AdSearch.Attribution.self, from: Fixture.viewThrough)
        let decoded = try JSONDecoder().decode(AdSearch.Attribution.self, from: JSONEncoder().encode(attribution))

        XCTAssertEqual(decoded.campaignId, attribution.campaignId)
        XCTAssertEqual(decoded.impressionDate, attribution.impressionDate)
        XCTAssertEqual(decoded.supplyPlacement, attribution.supplyPlacement)
        XCTAssertEqual(decoded.creativeSetId, attribution.creativeSetId)
    }
}

// MARK: - Request Tests

final class RequestTests: XCTestCase {

    func testVersion() {
        XCTAssertEqual(AdSearch.version, "1.4.1")
    }

    func testMakeRequest() throws {
        let request = try XCTUnwrap(AdSearch.makeRequest(token: "TOKEN"))

        XCTAssertEqual(request.url?.absoluteString, "https://api-adservices.apple.com/api/v1/")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "text/plain; charset=utf-8")
        XCTAssertEqual(request.httpBody, Data("TOKEN".utf8))
        XCTAssertEqual(request.cachePolicy, .reloadIgnoringLocalAndRemoteCacheData)
        XCTAssertEqual(request.timeoutInterval, 120)
    }

    func testAttributionTokenDoesNotCrash() {
        _ = AdSearch.attributionToken()
    }
}

// MARK: - Attribution Flow Tests

final class AttributionFlowTests: XCTestCase {

    private var session: URLSession!

    override func setUp() {
        super.setUp()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        session = URLSession(configuration: configuration)
    }

    override func tearDown() {
        MockURLProtocol.configure([])
        session.invalidateAndCancel()
        session = nil
        super.tearDown()
    }

    private func run(token: String? = "TOKEN", _ stubs: [MockURLProtocol.Stub]) -> Result<AdSearch.Attribution, any Error> {
        MockURLProtocol.configure(stubs)
        let expectation = expectation(description: "completion")
        let box = ResultBox()
        AdSearch.attribution(token: token, session: session, retryInterval: 0.01) { result in
            box.result = result
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 5)
        return box.result!
    }

    private func assertError(_ result: Result<AdSearch.Attribution, any Error>, _ expected: AdSearch.AdSearchError, file: StaticString = #filePath, line: UInt = #line) {
        guard case let .failure(error) = result, let error = error as? AdSearch.AdSearchError else {
            return XCTFail("Expected \(expected), got \(result)", file: file, line: line)
        }
        XCTAssertEqual(error, expected, file: file, line: line)
    }

    func testMissingTokenFailsWithoutRequest() {
        assertError(run(token: nil, []), .invalidToken)
        XCTAssertTrue(MockURLProtocol.requests.isEmpty)
    }

    func testSuccess() throws {
        let attribution = try run([.response(statusCode: 200, body: Fixture.tapThrough)]).get()

        XCTAssertEqual(attribution.campaignId, 542370539)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
        XCTAssertEqual(MockURLProtocol.requests.first?.url?.absoluteString, "https://api-adservices.apple.com/api/v1/")
        XCTAssertEqual(MockURLProtocol.requests.first?.httpMethod, "POST")
    }

    func testUndecodableBodyFails() {
        assertError(run([.response(statusCode: 200, body: Fixture.invalid)]), .invalidResponse)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }

    func testBadRequestIsInvalidToken() {
        assertError(run([.response(statusCode: 400, body: Data())]), .invalidToken)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }

    func testNotFoundIsRetriedUntilSuccess() throws {
        let attribution = try run([
            .response(statusCode: 404, body: Data()),
            .response(statusCode: 404, body: Data()),
            .response(statusCode: 200, body: Fixture.tapThrough),
        ]).get()

        XCTAssertTrue(attribution.attribution)
        XCTAssertEqual(MockURLProtocol.requests.count, 3)
    }

    func testServerErrorIsRetried() throws {
        _ = try run([
            .response(statusCode: 500, body: Data()),
            .response(statusCode: 200, body: Fixture.noAttribution),
        ]).get()

        XCTAssertEqual(MockURLProtocol.requests.count, 2)
    }

    func testRetriesStopAfterThreeAttempts() {
        let stubs = Array(repeating: MockURLProtocol.Stub.response(statusCode: 404, body: Data()), count: 10)

        assertError(run(stubs), .invalidResponse)
        XCTAssertEqual(MockURLProtocol.requests.count, AdSearch.maxRetries + 1)
    }

    func testUnexpectedStatusIsNotRetried() {
        assertError(run([.response(statusCode: 403, body: Data())]), .invalidResponse)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }

    func testNetworkErrorIsReturned() {
        let result = run([.failure(URLError(.notConnectedToInternet))])

        guard case let .failure(error) = result else {
            return XCTFail("Expected failure")
        }
        XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }

    func testDefaults() {
        XCTAssertEqual(AdSearch.maxRetries, 3)
        XCTAssertEqual(AdSearch.defaultRetryInterval, 5)
    }
}

// MARK: - Public API Tests

final class PublicAPITests: XCTestCase {

    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(MockURLProtocol.self)
        MockURLProtocol.configure([.response(statusCode: 200, body: Fixture.tapThrough)])
    }

    override func tearDown() {
        URLProtocol.unregisterClass(MockURLProtocol.self)
        MockURLProtocol.configure([])
        super.tearDown()
    }

    private func assertExpected(_ result: Result<AdSearch.Attribution, any Error>, file: StaticString = #filePath, line: UInt = #line) {
        switch result {
        case let .success(attribution):
            XCTAssertEqual(attribution.campaignId, 542370539, file: file, line: line)
        case let .failure(error):
            XCTAssertEqual(error as? AdSearch.AdSearchError, .invalidToken, file: file, line: line)
        }
    }

    func testCompletionAPI() {
        let expectation = expectation(description: "completion")
        let box = ResultBox()
        AdSearch.attribution { result in
            box.result = result
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 5)
        assertExpected(box.result!)
    }

    func testAsyncAPI() async {
        do {
            let attribution = try await AdSearch.attribution()
            XCTAssertEqual(attribution.campaignId, 542370539)
        } catch {
            XCTAssertEqual(error as? AdSearch.AdSearchError, .invalidToken)
        }
    }
}

// MARK: - Helpers

final class ResultBox: @unchecked Sendable {
    var result: Result<AdSearch.Attribution, any Error>?
}
