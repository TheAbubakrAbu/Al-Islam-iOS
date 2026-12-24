import SwiftUI

// Simple Mode (Docs/Product/Simple Mode Guide.md, agreed with Abu 2026-10-10): one switch, `Settings.simpleMode`,
// that keeps every tab to its essentials. Each site reads the switch itself; this file holds the ⋯ More
// menu that leads every tab's toolbar, and the catalog below. The pure rules (`enum SimpleMode`: the
// tracker gate, the permission dialogs' snooze) live in SettingsAdhan.swift, which the widgets also
// compile.
//
// The More menu is NOT a Simple Mode control any more (Abu, 2026-10-11: "always have the top left
// button just be a more button that contains grid and everything else"). Every tab root (Adhan, Quran,
// Hadith, Islam, Settings) leads with the one ⋯ menu in BOTH modes; it holds the tab's grid or list
// switch and whatever else used to be a toolbar button (reading mode, the planner, the prayer layout,
// the calendars) plus the doors Simple Mode takes off the screen. The gear keeps its trailing slot
// everywhere. Simple Mode still decides what is on the SCREEN below the toolbar.
//
// The rules (the guide has the reasons):
// 1. Hiding never changes what the app does. Every setting a hidden control drives keeps applying.
// 2. A control stays visible while its value is off its default (the sort row, the riwayah picker,
//    the Legend while anything is coloured): a screen must never be left unexplained.
// 3. Anything hidden from a tab stays one tap away: the tab's More menu, or Settings. Dropped outright,
//    as details rather than features: random picks other than Random Surah, Compare Today, the At a
//    Glance figures, the +/- history expanders, section count pills, the mushaf footer's meters and
//    percentages, the Prophet quote card.
// 4. Never hidden: what the user made, how scripture is shown, search, play, the gear, the Settings
//    tab, the prayer bells, and anything opened by a deliberate tap (long-press menus, sheets).
//
// The catalog of trims, each with where its function lives while hidden, is `SimpleTrim` in
// SimpleTrims.swift (Docs/Product/Simple Mode v2 Design.md); the Simple Mode page in Settings lists it live.

#if os(iOS)

/// The ⋯ menu that leads every tab's toolbar, in both modes: the tab's grid or list switch and its
/// other former toolbar buttons, plus the doors Simple Mode takes off the screen (rule 3). The gear
/// never moves into it: it keeps its own trailing slot.
///
/// Its one shortcut is a HOLD (the tab's grid or list switch). Never a double tap: a double-tap shortcut
/// makes every single tap wait out the double-tap interval before the menu opens (`ShortcutMenu`), and
/// that wait is what read as lag on the Quran and Hadith tabs beside the Adhan tab's plain menu (Abu,
/// 2026-10-26: "why so laggy?").
struct TabMoreMenu<Items: View>: View {
    /// Observed for the tint. Not `@Environment(\.appearance)`: this view lives in a toolbar, the
    /// hoisted context where environment objects have failed to arrive in this app before.
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// Something the menu started is still working (the Quran tab building its pages for Read as
    /// Pages): the label spins, as the reading-mode button it stands in for did.
    private let isBusy: Bool
    private let items: Items
    private let doubleTap: MenuShortcut?
    private let hold: MenuShortcut?
    /// The button's color; nil is the accent.
    private let tint: Color?

    init(isBusy: Bool = false, tint: Color? = nil, doubleTap: MenuShortcut? = nil, hold: MenuShortcut? = nil,
         @ViewBuilder items: () -> Items) {
        self.isBusy = isBusy
        self.tint = tint
        self.doubleTap = doubleTap
        self.hold = hold
        self.items = items()
    }

    var body: some View {
        ShortcutMenu(doubleTap: doubleTap, hold: hold, shortcutLabelSize: 36) {
            items
        } label: {
            if isBusy {
                ProgressView()
            } else {
                Image(systemName: "ellipsis.circle")
            }
        }
        .accessibilityLabel("More")
        .accessibilityIdentifier("tabMoreMenu")
        .tint(tint ?? settings.accentColor.accent1)
    }
}

/// One item of a More menu: a plain `Label`, so the menu item's title is what VoiceOver reads.
///
/// Two traps, both met on 2026-10-10. A `square.grid.2x2.fill` icon made the item read as its
/// symbol's name ("Large Grid") instead of "Topics", so no item here uses that symbol. And hiding the
/// icon from accessibility (with an explicit label on the button) emptied EVERY item's label in the
/// system menu, so neither is done.
struct TabMoreMenuItem: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
    }
}

/// One door of a tab, drawn as a capsule under the tab's summary (`TabDoorCapsules`).
struct TabDoorCapsule: Identifiable {
    let title: String
    let systemImage: String
    /// The symbol's color; nil is the accent.
    var tint: Color?
    /// Why the door leads nowhere now ("Already open"): the capsule is greyed and VoiceOver says it.
    var closed: String?
    let action: () -> Void

    var id: String { title }

    init(_ title: String, systemImage: String, tint: Color? = nil, closed: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.closed = closed
        self.action = action
    }
}

