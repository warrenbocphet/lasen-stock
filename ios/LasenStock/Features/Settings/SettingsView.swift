import SwiftUI
import LasenCore

/// Settings (SPEC §10.10).
struct SettingsView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(StockWriter.self) private var writer
    @Environment(SyncMonitor.self) private var sync
    @Environment(\.dismiss) private var dismiss
    @State private var confirmSignOut = false
    @State private var confirmShared = false
    @State private var sharedError: String?
    @State private var deleting = false

    private var isOwner: Bool { session.permissions.canEditRestaurantSettings }

    var body: some View {
        NavigationStack {
            List {
                if let member = session.member { profile(member) }
                if isOwner, let r = session.restaurant { restaurantSection(r) }
                if isOwner { SquareSettingsSection() }
                notificationsSection
                Section("Account") {
                    NavigationLink { MyPinView() } label: {
                        LabeledContent("My PIN", value: session.member?.pinSet == true ? "Set" : "Not set")
                    }
                    if session.sharedDevice == nil {
                        NavigationLink("Change password") { ChangePasswordView() }
                    }
                    Link(destination: AppInfo.privacyPolicyURL) {
                        HStack {
                            Text("Privacy policy").foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "arrow.up.right").foregroundStyle(Theme.muted)
                        }
                    }
                    Button(session.sharedDevice == nil ? "Sign out" : "Lock now", role: .destructive) {
                        if session.sharedDevice == nil { confirmSignOut = true } else { dismiss(); session.signOut() }
                    }
                            // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                            .confirmationDialog("Sign out?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                                Button("Sign out", role: .destructive) {
                                    dismiss()
                                    session.signOut()
                                }
                            } message: {
                                Text(sync.pending > 0
                                     ? "\(sync.pending) changes are still waiting to sync. Connect to the internet first, or they may be lost."
                                     : "You can sign in again with your email and password.")
                            }
                }
                if session.sharedDevice == nil {
                    Section {
                        Button("Delete my account", role: .destructive) { deleting = true }
                    }
                }
                #if DEBUG
                Section("Developer") {
                    NavigationLink("Design components") { ComponentGalleryView() }
                }
                #endif
                Section {
                } footer: {
                    Text("Stock Control \(AppInfo.version)").frame(maxWidth: .infinity)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .fullScreenCover(isPresented: $deleting) { DeleteAccountView() }
        }
    }

    private func profile(_ member: Member) -> some View {
        Section {
            HStack(spacing: 12) {
                Text(member.initial)
                    .font(.title3.bold())
                    .foregroundStyle(Theme.onApp)
                    .frame(width: 48, height: 48)
                    .background(Theme.app, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(member.name).font(.headline)
                    Text(member.email ?? "").font(.footnote).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text(member.role.label)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .foregroundStyle(Theme.app)
                    .background(Theme.appSoft, in: Capsule())
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func restaurantSection(_ r: Restaurant) -> some View {
        Section {
            NavigationLink { StaffAccountsView() } label: {
                LabeledContent("Staff accounts", value: "\(store.members.filter { $0.status != .removed }.count)")
            }
            DatePicker("Trading day starts at", selection: Binding(
                get: { Self.date(minutes: r.tradingCalendar.startMinutes) },
                set: { writer.updateRestaurant(["tradingDayStartMinutes": Self.minutes($0)]) }),
                displayedComponents: .hourAndMinute)
            Stepper(value: Binding(get: { r.priceAlertPct ?? 5 }, set: { writer.updateRestaurant(["priceAlertPct": $0]) }),
                    in: 1...50, step: 1) {
                LabeledContent("Price-change alert above", value: "\(Int(r.priceAlertPct ?? 5))%")
            }
            Stepper(value: Binding(get: { r.foodCostTargetPct ?? 31 }, set: { writer.updateRestaurant(["foodCostTargetPct": $0]) }),
                    in: 10...60, step: 1) {
                LabeledContent("Food cost target", value: "\(Int(r.foodCostTargetPct ?? 31))%")
            }
            Toggle("Shared device mode", isOn: Binding(get: { session.sharedDevice != nil }, set: { if $0 { confirmShared = true } }))
                .tint(Theme.ok)
                // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                .confirmationDialog("Turn on shared device mode?", isPresented: $confirmShared, titleVisibility: .visible) {
                    Button("Turn on and lock") {
                        Task {
                            do { try await session.enableSharedDevice() } catch { sharedError = (error as NSError).localizedDescription }
                        }
                    }
                } message: {
                    Text("This phone signs you out and locks. Staff unlock it with their 4-digit PIN. Cost and owner settings are never shown on it.")
                }
            if let sharedError { Text(sharedError).font(.footnote).foregroundStyle(Theme.bad) }
        } header: {
            Text("Restaurant")
        } footer: {
            Text("Shared device mode: staff unlock this phone with their 4-digit PIN. Locks after 3 minutes. A new trading day starts at the time above.")
        }
    }

    private var notificationsSection: some View {
        Section {
            toggle("Invoice ready to check", "invoiceReady")
            toggle("Order cut-off reminders", "orderCutoff")
            if session.member?.role == .owner {
                toggle("Prep issues", "prepIssue")
                toggle("Closing count missing", "missingClose")
            }
        } header: {
            Text("Notifications")
        }
    }

    private func toggle(_ title: String, _ key: String) -> some View {
        Toggle(title, isOn: Binding(get: { session.member?.wants(key) ?? true }, set: { session.setNotification(key, $0) }))
            .tint(Theme.ok)
    }

    static func date(minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    static func minutes(_ d: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 4) * 60 + (c.minute ?? 0)
    }
}

struct ChangePasswordView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var new = ""
    @State private var again = ""
    @State private var busy = false
    @State private var error: String?

    private var rules: (longEnough: Bool, match: Bool) { PasswordRules.problems(password: new, again: again) }

    var body: some View {
        Form {
            Section { SecureField("Current password", text: $current).textContentType(.password) }
            Section {
                SecureField("New password", text: $new).textContentType(.newPassword)
                SecureField("Type it again", text: $again).textContentType(.newPassword)
            } footer: {
                Label("At least 8 characters · Both match", systemImage: rules.longEnough && rules.match ? "checkmark" : "circle")
                    .foregroundStyle(rules.longEnough && rules.match ? Theme.ok : Theme.muted)
            }
            if let error { Section { Text(error).foregroundStyle(Theme.bad) } }
            Section {
                Button {
                    save()
                } label: {
                    if busy { ProgressView() } else { Text("Save new password") }
                }
                .disabled(busy || current.isEmpty || !rules.longEnough || !rules.match)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Change password")
    }

    private func save() {
        busy = true
        error = nil
        Task {
            do {
                try await session.changePassword(current: current, new: new)
                dismiss()
            } catch {
                self.error = SessionStore.message(for: error)
            }
            busy = false
        }
    }
}

/// Square connection (Owner only, SPEC §10.10). OAuth runs through the server; tokens never reach the phone.
struct SquareSettingsSection: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var busy = false
    @State private var message: String?
    @State private var locations: [(id: String, name: String, area: String)] = []
    @State private var confirmDisconnect = false

    var body: some View {
        let r = session.restaurant
        Section {
            if r?.squareConnected == true {
                LabeledContent("Status", value: r?.squareLastSyncAt.map { "Connected · last sync \(WhoWhen.when($0, now: .now))" } ?? "Connected")
                Menu {
                    ForEach(locations, id: \.id) { l in
                        Button("\(l.name) · \(l.area)") { Task { await setLocation(l) } }
                    }
                } label: {
                    LabeledContent("Location", value: r?.squareLocationName ?? "Choose…")
                }
                .task { await loadLocations() }
                Button("Sync now") { Task { await run { _ = try await Backend.call("squareSyncNow"); return "Synced." } } }
                    .disabled(busy || r?.squareLocationId == nil)
                Button("Disconnect", role: .destructive) { confirmDisconnect = true }
                // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                .confirmationDialog("Disconnect Square?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
                    Button("Disconnect", role: .destructive) { Task { await run { _ = try await Backend.call("squareDisconnect"); return "Disconnected." } } }
                } message: {
                    Text("Sales stop coming in. Past sales stay.")
                }
            } else {
                Text("Square not connected").foregroundStyle(Theme.muted)
                Button("Connect Square") {
                    Task {
                        await run {
                            let res = try await Backend.call("squareConnectUrl")
                            if let s = res["url"] as? String, let url = URL(string: s) { openURL(url) }
                            return nil
                        }
                    }
                }
                .disabled(busy)
            }
            if let message { Text(message).font(.footnote).foregroundStyle(Theme.muted) }
        } header: {
            Text("Square")
        } footer: {
            Text("Sales come in ex GST for food cost % and Expected vs actual. Only the LASEN location is used.")
        }
    }

    private func run(_ work: () async throws -> String?) async {
        busy = true
        defer { busy = false }
        do { message = try await work() } catch { message = (error as NSError).localizedDescription }
    }

    private func loadLocations() async {
        guard let res = try? await Backend.call("squareLocations"), let list = res["locations"] as? [[String: Any]] else { return }
        locations = list.compactMap { l in
            guard let id = l["id"] as? String, let name = l["name"] as? String else { return nil }
            return (id, name, l["address"] as? String ?? "")
        }
    }

    private func setLocation(_ l: (id: String, name: String, area: String)) async {
        await run { _ = try await Backend.call("squareSetLocation", ["locationId": l.id, "locationName": l.name]); return "Location set." }
    }
}
