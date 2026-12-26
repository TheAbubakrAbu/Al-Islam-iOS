#if os(iOS)
import SwiftUI

// Show as Slides: a Foundations page turned into a few full-screen pictures to hold up to a student or put
// on a screen (Docs/Product/Foundations Course Practice Design.md; the user, 2026-12-24: "sometimes during
// and show them pics during"). Grammar Foundations and Tajweed Foundations both have it, on the same button
// in the bar. A slide is one thing at a time: the page's picture, then each ayah or set of words, then what
// to remember. Every drawing and card is the page's own, hosted at a larger text size, so nothing here has a
// second look to keep in step.

/// One slide.
struct LessonSlide: Identifiable {
    enum Content {
        /// A grammar page's picture under its one sentence.
        case grammarPicture(short: String, GrammarFigure, note: String)
        /// An ayah or a phrase with each word's job.
        case example(GrammarExample)
        /// What to remember.
        case remember([String])
        #if HAS_QURAN
        /// A drawing of a tajweed page.
        case art(TajweedArt.Kind)
        #endif
        /// How a letter decides its weight.
        case weight(letter: String)
        /// Words that show a tajweed rule, with their label.
        case words(String, [TajweedWord])
        /// A picture in the asset catalog.
        case image(String)
    }

    let id: Int
    let content: Content

    static func numbered(_ contents: [Content]) -> [LessonSlide] {
        contents.enumerated().map { LessonSlide(id: $0.offset, content: $0.element) }
    }

    /// A Grammar Foundations page: its picture, its ayahs one at a time, and what to remember.
    static func pages(of page: GrammarFoundationPage, examples: [GrammarExample]) -> [LessonSlide] {
        numbered([.grammarPicture(short: page.short, page.picture, note: page.pictureNote)]
                 + examples.map(Content.example) + [.remember(page.remember)])
    }
}

extension View {
    /// The Show as Slides button in the bar, and the slides it opens. Nothing on a page with none.
    @ViewBuilder
    func lessonSlides(title: String, slides: [LessonSlide]) -> some View {
        if slides.isEmpty { self } else { modifier(LessonSlidesButton(title: title, slides: slides)) }
    }
}

private struct LessonSlidesButton: ViewModifier {
    @Environment(\.appearance) private var appearance
    @State private var isShowing = false

    let title: String
    let slides: [LessonSlide]

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Settings.shared.hapticFeedback()
                        isShowing = true
                    } label: {
                        Image(systemName: "play.rectangle")
                            .font(.body.weight(.semibold))
                    }
                    .tint(appearance.accent)
                    .accessibilityLabel(String(localized: "Show as Slides"))
                }
            }
            .fullScreenCover(isPresented: $isShowing) {
                LessonSlidesView(title: title, slides: slides)
            }
            #if DEBUG
            // `-lessonSlides [number]`: the slides open as the page appears, on that slide, for screenshots.
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("-lessonSlides") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { isShowing = true }
            }
            #endif
    }
}

/// The slides, full screen: swipe, or the arrows in the bar, which stay out of the way of a drawing that is
/// itself dragged (the rule wheel). The screen stays awake while it is open, and turns with the phone.
struct LessonSlidesView: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let slides: [LessonSlide]

    @State private var index = LessonSlidesView.firstSlide

    private static var firstSlide: Int {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let at = arguments.firstIndex(of: "-lessonSlides"), arguments.indices.contains(at + 1), let number = Int(arguments[at + 1]) {
            return max(0, number - 1)
        }
        #endif
        return 0
    }

    var body: some View {
        NavigationStack {
            GeometryReader { space in
                TabView(selection: $index) {
                    ForEach(slides) { slide in
                        SlidePage(slide: slide, size: space.size, bottomInset: space.safeAreaInsets.bottom)
                            .tag(slide.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea(.container, edges: .bottom)
            }
            .accentWashedBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("\(min(index, slides.count - 1) + 1) of \(slides.count)")
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { step(-1) } label: { Image(systemName: "chevron.backward") }
                        .disabled(index <= 0)
                        .accessibilityLabel(String(localized: "Previous slide"))
                    Button { step(1) } label: { Image(systemName: "chevron.forward") }
                        .disabled(index >= slides.count - 1)
                        .accessibilityLabel(String(localized: "Next slide"))
                }
            }
            .sheetDismissToolbar()
        }
        .tint(appearance.accent)
        .keepsTashkeel()
        .onAppear { ScreenWakeLock.shared.acquire() }
        .onDisappear { ScreenWakeLock.shared.release() }
    }

    private func step(_ by: Int) {
        let next = min(max(index + by, 0), slides.count - 1)
        guard next != index else { return }
        Settings.shared.hapticFeedback()
        withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.25)) { index = next }
    }
}

