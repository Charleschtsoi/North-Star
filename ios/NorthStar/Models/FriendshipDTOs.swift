import Foundation

/// DTOs for 合盤 friendships API (NS-35).
struct ChartIdentityDTO: Codable, Equatable, Sendable {
    var dayMasterStem: String?
    var dayMasterElement: String?
    var mingGongStars: [String]

    enum CodingKeys: String, CodingKey {
        case dayMasterStem = "day_master_stem"
        case dayMasterElement = "day_master_element"
        case mingGongStars = "ming_gong_stars"
    }
}

struct ClaimUsernameRequestBody: Codable, Sendable {
    var username: String
    var displayName: String?

    enum CodingKeys: String, CodingKey {
        case username
        case displayName = "display_name"
    }
}

struct ClaimUsernameResponseDTO: Codable, Equatable, Sendable {
    var username: String
    var displayName: String?
    var qrPayload: String
    var isPremium: Bool

    enum CodingKeys: String, CodingKey {
        case username
        case displayName = "display_name"
        case qrPayload = "qr_payload"
        case isPremium = "is_premium"
    }
}

struct UpsertFriendChartRequestBody: Codable, Sendable {
    var chart: ChartIdentityDTO
}

struct AddFriendRequestBody: Codable, Sendable {
    var username: String?
    var qrPayload: String?

    enum CodingKeys: String, CodingKey {
        case username
        case qrPayload = "qr_payload"
    }
}

struct FriendshipEdgeDTO: Codable, Equatable, Sendable {
    var requesterId: String
    var addresseeId: String
    var status: String
    var method: String

    enum CodingKeys: String, CodingKey {
        case requesterId = "requester_id"
        case addresseeId = "addressee_id"
        case status
        case method
    }
}

struct FriendListItemDTO: Codable, Equatable, Identifiable, Sendable {
    var userId: String
    var username: String
    var displayName: String?
    var status: String
    var method: String
    var myPermissions: ChartSharePermissionsDTO
    var theirPermissions: ChartSharePermissionsDTO
    var canCompare: Bool

    var id: String { userId }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case username
        case displayName = "display_name"
        case status
        case method
        case myPermissions = "my_permissions"
        case theirPermissions = "their_permissions"
        case canCompare = "can_compare"
    }
}

struct ChartSharePermissionsDTO: Codable, Equatable, Sendable {
    var shareSummary: Bool
    var shareBazi: Bool
    var shareZiwei: Bool

    enum CodingKeys: String, CodingKey {
        case shareSummary = "share_summary"
        case shareBazi = "share_bazi"
        case shareZiwei = "share_ziwei"
    }
}

struct PendingFriendRequestDTO: Codable, Equatable, Identifiable, Sendable {
    var requesterId: String
    var username: String
    var displayName: String?
    var method: String

    var id: String { requesterId }

    enum CodingKeys: String, CodingKey {
        case requesterId = "requester_id"
        case username
        case displayName = "display_name"
        case method
    }
}

struct FriendsBundleDTO: Codable, Equatable, Sendable {
    var me: ClaimUsernameResponseDTO?
    var friends: [FriendListItemDTO]
    var pendingIncoming: [PendingFriendRequestDTO]
    var pendingOutgoingInvites: [HepanInviteDTO]
    var freeFriendLimit: Int
    var isPremium: Bool
    var contactsSync: ContactsSyncDTO

    enum CodingKeys: String, CodingKey {
        case me
        case friends
        case pendingIncoming = "pending_incoming"
        case pendingOutgoingInvites = "pending_outgoing_invites"
        case freeFriendLimit = "free_friend_limit"
        case isPremium = "is_premium"
        case contactsSync = "contacts_sync"
    }

