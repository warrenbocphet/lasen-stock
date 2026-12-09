import SwiftUI
import LasenCore

// Shared components from SPEC §11 "Components to build once and reuse".
// Count-specific ones (CountRow, KeypadSheet, CountCheckBanner) come with milestone 3.

/// FOH / BOH: two large buttons. The selected one uses the section colour, always with the word.
struct SectionSwitch: View {
    @Binding var selection: StockSection
    /// Optional item counts, e.g. "FOH · 40" on the Items screen.
    var counts: [StockSection: Int]? = nil

    var body: some View {
        HStack(spacing: 8) {
            ForEach(StockSection.allCases) { s in
                let on = s == selection
                Button {
                    selection = s
                } label: {
                    VStack(spacing: 1) {
                        Text(counts?[s].map { "\(s.code) · \($0)" } ?? s.code)
                            .font(.system(size: 16, weight: .bold))
                            .tracking(0.6)
                            .monospacedDigit()
                        Text(s.subtitle)
                            .font(.caption)
                            .opacity(0.9)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(on ? Theme.onApp : Theme.ink)
                    .background(on ? Theme.section(s) : Theme.surface,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(on ? Theme.section(s) : Theme.line, lineWidth: 1.5))
                    .contentShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityLabel("\(s.code), \(s.subtitle)")
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// − [value] + stepper. − is soft blue, + is solid blue, 44 × 44 each.
/// Tapping the value opens the keypad (milestone 3).
struct QuantityStepper: View {
    let value: Qty?
    let expected: Qty?
    let unit: String
    /// Pre-filled values (opening) show a dashed box and a muted number.
    var prefilled = false
    let onChange: (Qty) -> Void
    var onTapValue: () -> Void = {}

    var body: some View {
        HStack(spacing: 4) {
            stepButton(up: false)
            Button(action: onTapValue) {
                VStack(spacing: 2) {
                    Text(value?.formatted() ?? "–")
                        .font(.system(size: 18, weight: .bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(prefilled ? Theme.muted : Theme.ink)
                    Text(unit)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                .frame(width: 58, height: 44)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous)
                    .strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: prefilled ? [4, 3] : [])))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Type amount")
            .accessibilityValue(value.map { "\($0.formatted()) \(unit)" } ?? "Not counted")
            stepButton(up: true)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: value)
    }

    private func stepButton(up: Bool) -> some View {
        Button {
            onChange(StepRule.next(current: value, expected: expected, unit: unit, up: up))
        } label: {
            Image(systemName: up ? "plus" : "minus")
                .font(.system(size: 18, weight: .bold))
                .frame(width: 44, height: 44)
                .foregroundStyle(up ? Theme.onApp : Theme.app)
                .background(up ? Theme.app : Theme.appSoft,
                            in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(up ? "More" : "Less")
    }
}

/// Small coloured pill: Reading…, Ready to check, Confirmed, Saved only, Couldn't read, NEW, DEMO.
struct StatusBadge: View {
    enum Kind {
        case reading, readyToCheck, confirmed, savedOnly, couldntRead, new, low

        var text: String {
            switch self {
            case .reading: "Reading…"
            case .readyToCheck: "Ready to check"
            case .confirmed: "Confirmed"
            case .savedOnly: "Saved only"
            case .couldntRead: "Couldn't read"
            case .new: "NEW"
            case .low: "Low ✓"
            }
        }

        var colors: (fg: Color, bg: Color) {
            switch self {
            case .reading: (Theme.muted, Theme.fill)
            case .readyToCheck: (Theme.onApp, Theme.app)
            case .confirmed: (Theme.ok, Theme.okSoft)
            case .savedOnly: (Theme.muted, Theme.fill)
            case .couldntRead, .low: (Theme.bad, Theme.badSoft)
            case .new: (Theme.app, Theme.appSoft)
            }
        }
    }

    let kind: Kind

    var body: some View {
        Text(kind.text)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(kind.colors.fg)
            .background(kind.colors.bg, in: Capsule())
    }
}

/// "Linh · 2 min ago". Refreshes itself every 30 seconds.
struct WhoWhenLabel: View {
    let name: String
    let date: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Text(WhoWhen.label(name: name, date: date, now: context.date))
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
    }
}

/// Calm sync line, grey with a small cloud icon. Never red, never a pop-up (spec §7).
struct SyncStatusView: View {
    @Environment(SyncMonitor.self) private var sync

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14))
            if let error = sync.saveError {
                Text(error).lineLimit(1)
                Button("Retry") { sync.retry() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.app)
            } else {
                Text(sync.text).lineLimit(1)
            }
        }
        .font(.footnote)
        .foregroundStyle(Theme.muted)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        if sync.saveError != nil { return "exclamationmark.icloud" }
        if !sync.isOnline { return "icloud.slash" }
        return sync.pending == 0 ? "checkmark.icloud" : "arrow.triangle.2.circlepath.icloud"
    }
}

/// Small uppercase category label with a section-colour dot.
struct CategoryHeader: View {
    let name: String
    let section: StockSection
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Theme.section(section)).frame(width: 8, height: 8)
            Text(name)
                .textCase(.uppercase)
                .tracking(0.4)
            Spacer()
            if let trailing { Text(trailing).monospacedDigit() }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 4)
        .padding(.bottom, 6)
    }
}

