import Foundation

struct HealthResponse: Decodable, Equatable {
    let status: String
    let service: String
    let env: String
    let timestamp: String
    let version: String
}

enum APIClientError: LocalizedError {
    case invalidURL
    case badStatus(Int, String?)
    case decoding
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .badStatus(let code, let detail):
            if let detail, !detail.isEmpty { return detail }
            return "API returned status \(code)"
        case .decoding:
            return "Could not decode API response"
        case .transport(let message):
            return message
        }
    }
}

/// Thin async HTTP client for health + chart generation.
final class APIClient: @unchecked Sendable {
    private let baseURL: URL
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
    }

    func fetchHealth() async throws -> HealthResponse {
        let url = baseURL.appending(path: "health")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await perform(request)
        do {
            return try decoder.decode(HealthResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func generateChart(_ body: ChartGenerateRequest) async throws -> DualChartResponse {
        let url = baseURL.appending(path: "charts/generate")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 60
        let data = try await perform(request)
        do {
            return try decoder.decode(DualChartResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// 定盤輔助 — current + adjacent 時辰 with 命宮 / star diffs (NS-23).
    func fetchDingpan(_ body: ChartGenerateRequest) async throws -> DingpanAssistResponse {
        let url = baseURL.appending(path: "charts/dingpan")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 60
        let data = try await perform(request)
        do {
            return try decoder.decode(DingpanAssistResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// Exchange Apple identity token for a backend JWT session (NS-04).
    func signInWithApple(_ body: AppleSignInRequestBody) async throws -> AuthSession {
        let url = baseURL.appending(path: "auth/apple")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 30
        let data = try await perform(request)
        do {
            return try decoder.decode(AuthSession.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func fetchMe(accessToken: String) async throws -> AuthUser {
        let url = baseURL.appending(path: "auth/me")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(AuthUser.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func logout(accessToken: String) async throws -> LogoutResponse {
        let url = baseURL.appending(path: "auth/logout")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(LogoutResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }


    // MARK: - Push (NS-34)

    /// Register or refresh the APNs device token (`PUT /push/device`).
    func registerPushDevice(
        _ body: DeviceRegistrationRequest,
        accessToken: String
    ) async throws -> DeviceRegistrationResponse {
        let url = baseURL.appending(path: "push/device")
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 30
        let data = try await perform(request)
        do {
            return try decoder.decode(DeviceRegistrationResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func fetchPushPreferences(accessToken: String) async throws -> PushPreferencesResponse {
        let url = baseURL.appending(path: "push/preferences")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(PushPreferencesResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func updatePushPreferences(
        accessToken: String,
        dailyPushEnabled: Bool? = nil,
        eveningWindDownEnabled: Bool? = nil,
        quietHoursStart: String? = nil,
        quietHoursEnd: String? = nil,
        morningSendTime: String? = nil,
        optOutReason: String? = nil,
        firstGuidanceEligibleAt: String? = nil
    ) async throws -> PushPreferencesResponse {
        let url = baseURL.appending(path: "push/preferences")
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let body = PushPreferencesRequest(
            dailyPushEnabled: dailyPushEnabled,
            eveningWindDownEnabled: eveningWindDownEnabled,
            quietHoursStart: quietHoursStart,
            quietHoursEnd: quietHoursEnd,
            morningSendTime: morningSendTime,
            optOutReason: optOutReason,
            firstGuidanceEligibleAt: firstGuidanceEligibleAt
        )
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(PushPreferencesResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-61 — one-tap mute from notification actions.
    func mutePush(
        accessToken: String,
        duration: String,
        reason: String? = nil
    ) async throws -> MutePushResponse {
        let url = baseURL.appending(path: "push/mute")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(MutePushRequest(duration: duration, reason: reason))
        let data = try await perform(request)
        do {
            return try decoder.decode(MutePushResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-70 — intentional Pause until ISO timestamp (suppress remote morning push).
    func pausePush(
        accessToken: String,
        pauseUntil: String,
        reason: String? = nil
    ) async throws -> PausePushResponse {
        let url = baseURL.appending(path: "push/pause")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(
            PausePushRequest(pauseUntil: pauseUntil, reason: reason)
        )
        let data = try await perform(request)
        do {
            return try decoder.decode(PausePushResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-70 — clear Pause on early resume (does not cancel subscription).
    func resumePushPause(accessToken: String) async throws -> PausePushResponse {
        let url = baseURL.appending(path: "push/pause/resume")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(PausePushResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-100 — report ritual-done so remote morning skip re-checks at send time.
    func reportPushRitualDone(
        accessToken: String,
        dayKey: String,
        signal: String,
        timezone: String
    ) async throws -> RitualDoneResponse {
        let url = baseURL.appending(path: "push/ritual-done")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(
            RitualDoneRequest(dayKey: dayKey, signal: signal, timezone: timezone)
        )
        let data = try await perform(request)
        do {
            return try decoder.decode(RitualDoneResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-114 — sync morning ignore cooldown for remote dispatch skip.
    func syncPushCooldown(
        accessToken: String,
        cooldownActive: Bool,
        morningIgnoreStreak: Int,
        dayKey: String,
        signal: String,
        timezone: String
    ) async throws -> CooldownSyncResponse {
        let url = baseURL.appending(path: "push/cooldown")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(
            CooldownSyncRequest(
                cooldownActive: cooldownActive,
                morningIgnoreStreak: morningIgnoreStreak,
                dayKey: dayKey,
                signal: signal,
                timezone: timezone
            )
        )
        let data = try await perform(request)
        do {
            return try decoder.decode(CooldownSyncResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-153 — sync reactivation quiet for dormant outbound skip.
    func syncReactivationQuiet(
        accessToken: String,
        quietActive: Bool,
        ignoreStreak: Int,
        touchId: String?,
        signal: String,
        timezone: String
    ) async throws -> ReactivationQuietSyncResponse {
        let url = baseURL.appending(path: "push/reactivation-quiet")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(
            ReactivationQuietSyncRequest(
                quietActive: quietActive,
                ignoreStreak: ignoreStreak,
                touchId: touchId,
                signal: signal,
                timezone: timezone
            )
        )
        let data = try await perform(request)
        do {
            return try decoder.decode(ReactivationQuietSyncResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - 命理學堂 glossary (NS-47)

    func fetchGlossaryCatalog() async throws -> GlossaryCatalogDTO {
        let url = baseURL.appending(path: "glossary")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await perform(request)
        do {
            return try decoder.decode(GlossaryCatalogDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func fetchGlossaryEntry(key: String) async throws -> GlossaryEntryDTO {
        // One path segment (dots preserved); Unicode star/palace names percent-encoded.
        var allowed = CharacterSet.urlPathAllowed
        allowed.insert(charactersIn: ".")
        let encoded = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
        let root = baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let entryURL = URL(string: "\(root)/glossary/entries/\(encoded)") else {
            throw APIClientError.invalidURL
        }
        var request = URLRequest(url: entryURL)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await perform(request)
        do {
            return try decoder.decode(GlossaryEntryDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func resolveGlossaryTerm(term: String, system: String?) async throws -> GlossaryResolveDTO {
        var components = URLComponents(
            url: baseURL.appending(path: "glossary/resolve"),
            resolvingAgainstBaseURL: false
        )
        var items = [URLQueryItem(name: "term", value: term)]
        if let system, !system.isEmpty {
            items.append(URLQueryItem(name: "system", value: system))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw APIClientError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await perform(request)
        do {
            return try decoder.decode(GlossaryResolveDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - AI interpretation cards (NS-38)

    func fetchInterpretation(_ body: InterpretationRequestBody) async throws -> InterpretationResponseDTO {
        let url = baseURL.appending(path: "ai/interpret")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 45
        let data = try await perform(request)
        do {
            return try decoder.decode(InterpretationResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - Finite chart Q&A (NS-120)

    func askChartQA(
        _ body: ChartQARequestBody,
        accessToken: String
    ) async throws -> ChartQAResponseDTO {
        let url = baseURL.appending(path: "ai/chart-qa")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 45
        let data = try await perform(request)
        do {
            return try decoder.decode(ChartQAResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func fetchChartQAQuota(accessToken: String) async throws -> ChartQAQuotaDTO {
        let url = baseURL.appending(path: "ai/chart-qa/quota")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(ChartQAQuotaDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - Explore conversational Q&A (NS-44)

    func askExploreQA(
        _ body: ExploreQARequestBody,
        accessToken: String
    ) async throws -> ExploreQAResponseDTO {
        let url = baseURL.appending(path: "ai/qa")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 45
        let data = try await perform(request)
        do {
            return try decoder.decode(ExploreQAResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func fetchQAQuota(accessToken: String) async throws -> ExploreQAQuotaDTO {
        let url = baseURL.appending(path: "ai/qa/quota")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(ExploreQAQuotaDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - 雙盤 cross-analysis (NS-45)

    func fetchCrossAnalysis(
        _ body: CrossAnalysisRequestBody,
        accessToken: String
    ) async throws -> CrossAnalysisResponseDTO {
        let url = baseURL.appending(path: "ai/cross-analysis")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 45
        let data = try await perform(request)
        do {
            return try decoder.decode(CrossAnalysisResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - Share cards (NS-46)

    func createShareCard(
        _ body: ShareCardRequestBody,
        accessToken: String
    ) async throws -> ShareCardResponseDTO {
        let url = baseURL.appending(path: "share/cards")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        request.timeoutInterval = 45
        let data = try await perform(request)
        do {
            return try decoder.decode(ShareCardResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - 合盤 friendships (NS-35)

    func claimFriendUsername(
        _ body: ClaimUsernameRequestBody,
        accessToken: String
    ) async throws -> ClaimUsernameResponseDTO {
        let url = baseURL.appending(path: "friends/username")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(ClaimUsernameResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func upsertFriendChart(
        _ chart: ChartIdentityDTO,
        accessToken: String
    ) async throws -> ClaimUsernameResponseDTO {
        let url = baseURL.appending(path: "friends/chart")
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(UpsertFriendChartRequestBody(chart: chart))
        let data = try await perform(request)
        do {
            return try decoder.decode(ClaimUsernameResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func fetchFriends(accessToken: String) async throws -> FriendsBundleDTO {
        let url = baseURL.appending(path: "friends")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(FriendsBundleDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func addFriend(
        _ body: AddFriendRequestBody,
        accessToken: String
    ) async throws -> FriendshipEdgeDTO {
        let url = baseURL.appending(path: "friends/add")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(FriendshipEdgeDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func respondFriend(
        _ body: RespondFriendRequestBody,
        accessToken: String
    ) async throws -> FriendshipEdgeDTO {
        let url = baseURL.appending(path: "friends/respond")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(FriendshipEdgeDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func updateFriendSharePermissions(
        _ body: SharePermissionsRequestBody,
        accessToken: String
    ) async throws -> SharePermissionsResponseDTO {
        let url = baseURL.appending(path: "friends/permissions")
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(SharePermissionsResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func compareFriend(
        _ body: CompareFriendRequestBody,
        accessToken: String
    ) async throws -> CompatibilityCompareDTO {
        let url = baseURL.appending(path: "friends/compare")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(CompatibilityCompareDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-119 — mutual-consent read-only 命盤 peek (never raw birth fields).
    func peekFriendChart(
        friendId: String,
        accessToken: String
    ) async throws -> FriendChartPeekDTO {
        let url = baseURL.appending(path: "friends/\(friendId)/chart-peek")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(FriendChartPeekDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - 合盤 consent-first invites (NS-90)

    func createHepanInvite(accessToken: String) async throws -> HepanInviteDTO {
        let url = baseURL.appending(path: "friends/invites")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(HepanInviteDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func peekHepanInvite(token: String, accessToken: String) async throws -> HepanInviteDTO {
        let url = baseURL.appending(path: "friends/invites/\(token)")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(HepanInviteDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func acceptHepanInvite(
        _ body: AcceptInviteRequestBody,
        accessToken: String
    ) async throws -> FriendshipEdgeDTO {
        let url = baseURL.appending(path: "friends/invites/accept")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(FriendshipEdgeDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func resendHepanInvite(
        _ body: ResendInviteRequestBody,
        accessToken: String
    ) async throws -> HepanInviteDTO {
        let url = baseURL.appending(path: "friends/invites/resend")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(HepanInviteDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// NS-146 — soft revoke via idempotent ``DELETE /friends/{id}/revoke``.
    func revokeFriend(friendId: String, accessToken: String) async throws {
        let url = baseURL.appending(path: "friends/\(friendId)/revoke")
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        _ = try await perform(request)
    }

    func updateContactsSync(
        _ body: ContactsSyncRequestBody,
        accessToken: String
    ) async throws -> ContactsSyncDTO {
        let url = baseURL.appending(path: "friends/contacts-sync")
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(ContactsSyncDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - Profile settings (NS-37)

    func fetchProfileSettings(accessToken: String) async throws -> ProfileSettingsResponse {
        let url = baseURL.appending(path: "profile/settings")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(ProfileSettingsResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    // MARK: - Entitlements (NS-42)

    func fetchEntitlements(accessToken: String) async throws -> EntitlementDTO {
        let url = baseURL.appending(path: "entitlements")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(EntitlementDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func syncEntitlements(
        _ body: EntitlementSyncRequestDTO,
        accessToken: String
    ) async throws -> EntitlementDTO {
        let url = baseURL.appending(path: "entitlements/sync")
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(EntitlementDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func checkEntitlementGate(
        feature: String,
        accessToken: String
    ) async throws -> EntitlementGateDTO {
        var components = URLComponents(
            url: baseURL.appending(path: "entitlements/gate"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "feature", value: feature)]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let data = try await perform(request)
        do {
            return try decoder.decode(EntitlementGateDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    /// StoreKit 2 transaction verification → updates `premium_until` (NS-43).
    func verifyStoreKit(
        _ body: StoreKitVerifyRequestDTO,
        accessToken: String
    ) async throws -> StoreKitVerifyResponseDTO {
        let url = baseURL.appending(path: "entitlements/verify")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        let data = try await perform(request)
        do {
            return try decoder.decode(StoreKitVerifyResponseDTO.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    func updateProfileSettings(
        accessToken: String,
        locale: String,
        appearance: String,
        sihuaSchool: String? = nil,
        sihuaCustomTable: [String: [String: String]]? = nil
    ) async throws -> ProfileSettingsResponse {
        let url = baseURL.appending(path: "profile/settings")
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(
            ProfileSettingsRequest(
                locale: locale,
                appearance: appearance,
                sihuaSchool: sihuaSchool,
                sihuaCustomTable: sihuaCustomTable
            )
        )
        let data = try await perform(request)
        do {
            return try decoder.decode(ProfileSettingsResponse.self, from: data)
        } catch {
            throw APIClientError.decoding
        }
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIClientError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.badStatus(-1, nil)
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8)
            throw APIClientError.badStatus(http.statusCode, detail)
        }
        return data
    }
}
