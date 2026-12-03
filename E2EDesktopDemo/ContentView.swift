import SwiftUI

struct ContentView: View {
    @Bindable var store: InspectorStore
    @Environment(\.openWindow) private var openWindow
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 280)
        } detail: {
            mainInspectorContent
        }
        .navigationTitle("Webhook & Event Inspector")
    }

    private var sidebarContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Channels")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                channelButton(.all)
                ForEach(EventChannel.allCases) { channel in
                    channelButton(.channel(channel))
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Status Filter")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ForEach(StatusFilter.allCases) { filter in
                    statusFilterButton(filter)
                }
            }

            Spacer()

            Divider()

            Button("Settings…") {
                openWindow(id: "settings")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Settings…")
            .accessibilityIdentifier("open-settings-button")
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func channelButton(_ selection: ChannelSelection) -> some View {
        let isSelected = store.channelSelection == selection
        return Button {
            store.channelSelection = selection
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                Text(selection.title)
                    .font(.system(.body, design: selection == .all ? .default : .monospaced))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(selection.title)
        .accessibilityIdentifier("channel-\(selection.id)")
    }

    private func statusFilterButton(_ filter: StatusFilter) -> some View {
        let isSelected = store.statusFilter == filter
        return Button {
            store.statusFilter = filter
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                Text(filter.title)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(filter.title)
        .accessibilityIdentifier("status-filter-\(filter.id)")
    }

    private var mainInspectorContent: some View {
        VStack(spacing: 0) {
            controlBar
            Divider()
            statusBanner
            Divider()
            HSplitView {
                eventListPane
                    .frame(minWidth: 340, idealWidth: 400, maxHeight: .infinity)
                eventDetailPane
                    .frame(minWidth: 340, idealWidth: 420, maxHeight: .infinity)
            }
        }
    }

    private var controlBar: some View {
        HStack(spacing: 12) {
            TextField("Search events", text: $store.searchQuery)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Search events")
                .accessibilityIdentifier("search-events-input")

            if !store.searchQuery.isEmpty {
                Button("Reset Search") {
                    store.searchQuery = ""
                }
                .accessibilityIdentifier("reset-search-button")
            }

            Button("Simulate Event") {
                store.simulateEvent()
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("simulate-event-button")

            Button("Clear") {
                store.clearEvents()
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("clear-events-button")
        }
        .padding(12)
    }

    private var statusBanner: some View {
        HStack(spacing: 16) {
            Text(store.summaryText)
                .font(.subheadline.weight(.medium))
                .accessibilityIdentifier("event-count-summary")

            Text(store.activeFilterDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("active-filter-status")

            Spacer()

            Text(store.settingsBadgeText)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("active-settings-badge")

            Text(store.lastActionMessage)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .accessibilityIdentifier("last-action-status")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var eventListPane: some View {
        Group {
            if store.filteredEvents.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("No matching events")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("empty-events-placeholder")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(store.filteredEvents) { event in
                            eventRow(event)
                        }
                    }
                    .padding(10)
                }
                .accessibilityIdentifier("events-scroll-view")
            }
        }
    }

    private func eventRow(_ event: WebhookEvent) -> some View {
        let isSelected = store.selectedEvent?.id == event.id
        return Button {
            store.selectedEventID = event.id
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Circle()
                    .fill(event.isError ? Color.red : Color.green)
                    .frame(width: 8, height: 8)

                VStack(alignment: .leading, spacing: 3) {
                    Text(event.eventType)
                        .font(.system(.body, design: .monospaced).weight(.medium))
                    HStack(spacing: 6) {
                        Text(event.id)
                        Text("•")
                        Text(event.channel.rawValue)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(event.statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(event.isError ? Color.red : Color.green)
                    Text(event.timestamp)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(event.id) \(event.eventType) \(event.channel.rawValue) \(event.statusText) \(event.timestamp)")
        .accessibilityIdentifier("event-row-\(event.id)")
    }

    private var eventDetailPane: some View {
        Group {
            if let selected = store.selectedEvent {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(selected.eventType)
                                .font(.title3.monospaced().weight(.semibold))
                                .accessibilityIdentifier("detail-event-type")

                            HStack(spacing: 10) {
                                Text(selected.id)
                                    .font(.caption.monospaced())
                                    .accessibilityIdentifier("detail-event-id")
                                Text(selected.channel.rawValue)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                    .accessibilityIdentifier("detail-event-channel")
                            }
                        }

                        Spacer()

                        Text(selected.statusText)
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(selected.isError ? Color.red.opacity(0.15) : Color.green.opacity(0.15))
                            )
                            .foregroundStyle(selected.isError ? Color.red : Color.green)
                            .accessibilityIdentifier("detail-event-status")
                    }

                    HStack(spacing: 14) {
                        Text("Attempts: \(selected.attempts)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("detail-event-attempts")

                        Text("Received at \(selected.timestamp)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("detail-event-timestamp")

                        Spacer()

                        Button("Retry Delivery") {
                            store.retryEvent(id: selected.id)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("retry-event-button")
                    }

                    Divider()

                    Text("JSON Payload")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ScrollView {
                        Text(selected.payload)
                            .font(.system(.callout, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .accessibilityIdentifier("detail-event-payload")
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(nsColor: .textBackgroundColor))
                    )
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("No event selected")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("detail-empty-placeholder")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

#Preview {
    ContentView(store: InspectorStore())
}