/// "BOH · Counted 4 / 12" with a progress bar.
struct ProgressHeader: View {
    let section: StockSection
    let label: String
    let done: Int
    let total: Int
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(Text(section.code).bold().foregroundStyle(Theme.section(section))) · \(label) \(Text("\(done)").bold()) / \(total)")
                    .monospacedDigit()
                Spacer()
                if let note { Text(note).foregroundStyle(Theme.muted) }
            }
            .font(.subheadline)
            GeometryReader { geo in
                Capsule().fill(Theme.fill)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Theme.section(section))
                            .frame(width: total == 0 ? 0 : geo.size.width * CGFloat(done) / CGFloat(total))
                    }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Search field on every list screen. Also matches "Also called" names.
struct SearchField: View {
    @Binding var text: String
    var prompt = "Search (also 'ớt', 'hành'…)"

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
            TextField(prompt, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .foregroundStyle(Theme.ink)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 40)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
    }
}

/// 40 pt thumbnail: the item photo, or its first letter on a tinted square.
struct ItemThumb: View {
    let name: String
    let section: StockSection
    var size: CGFloat = 40

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(Theme.section(section))
            .frame(width: size, height: size)
            .background(Theme.sectionSoft(section), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A short sentence and one button to the place that fixes it (spec §13).
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var buttonTitle: String? = nil
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 34))
                .foregroundStyle(Theme.muted)
            Text(title).font(.headline).foregroundStyle(Theme.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            if let buttonTitle {
                Button(buttonTitle, action: action)
                    .buttonStyle(.mainSecondary)
                    .padding(.top, 6)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

/// Calm message box (sign-in errors, notes).
struct MessageBox: View {
    let notice: Notice

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: notice.tone == .good ? "checkmark" : "exclamationmark.triangle")
                .foregroundStyle(iconColor)
            Text(notice.text)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var background: Color {
        switch notice.tone {
        case .bad: Theme.badSoft
        case .good: Theme.okSoft
        case .neutral: Theme.fill
        }
    }

    private var iconColor: Color {
        switch notice.tone {
        case .bad: Theme.bad
        case .good: Theme.ok
        case .neutral: Theme.muted
        }
    }
}

/// Purple pill shown at the top of every screen in the demo restaurant.
struct DemoMarker: View {
    var body: some View {
        Text("DEMO RESTAURANT · NOT REAL DATA")
            .font(.system(size: 12.5, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Theme.demo, in: Capsule())
            .accessibilityLabel("Demo restaurant. Not real data.")
    }
}

/// Grey placeholder rows while the first sync runs (spec §13: skeletons, not a spinner).
struct SkeletonRows: View {
    var count = 6

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 10).fill(Theme.fill).frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 4).fill(Theme.fill).frame(width: 140, height: 12)
                        RoundedRectangle(cornerRadius: 4).fill(Theme.fill).frame(width: 90, height: 10)
                    }
                    Spacer()
                }
                .padding(12)
                .overlay(alignment: .top) { if i > 0 { Rectangle().fill(Theme.line).frame(height: 1) } }
            }
        }
        .card()
        .redacted(reason: .placeholder)
        .accessibilityLabel("Loading")
    }
}

/// Top of every main screen: sync status left, person button right, then the large title.
struct MainScreenHeader<Accessory: View>: View {
    @Environment(SessionStore.self) private var session
    let title: String
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if session.restaurant?.demo == true {
                DemoMarker().frame(maxWidth: .infinity)
            }
            if session.sharedDevice != nil {
                SharedDeviceBar().padding(.horizontal, -Theme.margin)
            }
            HStack {
                SyncStatusView()
                Spacer()
                PersonButton()
            }
            // Large text: the accessory moves under the title instead of being cut off.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .lastTextBaseline) {
                    titleText
                    Spacer()
                    accessory().fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    titleText
                    accessory()
                }
            }
        }
    }
}

extension MainScreenHeader {
    fileprivate var titleText: some View {
        Text(title)
            .font(.largeTitle.bold())
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
            .fixedSize()
    }
}

extension MainScreenHeader where Accessory == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}
