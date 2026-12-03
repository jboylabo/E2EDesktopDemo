import Foundation
import Observation

enum EventChannel: String, CaseIterable, Identifiable {
    case orders = "orders.events"
    case payments = "payments.webhooks"
    case auth = "auth.audit"

    var id: String { rawValue }

    var sampleEventType: String {
        switch self {
        case .orders:
            return "order.fulfilled"
        case .payments:
            return "payment.captured"
        case .auth:
            return "auth.mfa.verified"
        }
    }

    var errorEventType: String {
        switch self {
        case .orders:
            return "order.validation_failed"
        case .payments:
            return "payment.webhook_timeout"
        case .auth:
            return "auth.token.rejected"
        }
    }
}

enum ChannelSelection: Hashable, Identifiable {
    case all
    case channel(EventChannel)

    var id: String {
        switch self {
        case .all:
            return "all"
        case .channel(let ch):
            return ch.rawValue
        }
    }

    var title: String {
        switch self {
        case .all:
            return "All Channels"
        case .channel(let ch):
            return ch.rawValue
        }
    }
}

enum StatusFilter: String, CaseIterable, Identifiable {
    case all = "all"
    case ok = "ok"
    case error = "error"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:
            return "All"
        case .ok:
            return "200 OK"
        case .error:
            return "422 / 500 Error"
        }
    }
}

enum ErrorRateOption: Int, CaseIterable, Identifiable {
    case zero = 0
    case half = 50
    case always = 100

    var id: Int { rawValue }

    var label: String {
        "\(rawValue)%"
    }
}

struct WebhookEvent: Identifiable, Equatable {
    let id: String
    let channel: EventChannel
    var eventType: String
    var statusCode: Int
    var timestamp: String
    var attempts: Int
    var payload: String

    var isError: Bool {
        statusCode >= 400
    }

    var statusText: String {
        switch statusCode {
        case 200:
            return "200 OK"
        case 422:
            return "422 Error"
        default:
            return "\(statusCode) Error"
        }
    }
}

@Observable
final class InspectorStore {
    var events: [WebhookEvent]
    var channelSelection: ChannelSelection = .all {
        didSet { syncSelectionWithFilter() }
    }
    var statusFilter: StatusFilter = .all {
        didSet { syncSelectionWithFilter() }
    }
    var searchQuery: String = "" {
        didSet { syncSelectionWithFilter() }
    }
    var selectedEventID: String?

    var errorRate: ErrorRateOption = .zero
    var includeTraceMetadata: Bool = false
    var autoSelectSimulatedEvents: Bool = true

    var lastActionMessage: String = "Ready"

    private var nextSequenceNumber: Int = 1004
    private var simulatedCounter: Int = 0

    init() {
        let initialEvents: [WebhookEvent] = [
            WebhookEvent(
                id: "evt-1003",
                channel: .auth,
                eventType: "auth.session.expired",
                statusCode: 500,
                timestamp: "10:03:30",
                attempts: 1,
                payload: """
                {
                  "id": "evt-1003",
                  "channel": "auth.audit",
                  "event": "auth.session.expired",
                  "userId": "usr_77",
                  "error": "token_store_timeout"
                }
                """
            ),
            WebhookEvent(
                id: "evt-1002",
                channel: .payments,
                eventType: "payment.failed",
                statusCode: 422,
                timestamp: "10:02:15",
                attempts: 1,
                payload: """
                {
                  "id": "evt-1002",
                  "channel": "payments.webhooks",
                  "event": "payment.failed",
                  "paymentId": "pay_404",
                  "reason": "card_declined"
                }
                """
            ),
            WebhookEvent(
                id: "evt-1001",
                channel: .orders,
                eventType: "order.created",
                statusCode: 200,
                timestamp: "10:01:00",
                attempts: 1,
                payload: """
                {
                  "id": "evt-1001",
                  "channel": "orders.events",
                  "event": "order.created",
                  "orderId": "ord_901",
                  "amount": 4800,
                  "currency": "JPY"
                }
                """
            )
        ]
        self.events = initialEvents
        self.selectedEventID = initialEvents.first?.id
    }

