#if os(iOS)
import SwiftUI
import UIKit

/// The app's search field: the SYSTEM search field, just shorter (user rule: "keep it the exact same
/// as it was before, just smaller in height"). `UISearchTextField` is the very view UISearchBar draws
/// its field with - same background, magnifier, placeholder, clear button, fonts - but as a plain
/// UITextField subclass it can be laid out at ANY height, while UISearchBar proper refuses anything
/// under ~48pt (it keeps painting a 48pt field inside the smaller slot). So this hosts the field
/// directly at 50pt (settled after rounds at 38, 42, and 46 - Abu's final pick)
/// and adds the Cancel button UISearchBar used to own.
///
/// Same API as ever: a text binding, a focus-request token, a placeholder, the search-key callback,
/// and focus-change notifications.
struct SearchBar: View {
    @Binding var text: String

    /// Bump this to put the keyboard in the search bar. A token rather than a `Bool` so the same request can be
    /// made twice in a row (search, dismiss the keyboard, search again) and still be seen as a new one.
    var focusRequestID: Int = 0
    /// Field placeholder. Screens that search one specific thing say so ("Search tafsir"),
    /// which is what the `.searchable` prompts used to carry.
    var placeholder: String = String(localized: "Search")
    var onSearchButtonClicked: (() -> Void)?
    var onFocusChanged: ((Bool) -> Void)?
    /// The words the list on the page is answering, for a page that answers a beat after they are typed;
    /// nil: the words in the field. The list goes back to its top when they change (`SearchedList`).
    var answeredText: String?
    /// Only what a field at rest looks like, for a button that opens the real one somewhere else (the mushaf
    /// reader's search): no typing, no keyboard focus, and nothing for VoiceOver to land on.
    var isPicture = false
    /// The round ✕ stays once the keyboard is gone, for a field a search button opened and only it can close.
    var keepsCancel = false
    /// What the round ✕ does besides emptying the field.
    var onCancel: (() -> Void)?
    /// False: the ✕ leaves the words in the field and the keyboard to `onCancel`, for a bar that fades away as it
    /// stands and is emptied once it is gone.
    var clearsOnCancel = true
    /// Between the field and its ✕: the mushaf find's count and arrows.
    var accessory: AnyView?
    /// The UI tests' name for the field.
    var fieldID: String?

    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var isEditing = false
    /// Bumped by Cancel: the field clears and resigns on the next update (the representable can't be
    /// reached imperatively from here).
    @State private var cancelToken = 0

    init(
        text: Binding<String>,
        focusRequestID: Int = 0,
        placeholder: String = String(localized: "Search"),
        answeredText: String? = nil,
        isPicture: Bool = false,
        keepsCancel: Bool = false,
        accessory: AnyView? = nil,
        fieldID: String? = nil,
        clearsOnCancel: Bool = true,
        onCancel: (() -> Void)? = nil,
        onSearchButtonClicked: (() -> Void)? = nil,
        onFocusChanged: ((Bool) -> Void)? = nil
    ) {
        // What is typed lands plainly, whatever animation the caller's binding carries. A letter swaps most
        // of a list's rows, and with `$searchText.animation(.easeInOut)` the old rows faded out and the new
        // ones in over the same quarter second: two lists on top of each other, the bare background
        // between them, and the next letter starting it all again halfway through (Abu, 2026-12-21: "when
        // I search something it turns black for a second"). Here, so every search field has the one rule.
        _text = text.transaction(Transaction())
        self.focusRequestID = focusRequestID
        self.placeholder = placeholder
        self.answeredText = answeredText
        self.isPicture = isPicture
        self.keepsCancel = keepsCancel
        self.accessory = accessory
        self.fieldID = fieldID
        self.clearsOnCancel = clearsOnCancel
        self.onCancel = onCancel
        self.onSearchButtonClicked = onSearchButtonClicked
        self.onFocusChanged = onFocusChanged
    }