    init(
        me: ClaimUsernameResponseDTO?,
        friends: [FriendListItemDTO],
        pendingIncoming: [PendingFriendRequestDTO],
        pendingOutgoingInvites: [HepanInviteDTO] = [],
        freeFriendLimit: Int,
        isPremium: Bool,
        contactsSync: ContactsSyncDTO = .init(optIn: false, autoSendInvites: false)
    ) {
        self.me = me
        self.friends = friends
        self.pendingIncoming = pendingIncoming
        self.pendingOutgoingInvites = pendingOutgoingInvites
        self.freeFriendLimit = freeFriendLimit
        self.isPremium = isPremium
        self.contactsSync = contactsSync
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        me = try c.decodeIfPresent(ClaimUsernameResponseDTO.self, forKey: .me)
        friends = try c.decodeIfPresent([FriendListItemDTO].self, forKey: .friends) ?? []
        pendingIncoming = try c.decodeIfPresent(
            [PendingFriendRequestDTO].self, forKey: .pendingIncoming
        ) ?? []
        pendingOutgoingInvites = try c.decodeIfPresent(
            [HepanInviteDTO].self, forKey: .pendingOutgoingInvites
        ) ?? []
        freeFriendLimit = try c.decode(Int.self, forKey: .freeFriendLimit)
        isPremium = try c.decodeIfPresent(Bool.self, forKey: .isPremium) ?? false
        contactsSync = try c.decodeIfPresent(ContactsSyncDTO.self, forKey: .contactsSync)
            ?? ContactsSyncDTO(optIn: false, autoSendInvites: false)
    }
}

/// Opaque 合盤 invite (NS-90) — no birth/chart fields.
struct HepanInviteDTO: Codable, Equatable, Identifiable, Sendable {
    var token: String
    var deepLink: String
    var status: String
    var createdAt: String
    var expiresAt: String
    var inviterId: String
    var acceptedBy: String?
    var inviterUsername: String?
    var inviterDisplayName: String?
    var messageZh: String?

    var id: String { token }

    enum CodingKeys: String, CodingKey {
        case token
        case deepLink = "deep_link"
        case status
        case createdAt = "created_at"
        case expiresAt = "expires_at"
        case inviterId = "inviter_id"
        case acceptedBy = "accepted_by"
        case inviterUsername = "inviter_username"
        case inviterDisplayName = "inviter_display_name"
        case messageZh = "message_zh"
    }
}

struct AcceptInviteRequestBody: Codable, Sendable {
    var token: String?
    var deepLink: String?

    enum CodingKeys: String, CodingKey {
        case token
        case deepLink = "deep_link"
    }
}

struct ResendInviteRequestBody: Codable, Sendable {
    var token: String
}

struct ContactsSyncDTO: Codable, Equatable, Sendable {
    var optIn: Bool
    var autoSendInvites: Bool

    enum CodingKeys: String, CodingKey {
        case optIn = "opt_in"
        case autoSendInvites = "auto_send_invites"
    }
}

struct ContactsSyncRequestBody: Codable, Sendable {
    var optIn: Bool

    enum CodingKeys: String, CodingKey {
        case optIn = "opt_in"
    }
}

struct RespondFriendRequestBody: Codable, Sendable {
    var requesterId: String
    var accept: Bool

    enum CodingKeys: String, CodingKey {
        case requesterId = "requester_id"
        case accept
    }
}

struct SharePermissionsRequestBody: Codable, Sendable {
    var friendId: String
    var shareSummary: Bool?
    var shareBazi: Bool?
    var shareZiwei: Bool?

    enum CodingKeys: String, CodingKey {
        case friendId = "friend_id"
        case shareSummary = "share_summary"
        case shareBazi = "share_bazi"
        case shareZiwei = "share_ziwei"
    }
}

struct SharePermissionsResponseDTO: Codable, Equatable, Sendable {
    var friendId: String
    var permissions: ChartSharePermissionsDTO

    enum CodingKeys: String, CodingKey {
        case friendId = "friend_id"
        case permissions
    }
}

struct CompareFriendRequestBody: Codable, Sendable {
    var friendId: String
    var category: String

    enum CodingKeys: String, CodingKey {
        case friendId = "friend_id"
        case category
    }
}

struct CompatibilityCompareDTO: Codable, Equatable, Sendable {
    var overallScore: Int
    var baziScore: Int
    var ziweiScore: Int
    var category: String
    var categoryScore: Int
    var categories: [String: Int]
    var categoryLabels: [String]
    var summaryZh: String

    enum CodingKeys: String, CodingKey {
        case overallScore = "overall_score"
        case baziScore = "bazi_score"
        case ziweiScore = "ziwei_score"
        case category
        case categoryScore = "category_score"
        case categories
        case categoryLabels = "category_labels"
        case summaryZh = "summary_zh"
    }
}

/// Relationship categories for 合盤 (Product Spec §3.3).
enum HepanCategory: String, CaseIterable, Identifiable, Sendable {
    case love = "愛情"
    case friendship = "友情"
    case career = "事業夥伴"

    var id: String { rawValue }
}