    var filteredEvents: [WebhookEvent] {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return events.filter { event in
            let matchesChannel: Bool
            switch channelSelection {
            case .all:
                matchesChannel = true
            case .channel(let ch):
                matchesChannel = event.channel == ch
            }

            let matchesStatus: Bool
            switch statusFilter {
            case .all:
                matchesStatus = true
            case .ok:
                matchesStatus = !event.isError
            case .error:
                matchesStatus = event.isError
            }

            let matchesQuery: Bool
            if trimmedQuery.isEmpty {
                matchesQuery = true
            } else {
                matchesQuery =
                    event.id.localizedStandardContains(trimmedQuery) ||
                    event.eventType.localizedStandardContains(trimmedQuery) ||
                    event.channel.rawValue.localizedStandardContains(trimmedQuery) ||
                    event.payload.localizedStandardContains(trimmedQuery)
            }

            return matchesChannel && matchesStatus && matchesQuery
        }
    }

    var selectedEvent: WebhookEvent? {
        let visible = filteredEvents
        if let selectedEventID, let match = visible.first(where: { $0.id == selectedEventID }) {
            return match
        }
        return visible.first
    }

    var summaryText: String {
        "Showing \(filteredEvents.count) of \(events.count) events"
    }

    var activeFilterDescription: String {
        "Channel: \(channelSelection.title) | Status: \(statusFilter.title)"
    }

    var settingsBadgeText: String {
        let traceLabel = includeTraceMetadata ? "On" : "Off"
        let autoSelectLabel = autoSelectSimulatedEvents ? "On" : "Off"
        return "Error Rate: \(errorRate.label) | Trace: \(traceLabel) | Auto-Select: \(autoSelectLabel)"
    }

    func simulateEvent() {
        simulatedCounter += 1
        let eventID = "evt-\(nextSequenceNumber)"
        nextSequenceNumber += 1

        let targetChannel: EventChannel
        switch channelSelection {
        case .channel(let selected):
            targetChannel = selected
        case .all:
            let allChannels = EventChannel.allCases
            targetChannel = allChannels[(simulatedCounter - 1) % allChannels.count]
        }

        let shouldFail: Bool
        switch errorRate {
        case .zero:
            shouldFail = false
        case .half:
            shouldFail = simulatedCounter.isMultiple(of: 2)
        case .always:
            shouldFail = true
        }

        let statusCode = shouldFail ? (simulatedCounter.isMultiple(of: 2) ? 422 : 500) : 200
        let eventType = shouldFail ? targetChannel.errorEventType : targetChannel.sampleEventType
        let minute = 10 + (simulatedCounter / 60)
        let second = simulatedCounter % 60
        let timestamp = String(format: "10:%02d:%02d", minute, second)

        var lines: [String] = [
            "{",
            "  \"id\": \"\(eventID)\",",
            "  \"channel\": \"\(targetChannel.rawValue)\",",
            "  \"event\": \"\(eventType)\",",
            "  \"simulatedIndex\": \(simulatedCounter),"
        ]
        if includeTraceMetadata {
            lines.append("  \"traceId\": \"trc_\(eventID)\",")
        }
        lines.append("  \"status\": \(statusCode)")
        lines.append("}")

        let newEvent = WebhookEvent(
            id: eventID,
            channel: targetChannel,
            eventType: eventType,
            statusCode: statusCode,
            timestamp: timestamp,
            attempts: 1,
            payload: lines.joined(separator: "\n")
        )

        events.insert(newEvent, at: 0)
        if autoSelectSimulatedEvents {
            selectedEventID = newEvent.id
        } else {
            syncSelectionWithFilter()
        }
        lastActionMessage = "Simulated \(newEvent.id) (\(newEvent.statusText))"
    }

    func clearEvents() {
        events.removeAll()
        selectedEventID = nil
        lastActionMessage = "Cleared all events"
    }

    func retryEvent(id: String) {
        guard let index = events.firstIndex(where: { $0.id == id }) else { return }
        events[index].attempts += 1
        events[index].statusCode = 200
        let attemptCount = events[index].attempts
        let eventID = events[index].id
        let channelName = events[index].channel.rawValue
        let eventName = events[index].eventType
        events[index].payload = """
        {
          "id": "\(eventID)",
          "channel": "\(channelName)",
          "event": "\(eventName)",
          "retryAttempt": \(attemptCount),
          "status": 200,
          "resolution": "delivered_on_retry"
        }
        """
        selectedEventID = eventID
        lastActionMessage = "Retried \(eventID) -> 200 OK (Attempt #\(attemptCount))"
        syncSelectionWithFilter()
    }

    private func syncSelectionWithFilter() {
        let visible = filteredEvents
        if let selectedEventID, visible.contains(where: { $0.id == selectedEventID }) {
            return
        }
        selectedEventID = visible.first?.id
    }
}
