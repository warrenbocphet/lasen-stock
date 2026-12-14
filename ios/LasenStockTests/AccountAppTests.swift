import Foundation
import Testing
import FirebaseFunctions
import LasenCore
@testable import LasenStock

@Suite("Member records")
struct MemberRecordTests {
    @Test func deletedAccountStillLoadsAsFormerStaff() throws {
        // deleteMyAccount removes the email; counts still point at this uid.
        let m = try Fixture.decode(Member.self, ["name": "Former staff", "role": "staff", "status": "removed", "deletedAt": Date()], id: "old")
        #expect(m.email == nil)
        #expect(m.deletedAt != nil)
        #expect(m.summary == MemberSummary(id: "old", name: "Former staff", role: .staff, status: .removed))
    }

    @Test func notificationSettingsDefaultOn() throws {
        let m = try Fixture.decode(Member.self, ["name": "Linh", "email": "l@x.au", "role": "staff", "status": "active",
                                                 "notificationPrefs": ["orderCutoff": false], "pinSet": true])
        #expect(!m.wants("orderCutoff"))
        #expect(m.wants("invoiceReady"))
        #expect(m.pinSet == true)
    }

    @MainActor
    @Test func storeKeepsFormerStaffForNames() {
        let store = RestaurantStore(restaurantId: "t")
        store.receive(members: [Member(id: "old", name: "Former staff", email: nil, role: .staff, status: .removed)])
        #expect(store.member("old")?.name == "Former staff")
    }
}

@Suite("Shared device storage", .serialized)
struct SharedDeviceTests {
    @Test func savedInTheKeychainAndCleared() {
        let before = SharedDevice.current
        defer { if let before { SharedDevice.save(before) } else { SharedDevice.clear() } }
        let d = SharedDevice(restaurantId: "demo", deviceId: "dev1", deviceSecret: "s3cret", name: "Kitchen phone")
        SharedDevice.save(d)
        #expect(SharedDevice.current == d)
        SharedDevice.save(SharedDevice(restaurantId: "demo", deviceId: "dev2", deviceSecret: "x", name: "Kitchen iPad"))
        #expect(SharedDevice.current?.deviceId == "dev2")     // replaced, not duplicated
        SharedDevice.clear()
        #expect(SharedDevice.current == nil)
    }
}

@MainActor
@Suite("Settings helpers")
struct SettingsHelperTests {
    @Test func tradingDayTimeRoundTrip() {
        #expect(SettingsView.minutes(SettingsView.date(minutes: 240)) == 240)
        #expect(SettingsView.minutes(SettingsView.date(minutes: 330)) == 330)
    }
}

@Suite("Account emails (sent by the server)")
struct AccountEmailTests {
    @Test func inviteMessageSaysWhetherTheEmailWent() {
        #expect(AddStaffView.inviteResult(email: "linh@x.com", emailSent: true) == "Invite sent to linh@x.com")
        #expect(AddStaffView.inviteResult(email: "linh@x.com", emailSent: false)
                == "linh@x.com was added, but the email didn’t send. Open their name and tap Resend invite.")
    }

    @Test func forgotPasswordErrors() {
        let bad = NSError(domain: FunctionsErrorDomain, code: FunctionsErrorCode.invalidArgument.rawValue)
        #expect(SessionStore.resetNotice(for: bad) == .invalidEmail)
        let offline = NSError(domain: FunctionsErrorDomain, code: FunctionsErrorCode.unavailable.rawValue)
        #expect(SessionStore.resetNotice(for: offline) == .sendFailed)
        #expect(SessionStore.resetNotice(for: NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)) == .sendFailed)
    }
}