    var body: some View {
        HStack(spacing: 8) {
            SystemSearchField(
                text: $text,
                focusRequestID: focusRequestID,
                cancelToken: cancelToken,
                placeholder: placeholder,
                answeredText: answeredText ?? text,
                isPicture: isPicture,
                fieldID: fieldID,
                onSearchButtonClicked: onSearchButtonClicked,
                onFocusChanged: { focused in
                    withAnimation(.easeInOut(duration: 0.2)) { isEditing = focused }
                    onFocusChanged?(focused)
                }
            )
            .frame(height: 50)

            if let accessory {
                accessory
                    .transition(.opacity)
            }

            if isEditing || keepsCancel {
                // The app's circle-glass ✕, not a text "Cancel" (user rule: the word read as dated
                // next to the new field) - sized to the field so the pair reads as one bar.
                Button {
                    settings.hapticFeedback()
                    if clearsOnCancel {
                        text = ""
                        cancelToken += 1
                    }
                    onCancel?()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .frame(width: 50, height: 50)
                        .contentShape(Circle())
                        // System glass whenever the OS has it, like the field it pairs with: the
                        // search bar stays Liquid Glass under the Classic Look.
                        .conditionalGlassEffect(circle: true, systemGlass: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel search")
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isEditing)
    }
}

/// `UISearchTextField`, with a trailing gap wide enough for right-to-left text.
///
/// MEASURED, not guessed: in a 296pt-wide field the stock `textRect` returns x=37.67 w=251.33, so
/// the leading side gets 37.7pt (the magnifier and its spacing) and the trailing side gets 7pt.
/// That asymmetry is invisible for Latin text, which is leading-aligned - all the spare room piles
/// up on the trailing side where nothing is drawn. Arabic aligns to the TRAILING edge, so an
/// unfocused Arabic query sat 7pt from a 14pt-radius rounded corner and read as though the word had
/// been cut off (Abu's report: "looks chopped when the searchbar is not selected and there is
/// arabic"). Focused it looked right, because the clear button pushes the text further in.
///
/// So: widen the resting gap. `textRect` is the unfocused geometry, so the editing layout - which
/// was never the problem - is left exactly as it was.
private final class PaddedSearchTextField: UISearchTextField {
    /// 7pt + 10 = 17pt. Not the full 37.7pt of the leading side: with no button drawn there, that
    /// much empty room reads as a hole rather than as padding.
    private static let extraTrailingGap: CGFloat = 10

    override func textRect(forBounds bounds: CGRect) -> CGRect {
        let rect = super.textRect(forBounds: bounds)
        // With text in it the resting field shows its clear button (`clearButtonMode = .always`), and
        // `super` has already kept the text clear of that; the extra gap is for the empty field.
        guard (text ?? "").isEmpty else { return rect }
        // Trailing, not "right": mirrored for a right-to-left INTERFACE, which is a different thing
        // from right-to-left text inside a left-to-right interface.
        let isRTL = effectiveUserInterfaceLayoutDirection == .rightToLeft
        return rect.inset(by: UIEdgeInsets(top: 0,
                                           left: isRTL ? Self.extraTrailingGap : 0,
                                           bottom: 0,
                                           right: isRTL ? 0 : Self.extraTrailingGap))
    }
}

/// The UIKit half: `UISearchTextField` with the old UISearchBar wrapper's text-sync guards intact.
private struct SystemSearchField: UIViewRepresentable {
    #if DEBUG
    /// "-searchPasteProbe": headless reproduction of paste-into-search (crash report 2026-08-18) -
    /// the simulator has no tap/key injection, and only the REAL `paste(_:)` path exercises the
    /// keyboard's inline-candidate machinery. The first field mounted claims the probe; seed the sim
    /// pasteboard with `simctl pbcopy` before launching.
    nonisolated(unsafe) private static var didSchedulePasteProbe = false
    #endif
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    var focusRequestID: Int
    var cancelToken: Int
    var placeholder: String
    var answeredText: String
    var isPicture: Bool
    var fieldID: String?
    var onSearchButtonClicked: (() -> Void)?
    var onFocusChanged: ((Bool) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onSearchButtonClicked: onSearchButtonClicked, onFocusChanged: onFocusChanged)
    }

    func makeUIView(context: Context) -> UISearchTextField {
        let field = PaddedSearchTextField()
        field.placeholder = placeholder
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        if #available(iOS 17.0, *) {
            // A search field must not run the keyboard's inline predictions (UISearchBar's own field
            // never did): pasting Quranic Arabic - dagger alif, Uthmani sukoon - into this bare field
            // trapped inside UIKit's UIKeyboardInlineCandidateStorage on iOS 26 (EXC_BREAKPOINT,
            // 2026-08-18 report). Off = that machinery never engages.
            field.inlinePredictionType = .no
        }
        field.accessibilityIdentifier = fieldID
        field.returnKeyType = .search
        // At rest too, not only while editing: the small ✕ that empties the field stays once the
        // keyboard is gone, so a finished query can be cleared without tapping back into the field
        // first (Abu, 2026-09-07: "when not focused it should still have the tiny x on the right which
        // gets rid of the text, NOT the big X that collapses"). The big ✕ beside the field, which
        // cancels the search, is still editing-only.
        field.clearButtonMode = .always
        applyBacking(to: field, coordinator: context.coordinator)
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingBegan), for: .editingDidBegin)
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingEnded), for: .editingDidEnd)
        // Don't let the field's intrinsic width fight the SwiftUI frame.
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        if isPicture {
            field.isUserInteractionEnabled = false
            field.isAccessibilityElement = false
            field.accessibilityElementsHidden = true
        }
        #if DEBUG
        // The payload rides in "-searchPasteText <string>" and is planted on the pasteboard IN-PROCESS:
        // a same-app paste skips the iOS cross-app paste permission dialog, which is untappable here.
        if ProcessInfo.processInfo.arguments.contains("-searchPasteProbe"), !Self.didSchedulePasteProbe {
            Self.didSchedulePasteProbe = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak field] in
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-searchPasteText"), args.indices.contains(i + 1) {
                    let payload = args[i + 1]
                    if args.contains("-searchPasteHTML") {
                        // Mimic a copy from a browser/chat: the pasteboard carries RICH flavors, and the
                        // paste converts through attributed text - a different UIKit path than plain.
                        UIPasteboard.general.items = [[
                            "public.html": "<html><body><b>\(payload)</b></body></html>",
                            "public.utf8-plain-text": payload,
                        ]]
                    } else {
                        UIPasteboard.general.string = payload
                    }
                }
                field?.becomeFirstResponder()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    field?.paste(nil)
                }
            }
        }
        #endif
        return field
    }

    /// Before iOS 26 the bare field draws only its translucent gray fill, and floating over list
    /// content it read as "way too transparent" (user report). The old UISearchBar layered that same
    /// fill over an opaque bar; an opaque backing under the field restores that look. On iOS 26 the
    /// field draws itself as Liquid Glass and needs nothing, and it KEEPS that glass under the Classic
    /// Look (Abu, 2026-09-04: "even for classic look keep the search bar liquid glass"), so this keys
    /// on the OS, not on `appearance.liquidGlass`. Re-applied on update all the same, cheaply.
    ///
    /// The backing is the reading theme's row color on Sepia / Gray / Custom (the system gray read as
    /// a lavender slab on the Sepia page, Abu 2026-09-05) and the system secondary background
    /// otherwise, and it is re-applied whenever THAT color changes, not only when the opaque-or-glass
    /// choice flips: `appearance` is an environment value, so a theme switch re-runs `updateUIView`.
    private func applyBacking(to field: UISearchTextField, coordinator: Coordinator) {
        let opaque: Bool
        if #available(iOS 26.0, *) { opaque = false } else { opaque = true }
        let themeRow = opaque ? appearance.themeRowBackground : nil
        guard coordinator.appliedOpaqueBacking != opaque || coordinator.appliedThemeRow != themeRow else { return }
        coordinator.appliedOpaqueBacking = opaque
        coordinator.appliedThemeRow = themeRow
        if !opaque {
            field.backgroundColor = nil
        } else if let themeRow {
            field.backgroundColor = UIColor(themeRow)
        } else {
            // The system dynamic color itself, not a `UIColor(Color(...))` round trip, which would
            // freeze it to the appearance current at that moment.
            field.backgroundColor = .secondarySystemBackground
        }
        field.layer.cornerRadius = opaque ? 14 : 0
        field.clipsToBounds = opaque
    }

    func updateUIView(_ field: UISearchTextField, context: Context) {
        context.coordinator.onSearchButtonClicked = onSearchButtonClicked
        context.coordinator.onFocusChanged = onFocusChanged
        applyBacking(to: field, coordinator: context.coordinator)
        // The Quran search's Go To buttons reword the prompt ("Page number") while the field lives on.
        if field.placeholder != placeholder { field.placeholder = placeholder }

        // Push SwiftUI's text into UIKit ONLY when it's a value the user didn't just type (a programmatic
        // set: the global-search handoff, a cleared query). While the field is being edited, UIKit is the
        // source of truth and SwiftUI runs a beat behind - fast typing delivered STALE values here, and
        // writing them back into the actively edited field corrupted its text system mid-composition.
        // That was the old type-delete-retype search crash; the guard carries over from the UISearchBar
        // wrapper verbatim.
        if field.text != text {
            // Also never write while a composition/candidate session is open (`markedTextRange`):
            // stomping marked text mid-session is the exact class of corruption behind both the old
            // type-delete-retype crash and the 2026-08-18 paste trap in UIKit's keyboard code.
            if (!field.isFirstResponder || !context.coordinator.recentlySentTexts.contains(text)),
               field.markedTextRange == nil {
                field.text = text
                Self.alignForContent(field)
            }
        }

        // Other words, another list: it starts at its first match. The page used to keep the scroll it had,
        // so a search typed part way down a surah opened with its first matches above the screen (Abu,
        // 2026-12-21: "sometimes scrolls, sometimes doesn't"). Again once the new rows are in, since the
        // list may take them after this.
        if answeredText != context.coordinator.lastAnsweredText {
            let isFirst = context.coordinator.lastAnsweredText == nil
            context.coordinator.lastAnsweredText = answeredText
            if !isFirst, !answeredText.isEmpty {
                SearchedList.showTop(from: field)
                DispatchQueue.main.async { SearchedList.showTop(from: field) }
            }
        }

        // A new focus request (0 is "never asked"). Deferred: this runs inside a SwiftUI update, and taking
        // first responder synchronously from there fights the in-flight navigation that usually caused the ask.
        if focusRequestID > 0, focusRequestID != context.coordinator.lastFocusRequestID {
            context.coordinator.lastFocusRequestID = focusRequestID
            DispatchQueue.main.async {
                guard !field.isFirstResponder else { return }
                if field.becomeFirstResponder() { return }
                // A field a search button has only now put on the screen: it may not be in the window yet.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    if !field.isFirstResponder { field.becomeFirstResponder() }
                }
            }
        }

        // Cancel: clear and drop the keyboard - what UISearchBar's own Cancel did.
        if cancelToken != context.coordinator.lastCancelToken {
            context.coordinator.lastCancelToken = cancelToken
            context.coordinator.rememberSentText("")
            field.text = ""
            Self.alignForContent(field)
            DispatchQueue.main.async { field.resignFirstResponder() }
        }
    }

    /// A query with no right-to-left letter in it ("2:255", "baqarah 255") sits on the LEFT edge,
    /// stated outright. Left to `.natural`, a query of digits and punctuation alone has no strong
    /// direction to resolve by, and in the Arabic interface the field drew nothing at all for "2:255"
    /// (the clear button and the caret, no text), while "baqarah 255" took the left edge on its own.
    /// Empty (the placeholder) and Arabic queries keep `.natural`. In English this is what `.natural`
    /// already resolved to, so nothing changes there. Never mid-composition (see `updateUIView`).
    static func alignForContent(_ field: UITextField) {
        guard field.markedTextRange == nil else { return }
        let value = field.text ?? ""
        let hasRightToLeftLetter = value.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF: return true
            default: return false
            }
        }
        let wanted: NSTextAlignment = value.isEmpty || hasRightToLeftLetter ? .natural : .left
        if field.textAlignment != wanted { field.textAlignment = wanted }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding var text: String

        var onSearchButtonClicked: (() -> Void)?
        var onFocusChanged: ((Bool) -> Void)?
        /// The last focus request honoured, so a re-render can't keep re-taking first responder.
        var lastFocusRequestID = 0
        /// What the list last answered; nil until the field is first drawn.
        var lastAnsweredText: String?
        var lastCancelToken = 0
        /// Whether the opaque (non-glass) backing is currently applied, and which reading-theme row
        /// color it carries (nil = the system color), so `applyBacking` only touches the layer when
        /// the look actually changes.
        var appliedOpaqueBacking: Bool?
        var appliedThemeRow: Color?
        /// The last few values `editingChanged` pushed INTO SwiftUI. When one of them comes back through
        /// `updateUIView` it's an echo of the user's own typing (possibly stale by a beat), not a
        /// programmatic set - see the guard there.
        private(set) var recentlySentTexts: [String] = []

        init(text: Binding<String>, onSearchButtonClicked: (() -> Void)?, onFocusChanged: ((Bool) -> Void)?) {
            _text = text
            self.onSearchButtonClicked = onSearchButtonClicked
            self.onFocusChanged = onFocusChanged
        }

        func rememberSentText(_ value: String) {
            recentlySentTexts.append(value)
            if recentlySentTexts.count > 8 {
                recentlySentTexts.removeFirst(recentlySentTexts.count - 8)
            }
        }

        @objc func editingChanged(_ field: UITextField) {
            // The query, not the field's raw text: without the invisible marks (see
            // `removingInvisibleDirectionMarks`). The field keeps what it holds, so the caret and any
            // composition are untouched; `updateUIView` reads the cleaned value as the echo it is.
            let value = (field.text ?? "").removingInvisibleDirectionMarks
            rememberSentText(value)
            text = value
            SystemSearchField.alignForContent(field)
        }

        @objc func editingBegan() { onFocusChanged?(true) }
        @objc func editingEnded() { onFocusChanged?(false) }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            text = (textField.text ?? "").removingInvisibleDirectionMarks
            onSearchButtonClicked?()
            return true
        }
    }
}

