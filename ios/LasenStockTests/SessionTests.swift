import Foundation
import Testing
import LasenCore
@testable import LasenStock

private func authError(_ code: Int) -> NSError {
    NSError(domain: "FIRAuthErrorDomain", code: code)
}

@Suite("Sign-in messages (spec §10.1)")
struct SignInMessageTests {
    typealias Codes = SessionStore.AuthCodes

    @Test func wrongPasswordAndUnknownEmailLookTheSame() {
        // Never reveal whether an email has an account.
        #expect(SessionStore.notice(for: authError(Codes.wrongPassword)) == .wrongPassword)
        #expect(SessionStore.notice(for: authError(Codes.invalidCredential)) == .wrongPassword)
        #expect(SessionStore.notice(for: authError(Codes.userNotFound)) == .wrongPassword)
        #expect(SessionStore.notice(for: authError(Codes.invalidEmail)) == .wrongPassword)
    }

    @Test func noConnection() {
        #expect(SessionStore.notice(for: authError(Codes.networkError)) == .noConnection)
        #expect(Notice.noConnection.text.contains("needs a connection the first time"))
    }

    @Test func removedAccount() {
        #expect(SessionStore.notice(for: authError(Codes.userDisabled)) == .disabled)
        #expect(Notice.disabled.text == "This account can’t open the app any more. Ask the owner if this is a mistake.")
    }

    @Test func tooManyTries() {
        #expect(SessionStore.notice(for: authError(Codes.tooManyRequests)) == .tooManyTries)
    }

    @Test func unexpectedErrorsStillGiveAClearMessage() {
        #expect(SessionStore.notice(for: NSError(domain: "other", code: 1)) == .wrongPassword)
        #expect(SessionStore.message(for: NSError(domain: "other", code: 1)) == "Something went wrong. Try again.")
    }

    @Test func passwordScreenMessages() {
        #expect(SessionStore.message(for: authError(Codes.wrongPassword)) == "Your current password is wrong.")
        #expect(SessionStore.message(for: authError(Codes.expiredActionCode)).contains("expired"))
        #expect(SessionStore.message(for: authError(Codes.invalidActionCode)).contains("send a new invite"))
        #expect(SessionStore.message(for: authError(Codes.weakPassword)) == "Choose a longer password.")
    }

    @Test func resetSentNamesTheEmail() {
        #expect(Notice.resetSent("linh@lasen.com.au").text == "We sent a reset link to linh@lasen.com.au.")
        #expect(Notice.resetSent("x").tone == .good)
    }
}

@MainActor
@Suite("Invite links")
struct InviteLinkTests {
    let session = SessionStore(sync: SyncMonitor(defaults: Fixture.freshDefaults()))

    @Test func appSchemeLink() {
        session.handle(url: URL(string: "lasenstock://set-password?oobCode=ABC123")!)
        #expect(session.pendingPasswordCode == "ABC123")
    }

    @Test func firebaseActionLink() {
        session.handle(url: URL(string: "https://demo-lasen.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=XYZ&apiKey=k")!)
        #expect(session.pendingPasswordCode == "XYZ")
    }

    @Test func liveProjectLinkOpensSetPassword() {
        // The link in Firebase's email, opened as a universal link on the iPhone.
        session.handle(url: URL(string: "https://lasen-superapp.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=LIVE1&apiKey=k&lang=en")!)
        #expect(session.pendingPasswordCode == "LIVE1")
    }

    @Test func otherFirebaseActionsAreIgnored() {
        // Email-verify or email-change codes must never reach the "Set your password" screen.
        session.handle(url: URL(string: "https://lasen-superapp.firebaseapp.com/__/auth/action?mode=verifyEmail&oobCode=V1&apiKey=k")!)
        #expect(session.pendingPasswordCode == nil)
        session.handle(url: URL(string: "https://lasen-superapp.firebaseapp.com/__/auth/action?mode=recoverEmail&oobCode=R1&apiKey=k")!)
        #expect(session.pendingPasswordCode == nil)
    }

    @Test func linksWithoutACodeAreIgnored() {
        session.handle(url: URL(string: "lasenstock://set-password")!)
        #expect(session.pendingPasswordCode == nil)
        session.handle(url: URL(string: "lasenstock://somewhere?other=1")!)
        #expect(session.pendingPasswordCode == nil)
    }

    @Test func newSessionStartsSignedOutStateUnknown() {
        #expect(session.phase == .starting)
        #expect(session.permissions == Permissions(role: .staff))   // least access until loaded
        #expect(session.store == nil)
    }
}

@MainActor
@Suite("Section memory (spec §10)")
struct AppRouterTests {
    @Test func defaultsToBOH() {
        #expect(AppRouter(uid: "u1", defaults: Fixture.freshDefaults()).section == .boh)
    }

    @Test func remembersLastSectionPerPerson() {
        let defaults = Fixture.freshDefaults()
        let linh = AppRouter(uid: "linh", defaults: defaults)
        linh.section = .foh
        #expect(AppRouter(uid: "linh", defaults: defaults).section == .foh)
        #expect(AppRouter(uid: "minh", defaults: defaults).section == .boh)
    }

    @Test func settingsClosedAtStart() {
        #expect(!AppRouter(uid: "u", defaults: Fixture.freshDefaults()).showSettings)
    }
}
