import Foundation

struct StudioAPIClient: Sendable {
    let baseURL: URL

    init(port: Int) {
        self.baseURL = URL(string: "http://localhost:\(port)")!
    }

    func fetchHealth() async throws -> EngineHealth {
        let url = baseURL.appendingPathComponent("health")
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(EngineHealth.self, from: data)
    }

    func fetchBatchStatus() async throws -> BatchStatus {
        let url = baseURL.appendingPathComponent("batch/status")
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(BatchStatus.self, from: data)
    }

    func processSingle(payload: [String: Any]) async throws -> SingleProcessResponse {
        let data = try await post(path: "process_single", body: payload, timeout: 300)
        return try JSONDecoder().decode(SingleProcessResponse.self, from: data)
    }

    func startBatch(payload: [String: Any]) async throws -> BatchStartResponse {
        let data = try await post(path: "batch/start", body: payload, timeout: 30)
        return try JSONDecoder().decode(BatchStartResponse.self, from: data)
    }

    func retryBatch(payload: [String: Any]) async throws -> BatchRetryResponse {
        let data = try await post(path: "batch/retry", body: payload, timeout: 30)
        return try JSONDecoder().decode(BatchRetryResponse.self, from: data)
    }

    func stopBatch() async {
        _ = try? await post(path: "batch/stop", body: [:], timeout: 10)
    }

    private func post(path: String, body: [String: Any], timeout: TimeInterval) async throws -> Data {
        let url = baseURL.appendingPathComponent(path)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await URLSession.shared.data(for: req)
        return data
    }
}