// MARK: - Invisible marks in a query

extension String {
    /// The text without the invisible characters that only steer its direction: the left-to-right
    /// and right-to-left marks, the Arabic letter mark, the embedding, override and isolate controls,
    /// the zero-width space and the byte order mark. They ride along with text copied out of a chat or
    /// a web page, and the keyboard itself can put one in front of what is typed (a right-to-left
    /// mark before Latin letters while an Arabic keyboard is the active one). No search fold drops
    /// them, so a query that carried one matched nothing: "angels" in al-Baqarah listed no ayah, and
    /// "faith" in Bukhari's Book of Belief no hadith (2026-11-19). Every search field hands its
    /// binding the text without them. The joiners (U+200C, U+200D) stay: they spell words.
    var removingInvisibleDirectionMarks: String {
        guard unicodeScalars.contains(where: Self.isInvisibleDirectionMark) else { return self }
        var kept = String.UnicodeScalarView()
        kept.append(contentsOf: unicodeScalars.filter { !Self.isInvisibleDirectionMark($0) })
        return String(kept)
    }

    private static func isInvisibleDirectionMark(_ scalar: UnicodeScalar) -> Bool {
        switch scalar.value {
        case 0x061C, 0x200B, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069, 0xFEFF: return true
        default: return false
        }
    }
}