/// One slide in the middle of the screen, in the largest words that let all of it be seen at once. It scrolls
/// only when even the smallest is taller than the screen.
private struct SlidePage: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var ownTypeSize

    let slide: LessonSlide
    /// The room between the bar and the bottom edge, and the strip under it that a scrolling slide runs through.
    let size: CGSize
    let bottomInset: CGFloat

    /// Larger than the page's own text, and larger again where there is room for it (a phone on its side, an
    /// iPad). A reader whose own text size is larger still keeps it.
    private var largest: DynamicTypeSize {
        max(ownTypeSize, size.width > 900 ? .accessibility3 : size.width > 600 ? .accessibility1 : .xxxLarge)
    }

    /// A drawing is as wide as the screen whatever its words are, so its words stay near the page's own size
    /// and the drawing keeps the room. One size, never a fitted one: dragging a wheel changes its words, and a
    /// slide that measured itself again would swap the wheel out from under the finger.
    private var drawingSize: DynamicTypeSize {
        max(ownTypeSize, min(size.width, size.height) > 600 ? .xxxLarge : .large)
    }

    private var isDrawing: Bool {
        switch slide.content {
        case .weight, .image: return true
        #if HAS_QURAN
        case .art: return true
        #endif
        default: return false
        }
    }

    var body: some View {
        if isDrawing {
            scrolling(drawingSize)
        } else {
            ViewThatFits(in: .vertical) {
                sized(largest)
                if largest > .xxxLarge, ownTypeSize < .xxxLarge { sized(.xxxLarge) }
                if ownTypeSize < .xLarge { sized(.xLarge) }
                scrolling(max(ownTypeSize, .xLarge))
            }
            .padding(.bottom, bottomInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func sized(_ typeSize: DynamicTypeSize) -> some View {
        content
            .dynamicTypeSize(typeSize)
            .frame(maxWidth: 820)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
    }

    private func scrolling(_ typeSize: DynamicTypeSize) -> some View {
        ScrollView {
            sized(typeSize)
                .frame(minHeight: size.height)
                .padding(.bottom, bottomInset)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch slide.content {
        case .grammarPicture(let short, let figure, let note):
            VStack(spacing: 18) {
                QuotedArabicText(short, .headline, weight: .bold)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                GrammarFigureView(figure: figure)
                QuotedArabicText(note, .footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .example(let example):
            GrammarQuranCard(example: example, accent: appearance.accent)
        case .remember(let lines):
            VStack(alignment: .leading, spacing: 18) {
                TajweedLessonHeader(systemImage: "checkmark.circle", title: String(localized: "Remember"), accent: appearance.accent)
                GrammarRememberLines(lines: lines, style: .body, spacing: 18)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        #if HAS_QURAN
        case .art(let kind):
            TajweedArt(kind)
        #endif
        case .weight(let letter):
            WeightRuleTree(letter: letter)
        case .words(let title, let words):
            TajweedWordCard(title, words: words, size: 34)
        case .image(let name):
            Image(name)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .frame(maxHeight: size.height - 24)
        }
    }
}

// MARK: - Tajweed Foundations

extension TajweedTopic {
    /// The page as slides: its drawing, then a few of its own words. Empty for the two pages that are advice
    /// and an index. The words are the page's (TajweedTopics.swift, TajweedOverviewView), a handful each.
    var slides: [LessonSlide] {
        #if HAS_QURAN
        LessonSlide.numbered(slideContents)
        #else
        []
        #endif
    }

    #if HAS_QURAN
    private var slideContents: [LessonSlide.Content] {
        switch self {
        case .improving, .sifaat:
            return []
        case .overview:
            return [.art(.compare),
                    .words(String(localized: "Letter by letter"), [
                        TajweedWord("يَوۡم", "yawm", note: String(localized: "ya + w + m: no dammah on the yaa")),
                        TajweedWord("خَلَقَ", "kha-la-qa", note: String(localized: "khaa heavy, laam light, qaaf heavy")),
                    ])]
        case .lips:
            return [.art(.lips)]
        case .makharij:
            return [.image("Makharij1"), .image("Makharij2"),
                    .words(String(localized: "Throat letters in words"), [
                        TajweedWord("أَحَد", "aḥad"), TajweedWord("نَعۡبُدُ", "naʿ-bu-du"),
                        TajweedWord("غَفُور", "ghafūr"), TajweedWord("خَالِد", "khālid"),
                    ]),
                    .words(String(localized: "Tongue letters in words"), [
                        TajweedWord("قُلۡ", "qul"), TajweedWord("سَمِيع", "samīʿ"),
                        TajweedWord("نُور", "nūr"), TajweedWord("رَبِّ", "rabbi"),
                    ]),
                    .words(String(localized: "Lip letters in words"), [
                        TajweedWord("بَصِير", "baṣīr"), TajweedWord("أَمۡر", "amr"), TajweedWord("فِيهِ", "fīhi"),
                    ])]
        case .heavyLight:
            return [.words(String(localized: "Always heavy"), [
                        TajweedWord("قَالَ", "qāla"), TajweedWord("صِرَٰط", "ṣirāṭ"),
                        TajweedWord("طَبَعَ", "ṭa-ba-ʿa"), TajweedWord("غَفُور", "ghafūr"),
                    ]),
                    .words(String(localized: "Always light"), [
                        TajweedWord("بِسۡم", "bism"), TajweedWord("نَعِيم", "na-ʿīm"),
                        TajweedWord("سَبِيل", "sabīl"), TajweedWord("يَوۡم", "yawm"),
                    ]),
                    .weight(letter: "ر"), .weight(letter: "ل"), .weight(letter: "ا")]
        case .shamsQamar:
            return [.art(.wheel(.laam)),
                    .words(String(localized: "Moon letters: the laam is read"), [
                        TajweedWord("ٱلۡقَمَر", "al-qamar"), TajweedWord("ٱلۡكِتَٰب", "al-kitāb"), TajweedWord("ٱلۡحَقّ", "al-ḥaqq"),
                    ]),
                    .words(String(localized: "Sun letters: the laam merges"), [
                        TajweedWord("ٱلشَّمۡس", "ash-shams"), TajweedWord("ٱلنَّاس", "an-nās"), TajweedWord("ٱلرَّحۡمَٰن", "ar-raḥmān"),
                    ])]
        case .madd:
            return [.art(.madds),
                    .words(String(localized: "Natural madd, two counts"), [
                        TajweedWord("قَالَ", "qā-la"), TajweedWord("يَقُولُ", "ya-qū-lu"), TajweedWord("فِيهِ", "fī-hi"),
                    ]),
                    .words(String(localized: "Madd letter, then a hamzah in the same word"), [
                        TajweedWord("جَآءَ", "jāāāʾa"), TajweedWord("ٱلسَّمَآءِ", "as-samāāāʾi"), TajweedWord("سُوٓءَ", "sūūūʾa"),
                    ]),
                    .words(String(localized: "Madd letter ending one word, hamzah beginning the next"), [
                        TajweedWord("فِيٓ أَنفُسِكُمۡ", "fī an-fu-si-kum"), TajweedWord("قَالُوٓاْ إِنَّا", "qālū in-nā"),
                    ])]
        case .qalqalah:
            return [.art(.echo), .art(.bounces),
                    .words(String(localized: "A sakin qalqalah letter, bounced"), [
                        TajweedWord("أَحَدۡ", "aḥa(d)"), TajweedWord("يَجۡعَل", "ya(j)-ʿal"),
                        TajweedWord("يَقۡطَع", "ya(q)ṭaʿ"), TajweedWord("يَبۡتَغُون", "ya(b)taghūn"),
                    ])]
        case .noonSakinah:
            return [.art(.wheel(.noon)),
                    .words(String(localized: "Tanween is said as a noon"), [
                        TajweedWord("بًا", String(localized: "ban, said as بَنۡ")),
                        TajweedWord("بٌ", String(localized: "bun, said as بُنۡ")),
                        TajweedWord("بٍ", String(localized: "bin, said as بِنۡ")),
                    ]),
                    .words(String(localized: "Examples"), [
                        TajweedWord("مِنۡ هَادٍ", "min hādin"),
                        TajweedWord("مَن يَقُولُ", "may-yaqūlu", note: String(localized: "Idghaam with ghunnah")),
                        TajweedWord("مِّن رَّبِّهِمۡ", "mir-rabbihim", note: String(localized: "Idghaam without ghunnah")),
                        TajweedWord("سَمِيعُۢ بَصِيرٌ", "samīʿum-baṣīr"),
                    ])]
        case .meemSakinah:
            return [.art(.wheel(.meem)),
                    .words(String(localized: "Clear before any other letter"), [
                        TajweedWord("لَكُمۡ فِيهَا", "lakum fīhā"), TajweedWord("عَلَيۡكُمۡ سَلَامٌ", "ʿalaykum salāmun"),
                    ])]
        case .mushafHints:
            return [.art(.tanween),
                    .words(String(localized: "Sukoon or no sukoon"), [
                        TajweedWord("مِنۡ", "min", note: String(localized: "Noon has sukun: pronounce clearly")),
                        TajweedWord("مَن يَقُولُ", "may-yaqūlu", note: String(localized: "No sukun on ن: merge (idghaam)")),
                    ])]
        case .sukoon:
            return [.art(.sukoon)]
        case .hamzatulWasl:
            return [.art(.starts)]
        case .waqf:
            return [.art(.stops),
                    .words(String(localized: "Examples"), [
                        TajweedWord("ٱلۡعَٰلَمِينَ ← ٱلۡعَٰلَمِينۡ", "al-ʿālamīna → al-ʿālamīn"),
                        TajweedWord("رَحۡمَةٌ ← رَحۡمَهۡ", "raḥmah"),
                    ])]
        }
    }
    #endif
}
#endif