/// A tab's doors as a row of capsules (Abu, 2026-11-24: "Instead of hiding explore and history in top
/// left put it in summary underneath the bottom as a bunch of capsule buttons. Do that for all tabs so
/// the top left ellipses has as little options as possible"). The ⋯ menu keeps how the tab is shown
/// (sort, grid) and the tutorial. Every tab builds its row through `TabCapsuleRow` (TabAbout.swift),
/// which puts the tab's Tutorial and About first.
///
/// ONE line that scrolls sideways, on every tab and at every text size (Abu, 2026-12-01: "make it where
/// everywhere its all one row horizotnal scroll tutorial and about come first"). Before that the row
/// was centered and drawn in the first of four forms that fit (as drawn, closer, names only, then the
/// scroll), with the Tutorial and About on a second line, so how a tab's row looked depended on how
/// many doors it had and how wide the phone was. Now every capsule keeps its symbol and its full
/// spacing, the line starts at the summary tiles' leading edge, and a row too long for the card slides
/// out under its rim, which says there is more. A row that fits does not bounce.
///
/// `underTiles`: the row closes a summary whose tiles sit right above it, so it sits closer than the
/// List's default (Abu: "less vertical padding by a little"). He first asked for the separator above it
/// hidden, then, seeing it gone: "maybe there should be a line divider... hmmm", and after a side-by-side
/// of the two (2026-11-24): "lets do divider". So the line stays, with the tighter spacing on both sides
/// of it. A row standing alone keeps the List's own spacing.
///
/// Every capsule is a Button that raises its tab's door through the tab's own guard: never a
/// NavigationLink, since every link in one List row fires on any tap in that row (`one-link-per-list-row`).
struct TabDoorCapsules: View {
    let doors: [TabDoorCapsule]
    var underTiles: Bool = false

    /// The List's own leading and trailing row inset here (measured: 16 pt from the card's edge to a
    /// summary tile's), restated because `listRowInsets` sets all four sides at once.
    private static let sideInset: CGFloat = 16

    var body: some View {
        // A real container round the scroll and its availability check, so the row stays one view
        // (`OneRow`).
        OneRow {
            // A row that fits the card sits centered in it; only a row too long for the card scrolls
            // and starts at the leading inset (Abu, 2026-12-02: "if its not long enough just make a
            // centered hstack don't make it left leaning unless it's long enough to be a scrollview").
            ViewThatFits(in: .horizontal) {
                capsules
                    .frame(maxWidth: .infinity)
                // The scroll reaches the card's edges, so a capsule slides out under the card's rim
                // rather than being cut short of it; the first one still starts at the row's inset.
                ScrollView(.horizontal, showsIndicators: false) {
                    capsules
                        .padding(.horizontal, Self.sideInset)
                }
                .padding(.horizontal, -Self.sideInset)
                .modifier(BouncesOnlyWhenWider())
                #if DEBUG
                .modifier(DebugStartsAtTheEnd())
                #endif
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(UnderTilesRow(isOn: underTiles, sideInset: Self.sideInset))
    }

    private var capsules: some View {
        HStack(spacing: 7) {
            ForEach(doors) { door in TabDoorCapsuleButton(door: door) }
        }
    }
}

#if DEBUG
/// `-capsulesScrollEnd`: every capsule row opens scrolled to its far end, so the doors past the edge
/// (a tab's related resources) can be screenshotted without a swipe. iOS 17 and later.
private struct DebugStartsAtTheEnd: ViewModifier {
    private static let isOn = ProcessInfo.processInfo.arguments.contains("-capsulesScrollEnd")

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *), Self.isOn {
            content.defaultScrollAnchor(.trailing)
        } else {
            content
        }
    }
}
#endif

/// A row that fits its card stays put under a sideways drag (iOS 16.4 and later; the siblings' iOS 15
/// floor bounces).
private struct BouncesOnlyWhenWider: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        } else {
            content
        }
    }
}

/// The row's cell settings while it closes a summary: less air above and below than the List's default,
/// the separator above it kept, the space on its two sides about even (about 18 pt from the tiles' row
/// above it to the line, 12 from the line to the capsules). A ViewModifier with no branch, so the row
/// stays one view.
private struct UnderTilesRow: ViewModifier {
    let isOn: Bool
    let sideInset: CGFloat

    func body(content: Content) -> some View {
        content
            .listRowInsets(isOn ? EdgeInsets(top: 12, leading: sideInset, bottom: 12, trailing: sideInset) : nil)
    }
}

/// One capsule: the accent symbol and the name on the summary tiles' own surface.
private struct TabDoorCapsuleButton: View {
    @Environment(\.appearance) private var appearance
    let door: TabDoorCapsule

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            door.action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: door.systemImage)
                    .foregroundStyle(door.tint ?? appearance.accent)
                Text(door.title)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .font(.footnote.weight(.semibold))
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .contentSurface(clear: true)
            .contentShape(Capsule())
            // Named by what it says; the symbol is decoration. On the LABEL, as `DailyHubDoorLabel`
            // does: on the Button these made a second element round it, so VoiceOver (and the UI
            // tests) found two buttons for each capsule.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(door.title))
        }
        .buttonStyle(.plain)
        .pointerHighlight(Capsule())
        .disabled(door.closed != nil)
        .opacity(door.closed == nil ? 1 : 0.55)
        .accessibilityHint(door.closed ?? "")
    }
}

#endif