// MARK: - Shared search chrome

/// The "Load more / Load all" pair under a truncated result list, as ONE card: a menu row offering
/// 5/10/20 more, a hairline, and the load-all row beneath it. It used to be two glass capsules pulled
/// together with negative padding, which Liquid Glass merged into one blob but every earlier system
/// drew as two overlapping pills with a pinched waist (Abu's iOS 18 report). A single rounded card
/// reads the same on both.
struct LoadMoreControls: View {
    @Environment(\.appearance) private var appearance

    /// What is being loaded, e.g. "hadith matches" / "ayah matches" (the rows read "Load more X").
    let label: String
    var amounts: [Int] = [5, 10, 20]
    let onLoad: (Int) -> Void
    let onLoadAll: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Menu {
                Text("Load More")
                    .foregroundStyle(.secondary)

                ForEach(amounts, id: \.self) { amount in
                    Button {
                        Settings.shared.hapticFeedback()
                        onLoad(amount)
                    } label: {
                        Label("Load \(amount)", systemImage: "\(amount).circle")
                    }
                }
            } label: {
                row(String(localized: "Load more \(label)"))
            }

            Divider()
                .padding(.horizontal, 16)

            Button {
                Settings.shared.hapticFeedback()
                onLoadAll()
            } label: {
                row(String(localized: "Load all \(label)"))
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(appearance.accent)
        .tint(appearance.accent)
        .conditionalGlassEffect(rectangle: true)
        .listRowSeparator(.hidden)
    }

