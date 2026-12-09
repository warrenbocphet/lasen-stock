import Foundation
import Testing
@testable import LasenCore

private func m(_ id: String, _ role: Role = .staff, _ status: MemberStatus = .active) -> MemberSummary {
    MemberSummary(id: id, name: id.capitalized, role: role, status: status)
}

@Suite("Staff account guardrails (spec §4)")
struct StaffGuardTests {
    let team = [m("mai", .owner), m("linh"), m("khoa", .staff, .invited), m("hung", .staff, .removed)]

    @Test func cannotRemoveYourself() {
        #expect(StaffGuard.removeBlocked(target: m("mai", .owner), me: "mai", members: team) != nil)
    }

    @Test func ownerCanRemoveStaff() {
        #expect(StaffGuard.removeBlocked(target: m("linh"), me: "mai", members: team) == nil)
    }

    @Test func lastOwnerCannotBeRemoved() {
        let two = team + [m("an", .owner)]
        #expect(StaffGuard.removeBlocked(target: m("mai", .owner), me: "an", members: team + [m("an", .owner, .invited)]) != nil)
        #expect(StaffGuard.removeBlocked(target: m("mai", .owner), me: "an", members: two) == nil)
    }

    @Test func lastOwnerCannotBecomeStaff() {
        #expect(StaffGuard.roleChangeBlocked(target: m("mai", .owner), to: .staff, members: team) != nil)
        #expect(StaffGuard.roleChangeBlocked(target: m("mai", .owner), to: .staff, members: team + [m("an", .owner)]) == nil)
        #expect(StaffGuard.roleChangeBlocked(target: m("linh"), to: .owner, members: team) == nil)
    }

    @Test func lastOwnerCannotDeleteTheirAccount() {
        #expect(StaffGuard.deleteBlocked(me: m("mai", .owner), members: team) == "You are the only Owner. Make someone else an Owner first.")
        #expect(StaffGuard.deleteBlocked(me: m("linh"), members: team) == nil)
        #expect(StaffGuard.deleteBlocked(me: m("mai", .owner), members: team + [m("an", .owner)]) == nil)
    }

    @Test func ownersFirstThenActiveInvitedRemoved() {
        let sorted = StaffGuard.sorted([m("hung", .staff, .removed), m("khoa", .staff, .invited), m("linh"), m("mai", .owner), m("an")])
        #expect(sorted.map(\.id) == ["mai", "an", "linh", "khoa", "hung"])
    }
}

@Suite("Emails and PINs")
struct EmailPinTests {
    @Test func emails() {
        #expect(EmailAddress.isValid("quang.v@gmail.com"))
        #expect(EmailAddress.isValid(" linh@lasen.com.au "))
        #expect(!EmailAddress.isValid("linh@lasen"))
        #expect(!EmailAddress.isValid("linh lasen@x.com"))
        #expect(!EmailAddress.isValid("@x.com"))
        #expect(!EmailAddress.isValid("a@b@c.com"))
    }

    @Test func pins() {
        #expect(PinRules.problem("2580") == nil)
        #expect(PinRules.problem("0917") == nil)
        #expect(PinRules.problem("123") == .notFourDigits)
        #expect(PinRules.problem("12a4") == .notFourDigits)
        #expect(PinRules.problem("12345") == .notFourDigits)
        #expect(PinRules.problem("1111") == .tooSimple)
        #expect(PinRules.problem("1234") == .tooSimple)
        #expect(PinRules.problem("9876") == .tooSimple)
    }

    @Test func autoLock() {
        let t0 = Date(timeIntervalSince1970: 0)
        #expect(AutoLock.remaining(lastActivity: t0, now: t0.addingTimeInterval(19)) == 161)
        #expect(AutoLock.remaining(lastActivity: t0, now: t0.addingTimeInterval(500)) == 0)
        #expect(AutoLock.label(161) == "2:41")
        #expect(AutoLock.label(0.2) == "0:01")
    }
}