    private func row(_ text: String) -> some View {
        // Wraps rather than shrinking: the two rows came out at two sizes, one over the other, and
        // then cut (Abu, 2026-12-10: "it's chopped").
        Text(text)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
    }
}

/// Recent searches as tappable glass chips (tap re-runs, the ✕ forgets one) in a horizontal row.
/// Shown INSIDE the search-help card that floats over the list while the field is focused and empty,
/// the Safari / App Store placement - not stacked over the bottom bar, where a row of chips floated on
/// top of whatever the list had scrolled under the field. One component for the Quran and both
/// hadith searches so they read identically.
struct RecentSearchChips: View {
    @Environment(\.appearance) private var appearance

    let queries: [String]
    /// "RECENT" for history, the only row any search shows now (the Quran card's TRY row of example
    /// queries was removed 2026-10-25).
    var title: String = String(localized: "RECENT")
    let onPick: (String) -> Void
    /// Nil for chips that are not the reader's to forget: no ✕ is drawn.
    let onRemove: ((String) -> Void)?
    /// The host card's inner padding: the row scrolls edge to edge of the CARD, not of the padded
    /// content, so a chip slides under the card's edge instead of being chopped at the padding line.
    var bleed: CGFloat = 14

    var body: some View {
        if !queries.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(queries, id: \.self) { query in
                            chip(query)
                        }
                    }
                    .padding(.horizontal, bleed)
                }
                .padding(.horizontal, -bleed)
            }
        }
    }

    private func chip(_ query: String) -> some View {
        HStack(spacing: 4) {
            Button {
                Settings.shared.hapticFeedback()
                onPick(query)
            } label: {
                Text(query)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
            }

            if let onRemove {
                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(.easeInOut) { onRemove(query) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.bold())
                        .padding(.trailing, 8)
                }
                .accessibilityLabel("Forget \(query)")
            }
        }
        .foregroundStyle(appearance.accent)
        .conditionalGlassEffect(useColor: 0.25, themeTint: false)
    }
}

/// The terms of a search typed between commas (`SearchTags`), over its results (Abu, 2026-11-30:
/// "separate key terms by tags. Like buraq, Aisha and it searches for stuff that has both"): every
/// result carries all of them. A chip's ✕ takes its term out of the search, and with one term left the
/// search is that term alone. Nothing at all for a search without commas.
///
/// It says what the commas did in words, "Searching for both" over "buraq and gabriel" (Abu, the same
/// day: "make it clear that it's searching for both"): the first version, a small grey "Every result has
/// all of these" over bare chips, read like the recent-search chips it resembles. Chosen over a "+" between
/// the chips and a one-line sentence without them, which lost each term's ✕.
struct SearchTermsSection: View {
    @Environment(\.appearance) private var appearance
    @Binding var searchText: String

    var body: some View {
        if let terms = SearchTags.terms(searchText) {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    headline(terms.count)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    LeadingChipFlow(spacing: 6, centersRows: true) {
                        ForEach(Array(terms.enumerated()), id: \.offset) { index, term in
                            if index > 0 {
                                Text(String(localized: "search.terms.and", defaultValue: "and",
                                            comment: "Between two search-term chips: “buraq” and “gabriel”."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            chip(term, removing: index, from: terms)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    /// "Searching for both", or "Searching for all 3" for more than two.
    private func headline(_ count: Int) -> Text {
        count == 2 ? Text("Searching for both") : Text("Searching for all \(count)")
    }

    private func chip(_ term: String, removing index: Int, from terms: [String]) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            var rest = terms
            rest.remove(at: index)
            searchText = rest.joined(separator: ", ")
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: term)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.caption2.bold())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(appearance.accent)
        .contentSurface(useColor: 0.25, themeTint: false, inRow: true)
        .accessibilityLabel(Text("Remove \(term)"))
    }
}

#Preview {
    SearchBar(text: .constant(""))
}
#endif
