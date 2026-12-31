// The screen round an AR view: the scene over the whole display, the X where every full-screen page keeps
// it, a menu beside it, and one glass card at the bottom that says what is being looked at.
//
// It is the Earth's and the moon's screen (EarthGlobe.swift) with a camera behind it: dark, no status bar,
// the same round buttons, the same card and value tiles. A page someone works in, so it closes by its X
// (and by Escape), never by a tap on the scene, which here means something else.
#if os(iOS)
import SwiftUI

/// Opens one AR view over the whole screen.
struct ARExperienceView: View {
    let kind: ARExperienceKind
    /// Which model it is, where the kind is the model.
    var site: HolySite = .kaaba
    /// The model opens through the camera rather than on its turntable.
    var startsInRoom = false

    var body: some View {
        switch kind {
        #if HAS_ADHAN
        case .qibla: ARQiblaScreen()
        case .sky: ARSkyScreen()
        case .crescent: ARCrescentScreen()
        #else
        case .qibla, .sky, .crescent: EmptyView()
        #endif
        case .kaaba: ARSiteScreen(site: site, startsInRoom: startsInRoom)
        }
    }
}

// MARK: - The screen every view shares

private struct ARStageView: UIViewRepresentable {
    let stage: ARStage

    func makeUIView(context: Context) -> ARStageHost { stage.view }
    func updateUIView(_ view: ARStageHost, context: Context) {
        stage.readsRightToLeft = context.environment.layoutDirection == .rightToLeft
    }
}

private struct ARScreen<Title: View, Details: View, Panel: View, MenuItems: View, Middle: View>: View {
    @ObservedObject var model: ARExperienceModel
    let closeIdentifier: String
    /// How to move about, beside the buttons at the top: over the card it ran into the names on the horizon.
    var hint: String? = nil
    /// Whether "finding north" is worth saying: only where the view is about directions.
    var needsNorth = true
    /// Whether the card has more to tell behind its Details door.
    var hasDetails = false
    /// Whether the menu has anything in it. An empty one is not shown: its button would open nothing.
    var hasMenu = true
    @ViewBuilder let menu: () -> MenuItems
    /// Drawn over the very middle of the screen, where the camera's line of sight is.
    @ViewBuilder let middle: () -> Middle
    /// The card's first lines: what the view is saying right now.
    @ViewBuilder let title: () -> Title
    /// The figures behind it, shown only while Details is open, so the scene keeps most of the screen.
    @ViewBuilder let details: () -> Details
    /// What can be done, and anything that has to be said.
    @ViewBuilder let panel: () -> Panel

    private let settings = Settings.shared
    /// Shut each time a view opens, never remembered (Abu, 2026-12-30): left open from last time, the card came
    /// up tall and covered the scene. `-arCardShowsDetails` opens it for a picture.
    @State private var showsDetails: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-arCardShowsDetails")
        #else
        return false
        #endif
    }()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { root in
            let wide = ARStage.isWide(root.size)
            ZStack {
                ARStageView(stage: model.stage)
                    .ignoresSafeArea()
                    // The scene reads itself out through its labels and the card.
                    .accessibilityHidden(false)

                // Over the whole display, so its middle is the camera's.
                middle()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                ARGuideArrow(guide: model.guide)
                    // In the middle of what the card leaves clear.
                    .offset(y: wide ? 0 : -70)
                    .opacity(model.isCoaching ? 0 : 1)

                chrome(wide: wide)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        // The card has to leave the scene most of the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .statusBarHidden()
        .accessibilityAction(.escape, close)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private func close() {
        settings.hapticFeedback()
        dismiss()
    }

    @ViewBuilder
    private func chrome(wide: Bool) -> some View {
        VStack(spacing: 0) {
            topBar

            if let status {
                Text(status)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .conditionalGlassEffect(interactive: false, cornerRadius: 18)
                    .padding(.top, 10)
                    .transition(.opacity)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            Spacer(minLength: 0)

            // While the system shows how to move the phone, the card steps aside so that is all there is
            // to read. The menu and the close button stay.
            Group {
                if wide {
                    HStack(alignment: .bottom, spacing: 0) {
                        card.frame(width: ARStage.sideCard)
                        Spacer(minLength: 0)
                    }
                } else {
                    card.frame(maxWidth: 560)
                }
            }
            .opacity(model.isCoaching ? 0 : 1)
            .allowsHitTesting(!model.isCoaching)
            .accessibilityHidden(model.isCoaching)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .animation(.easeInOut(duration: 0.2), value: status)
        .animation(.easeInOut(duration: 0.25), value: model.isCoaching)
    }

    /// What the camera needs from the person, in their words, or that north is still being found.
    private var status: String? {
        guard model.world == .camera else { return nil }
        if model.advice == .paused { return String(localized: "The camera is paused. It comes back when nothing else is using it.") }
        // The system's own coaching says what to do while it is up.
        guard !model.isCoaching else { return nil }
        switch model.advice {
        case .moveSlower: return String(localized: "Try moving your phone more slowly")
        case .moreLight: return String(localized: "Try turning on more lights and moving around")
        case .lookAround: return String(localized: "Point the phone where it was before, or start over from the menu")
        case .paused, nil: break
        }
        if needsNorth, !model.hasNorth { return String(localized: "Finding north. Turn the phone about a little.") }
        return nil
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            title()
            if hasDetails, showsDetails { details() }
            panel()
            if hasDetails { detailsDoor }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // A panel round several controls: its glass does not take their touches.
        .conditionalGlassEffect(rectangle: true, interactive: false)
    }

    /// The door to the card's figures. The card grows upward, so the arrow points the way it will go.
    private var detailsDoor: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.22)) { showsDetails.toggle() }
        } label: {
            HStack(spacing: 5) {
                Text(showsDetails ? "Hide Details" : "Details")

                Image(systemName: showsDetails ? "chevron.down" : "chevron.up")
                    .font(.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The row reads as a line of text; its touch area reaches into the card's own padding.
        .padding(.vertical, -6)
        .accessibilityIdentifier("arDetails")
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            if let hint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .shadow(color: .black.opacity(0.6), radius: 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .allowsHitTesting(false)
                    .opacity(model.isCoaching ? 0 : 1)
            }

            Spacer(minLength: 0)

            if hasMenu {
                Menu {
                    menu()
                } label: {
                    circle("ellipsis")
                }
                .accessibilityLabel("More")
                .accessibilityIdentifier("arMenu")
            }

            // Where every full-screen page in the app keeps its X.
            Button(action: close) {
                circle("xmark")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
            .accessibilityIdentifier(closeIdentifier)
        }
        .padding(.top, 8)
    }

    private func circle(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundStyle(settings.accentColor.color)
            .frame(width: 36, height: 36)
            .contentShape(Circle())
            .conditionalGlassEffect(circle: true)
    }
}

/// The arrow toward something off the screen. It watches its own object, so the phone turning draws the
/// arrow again and nothing else.
private struct ARGuideArrow: View {
    @ObservedObject var guide: ARGuide

    var body: some View {
        if let angle = guide.angle {
            Image(systemName: "arrowtriangle.up.fill")
                .font(.title2)
                .foregroundStyle(Color(ARColor.gold.platform))
                .shadow(color: .black.opacity(0.55), radius: 3)
                .offset(y: -112)
                .rotationEffect(.degrees(angle))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

// MARK: The card's parts

private struct ARPanelTitle: View {
    let title: String
    var detail: String? = nil
    var tint: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.localizedDigits)
                .font(.title3.weight(.bold))
                .foregroundColor(tint ?? .primary)

            if let detail, !detail.isEmpty {
                Text(detail.localizedDigits)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

private struct ARValueTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.localizedUppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value.localizedDigits)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
        }
        // Wraps at large text rather than each tile shrinking on its own.
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        // Both tiles of a row as tall as the taller.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.07)))
        .accessibilityElement(children: .combine)
    }
}

/// A button on the card: the capsule the sky's and the Earth's screens use.
private struct ARCardButton: View {
    let title: String
    let systemImage: String
    var isOn = false
    var identifier: String? = nil
    /// One of a pair: the pair shrinks as one (`ARCardButtonPair`), so it does not shrink by itself.
    var isPaired = false
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(isOn ? Settings.shared.accentColor.color : .primary)
                .lineLimit(1)
                .minimumScaleFactor(isPaired ? 1 : 0.8)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 40, maxHeight: .infinity)
                .contentShape(Capsule())
                .background(Capsule().fill(Color.white.opacity(isOn ? 0.16 : 0.09)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(identifier ?? title)
    }
}

/// Two card buttons side by side as equals. At a large text size they go down a size together, never one
/// and not the other, and when even that will not fit they stand one over the other.
private struct ARCardButtonPair<First: View, Second: View>: View {
    @ViewBuilder let first: () -> First
    @ViewBuilder let second: () -> Second

    var body: some View {
        ShrinkTogether {
            SummaryTileGrid(columns: 2, spacing: 10) {
                first()
                second()
            }
        } fallback: {
            VStack(spacing: 10) {
                first()
                second()
            }
        }
    }
}

/// One of the two arrows either side of something gone through in order: the evenings, the days of the Hajj.
private struct ARStepButton: View {
    let isBack: Bool
    let label: String
    let identifier: String
    /// Whether there is one to go to that way. The arrow stays where it is when there is not, only fainter.
    let isThere: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Image(systemName: isBack ? "chevron.backward" : "chevron.forward")
                .font(.body.weight(.semibold))
                .foregroundStyle(isThere ? Settings.shared.accentColor.color : Color.secondary.opacity(0.4))
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.white.opacity(0.09)))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isThere)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

private struct ARNote: View {
    let text: String

    var body: some View {
        Text(text.namingThisDevice)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// What to say when the camera is not behind the scene and could have been, with the way to turn it on.
private struct ARCameraNote: View {
    let trouble: ARStage.CameraTrouble
    /// What is drawn instead, in a few words: "the line is on a drawn floor".
    let instead: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch trouble {
            case .denied:
                ARNote(text: String(localized: "The camera is turned off for this app, so \(instead). Turn it on in Settings to see this in the room round you."))
                Button {
                    Settings.shared.hapticFeedback()
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Text("Open Settings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Settings.shared.accentColor.color)
                        .frame(minHeight: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            case .restricted:
                ARNote(text: String(localized: "The camera is restricted on this device, so \(instead)."))
            case .failed:
                ARNote(text: String(localized: "The camera could not start, so \(instead)."))
            }
        }
    }
}

/// The lines of the menu every camera view shares.
private struct ARCameraMenuItems: View {
    @ObservedObject var model: ARExperienceModel

    var body: some View {
        if model.offersCamera {
            Button {
                model.useCamera(model.world != .camera)
            } label: {
                if model.world == .camera {
                    Label("Hide Camera", systemImage: "video.slash")
                } else {
                    Label("Show Camera", systemImage: "video")
                }
            }
        }
        if model.world == .camera {
            Button {
                model.startOver()
            } label: {
                Label("Start Over", systemImage: "arrow.counterclockwise")
            }
        }
    }
}

#if HAS_ADHAN
// MARK: - The Qiblah

private struct ARQiblaScreen: View {
    @StateObject private var model = ARQiblaModel()

    var body: some View {
        ARScreen(model: model, closeIdentifier: "arQiblaClose", hint: hint, hasDetails: model.problem == nil && model.aim == nil,
                 hasMenu: model.offersCamera) {
            menu
        } middle: {
            if model.aim != nil { ARSight() }
        } title: {
            if model.aim == nil, model.problem == nil { headline }
        } details: {
            details
        } panel: {
            if let aim = model.aim {
                aimPanel(aim)
            } else {
                panel
            }
        }
    }

    private var hint: String? {
        guard model.problem == nil, model.aim == nil else { return nil }
        return model.stage.turnsByFinger ? String(localized: "Drag to look around") : nil
    }

    @ViewBuilder
    private var menu: some View {
        if !model.aims.isEmpty || model.isSighted {
            Section {
                ForEach(model.aims) { aim in
                    Button {
                        model.begin(aim)
                    } label: {
                        switch aim {
                        case .sun: Label("Set North by the Sun", systemImage: "sun.max")
                        case .moon: Label("Set North by the Moon", systemImage: "moon")
                        }
                    }
                }
                if model.isSighted {
                    Button {
                        model.forgetSighting()
                    } label: {
                        Label("Use the Compass Again", systemImage: "location.north.line")
                    }
                }
            }
        }
        ARCameraMenuItems(model: model)
    }

    @ViewBuilder
    private var panel: some View {
        switch model.problem {
        case .noLocation:
            ARPanelTitle(title: String(localized: "Qiblah"),
                         detail: String(localized: "The Qiblah is found from where you are. Set your location on the Adhan tab first."))
        case .atKaaba:
            ARPanelTitle(title: String(localized: "At the Kaaba"),
                         detail: String(localized: "You are here. Face the Kaaba itself."))
        case nil:
            ARCardButton(title: model.matIsLaid ? String(localized: "Pick Up Prayer Mat") : String(localized: "Lay Prayer Mat"),
                         systemImage: "rectangle.portrait", isOn: model.matIsLaid, identifier: "arQiblaMat") {
                model.toggleMat()
            }
            .fixedSize(horizontal: false, vertical: true)
            // Without north there is no line to lay it along.
            .disabled(!model.matIsLaid && !model.hasNorth)
            .opacity(!model.matIsLaid && !model.hasNorth ? 0.5 : 1)

            note
        }
    }

    /// The figures: the bearing, the distance, and the side of the Kaaba that is faced from here.
    @ViewBuilder
    private var details: some View {
        HStack(spacing: 10) {
            ARValueTile(title: String(localized: "Qiblah"), value: model.bearingText)
            ARValueTile(title: String(localized: "Distance to Makkah"), value: model.distanceText)
        }
        .fixedSize(horizontal: false, vertical: true)

        if let faces = model.faces {
            Text(Self.sentence(faces))
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var headline: some View {
        Group {
            if model.isFacing {
                ARPanelTitle(title: String(localized: "You are facing the Qiblah"), detail: model.place,
                             tint: Color(ARQiblaScene.facingColor.platform))
            } else if let turn = model.turn {
                let degrees = abs(turn)
                ARPanelTitle(title: turn > 0 ? String(localized: "Turn right \(degrees)°") : String(localized: "Turn left \(degrees)°"),
                             detail: model.place)
            } else {
                ARPanelTitle(title: String(localized: "Qiblah"), detail: model.place)
            }
        }
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("arQiblaHeadline")
    }

    @ViewBuilder
    private var note: some View {
        if let trouble = model.trouble {
            ARCameraNote(trouble: trouble, instead: String(localized: "the line is on a drawn floor"))
        } else if model.isSighted {
            ARNote(text: String(localized: "North is set by your sighting, not by the compass."))
        } else if model.stage.usesMagneticNorth, !model.stage.turnsByFinger {
            if model.stage.isLocated {
                // Location is on, and true north still did not come in time.
                ARNote(text: String(localized: "True north is not ready yet, so north is the compass's own and the line may be several degrees off."))
            } else {
                ARNote(text: model.aims.isEmpty
                       ? String(localized: "Location is turned off, so north is the compass's own and the line may be several degrees off. Turn Location on for true north.")
                       : String(localized: "Location is turned off, so north is the compass's own and the line may be several degrees off. Turn Location on for true north, or set north by the sun or the moon from the menu."))
            }
        } else if !model.isTrusted, !model.stage.turnsByFinger {
            ARNote(text: model.aims.isEmpty
                   ? String(localized: "The compass is unsure, so the line may be off. Move away from metal and magnets.")
                   : String(localized: "The compass is unsure, so the line may be off. Move away from metal and magnets, or set north by the sun or the moon from the menu."))
        }
    }

    private func aimPanel(_ aim: ARQiblaModel.Aim) -> some View {
        Group {
            ARPanelTitle(title: aim == .sun ? String(localized: "Set North by the Sun") : String(localized: "Set North by the Moon"),
                         detail: aim == .sun
                         ? String(localized: "Put the circle on the sun, then tap Set. Look at the screen, never straight at the sun.")
                         : String(localized: "Put the circle on the moon, then tap Set."))

            if model.aimMissed {
                Text(aim == .sun
                     ? String(localized: "The sun is not there right now. Put the circle right on it and try again.")
                     : String(localized: "The moon is not there right now. Put the circle right on it and try again."))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ARCardButtonPair {
                ARCardButton(title: String(localized: "Cancel"), systemImage: "xmark", identifier: "arAimCancel", isPaired: true) { model.cancelAim() }
            } second: {
                ARCardButton(title: String(localized: "Set"), systemImage: "scope", isOn: true, identifier: "arAimSet", isPaired: true) { model.confirmAim() }
            }
        }
    }

    /// The side of the Kaaba that is faced from here, as a sentence.
    static func sentence(_ part: ARQiblaScene.FacedPart) -> String {
        switch part {
        case .doorWall: return String(localized: "From here you face the wall with the door.")
        case .blackStoneCorner: return String(localized: "From here you face the corner of the Black Stone.")
        case .southEastWall: return String(localized: "From here you face the wall between the Black Stone and the Yemeni Corner.")
        case .yemeniCorner: return String(localized: "From here you face the Yemeni Corner.")
        case .backWall: return String(localized: "From here you face the wall opposite the door.")
        case .shamiCorner: return String(localized: "From here you face the Shami Corner.")
        case .hijrWall: return String(localized: "From here you face the wall of the Hijr.")
        case .iraqiCorner: return String(localized: "From here you face the Iraqi Corner.")
        }
    }
}

/// The circle to put on the sun or the moon.
private struct ARSight: View {
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white, lineWidth: 2)
                .frame(width: 64, height: 64)
            Circle()
                .fill(Color.white)
                .frame(width: 4, height: 4)
        }
        .shadow(color: .black.opacity(0.6), radius: 2)
        .accessibilityHidden(true)
    }
}

/// Starts and stops the time bar beside it.
private struct ARPlayButton: View {
    let isPlaying: Bool
    /// What it plays, for VoiceOver.
    let plays: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isPlaying ? Settings.shared.accentColor.color : Color.primary)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.white.opacity(isPlaying ? 0.16 : 0.09)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? String(localized: "Pause") : plays)
        .accessibilityIdentifier(identifier)
    }
}

/// What has to be said when a sky hung on north may not be where the real one is, or is a drawing.
private struct ARSkyNotes: View {
    @ObservedObject var model: ARExperienceModel

    var body: some View {
        if let trouble = model.trouble {
            ARCameraNote(trouble: trouble, instead: String(localized: "the sky is a drawing"))
        } else if model.stage.usesMagneticNorth, !model.stage.turnsByFinger {
            // The sky is hung on north, and so are the Qiblah's beam and the stick's shadow.
            ARNote(text: model.stage.isLocated
                   ? String(localized: "True north is not ready yet, so north is the compass's own and the sky may be turned by several degrees.")
                   : String(localized: "Location is turned off, so north is the compass's own and the sky may be turned by several degrees. Turn Location on for true north."))
        } else if !QiblaView.isTrustworthy(accuracy: model.accuracy), !model.stage.turnsByFinger {
            ARNote(text: String(localized: "The compass is unsure, so the sky may be turned. Move away from metal and magnets."))
        }
    }
}

// MARK: - The sky

private struct ARSkyScreen: View {
    @StateObject private var model = ARSkyModel()
    private let settings = Settings.shared

    var body: some View {
        ARScreen(model: model, closeIdentifier: "arSkyClose", hint: hint, hasDetails: model.hasLocation,
                 hasMenu: model.hasLocation || model.offersCamera) {
            if model.hasLocation {
                Button {
                    model.toggleStick()
                } label: {
                    if model.stickIsOut {
                        Label("Put Away the Shadow Stick", systemImage: "shadow")
                    } else {
                        Label("Stand a Shadow Stick", systemImage: "shadow")
                    }
                }
                .disabled(!model.stickIsOut && !model.hasNorth)

                Button {
                    model.toggleStars()
                } label: {
                    if model.showsStars {
                        Label("Hide the Stars", systemImage: "sparkles")
                    } else {
                        Label("Show the Stars", systemImage: "sparkles")
                    }
                }

                Button {
                    model.toggleYear()
                } label: {
                    if model.showsYear {
                        Label("Hide the Longest and Shortest Day", systemImage: "calendar")
                    } else {
                        Label("Show the Longest and Shortest Day", systemImage: "calendar")
                    }
                }
            }
            ARCameraMenuItems(model: model)
        } middle: {
            EmptyView()
        } title: {
            if model.hasLocation { title }
        } details: {
            HStack(spacing: 10) {
                ARValueTile(title: String(localized: "Sun"), value: Self.height(model.sun.altitude))
                ARValueTile(title: String(localized: "Moon"), value: "\(model.moonPhase), \(model.moonPercent)%")
            }
            .fixedSize(horizontal: false, vertical: true)

            // How today compares with the two days laid beside it.
            if let note = model.yearNote { ARNote(text: note) }

            // What the stick is showing, in words.
            if model.stickIsOut, let note = model.shadowNote {
                ARNote(text: note)
            }
        } panel: {
            if model.hasLocation {
                panel
            } else {
                ARPanelTitle(title: String(localized: "Sun and Moon"),
                             detail: String(localized: "Your sky is drawn from where you are. Set your location on the Adhan tab first."))
            }
        }
    }

    private var hint: String? {
        guard model.hasLocation else { return nil }
        return model.stage.turnsByFinger ? String(localized: "Drag to look around") : nil
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline) {
            // While the stick is out, how long its shadow is goes under the place.
            ARPanelTitle(title: model.isLive ? String(localized: "Now") : settings.formatDate(model.moment),
                         detail: [model.place, model.shadowLine ?? ""].filter { !$0.isEmpty }.joined(separator: "\n"))

            Spacer(minLength: 8)

            if !model.isLive {
                Button {
                    settings.hapticFeedback()
                    model.goLive()
                } label: {
                    Label("Back to Now", systemImage: "arrow.uturn.backward")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)
                        .frame(minHeight: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("arSkyNow")
            }
        }
    }

    @ViewBuilder
    private var panel: some View {
        HStack(spacing: 12) {
            ARPlayButton(isPlaying: model.isPlaying, plays: String(localized: "Play the Day"), identifier: "arSkyPlay") { model.togglePlaying() }

            Slider(value: Binding(get: { model.dayFraction }, set: { model.scrub(to: $0) }), in: 0 ... 1)
                .tint(settings.accentColor.color)
                .accessibilityLabel("Time of day")
                .accessibilityValue(settings.formatDate(model.moment))
                .accessibilityIdentifier("arSkyTime")
        }

        ARCardButtonPair {
            ARCardButton(title: String(localized: "Find the Sun"), systemImage: "sun.max.fill", isOn: model.seeking == .sun, identifier: "arFindSun",
                         isPaired: true) {
                model.seek(model.seeking == .sun ? nil : .sun)
            }
        } second: {
            ARCardButton(title: String(localized: "Find the Moon"), systemImage: "moon.fill", isOn: model.seeking == .moon, identifier: "arFindMoon",
                         isPaired: true) {
                model.seek(model.seeking == .moon ? nil : .moon)
            }
        }

        ARSkyNotes(model: model)
    }

    /// How high something stands, in words.
    static func height(_ altitude: Double) -> String {
        let degrees = Int(abs(altitude).rounded())
        return altitude >= 0 ? String(localized: "\(degrees)° above the horizon") : String(localized: "\(degrees)° below the horizon")
    }
}

// MARK: - The new crescent

private struct ARCrescentScreen: View {
    /// What the menu opens over the view: the words said on seeing the crescent, or how a month begins.
    private enum Reading: String, Identifiable {
        case dua, sighting
        var id: String { rawValue }
    }

    @StateObject private var model = ARCrescentModel()
    @State private var reading: Reading?
    private let settings = Settings.shared

    var body: some View {
        ARScreen(model: model, closeIdentifier: "arCrescentClose", hint: hint, hasDetails: model.evening != nil) {
            Button {
                reading = .dua
            } label: {
                Label("Dua on Seeing It", systemImage: "hands.sparkles")
            }

            Button {
                reading = .sighting
            } label: {
                Label("Sighting the New Month", systemImage: "book")
            }

            ARCameraMenuItems(model: model)
        } middle: {
            EmptyView()
        } title: {
            if model.evening != nil { title }
        } details: {
            details
        } panel: {
            if model.evening != nil {
                panel
            } else if model.hasLocation {
                ARPanelTitle(title: String(localized: "New Crescent"),
                             detail: String(localized: "Where you are, the sun or the moon does not set on the evenings after the new moon, so there is no evening to look on."))
            } else {
                ARPanelTitle(title: String(localized: "New Crescent"),
                             detail: String(localized: "Your sky is drawn from where you are. Set your location on the Adhan tab first."))
            }
        }
        .sheet(item: $reading) { reading in
            NavigationView {
                Group {
                    switch reading {
                    case .dua:
                        if let entry = SunnahView.entries.first(where: { $0.id == "new-moon-dua" }) { SunnahArticleView(entry: entry) }
                    case .sighting:
                        IslamArticles.destination(for: "MoonSightingView") ?? AnyView(EmptyView())
                    }
                }
                .sheetDismissToolbar()
            }
            .navigationViewStyle(.stack)
        }
    }

    private var hint: String? {
        guard model.evening != nil else { return nil }
        return model.stage.turnsByFinger ? String(localized: "Drag to look around") : nil
    }

    /// The evening, with the one before and the one after either side of it, and whether it can be seen then.
    private var title: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ARStepButton(isBack: true, label: String(localized: "Previous Evening"), identifier: "arCrescentBack",
                             isThere: model.evenings.indices.contains(model.index - 1)) { model.open(model.index - 1) }

                VStack(spacing: 3) {
                    Text(model.dayText.localizedDigits)
                        .font(.title3.weight(.bold))

                    if let hijri = model.hijriText {
                        Text(hijri.localizedDigits)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)

                ARStepButton(isBack: false, label: String(localized: "Next Evening"), identifier: "arCrescentNext",
                             isThere: model.evenings.indices.contains(model.index + 1)) { model.open(model.index + 1) }
            }

            Text(model.verdict)
                .font(.headline)
                .foregroundStyle(model.evening?.chance.isWorthLooking == true ? settings.accentColor.color : .secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("arCrescentVerdict")
        }
    }

    @ViewBuilder
    private var details: some View {
        if let evening = model.evening {
            let isAfter = evening.lag > 0
            SummaryTileGrid(columns: 2, spacing: 10) {
                ARValueTile(title: String(localized: "Sunset"), value: settings.formatDate(evening.sunset))
                ARValueTile(title: String(localized: "Moonset"), value: settings.formatDate(evening.moonset))
                ARValueTile(title: isAfter ? String(localized: "Stays Up After") : String(localized: "Gone Before"), value: FlightFormat.duration(abs(evening.lag)))
                ARValueTile(title: String(localized: "Age at Sunset"), value: Self.hours(evening.age))
            }

            if let line = model.whereText { ARNote(text: line) }
            ARNote(text: model.place.isEmpty ? String(localized: "Drawn larger than it looks in the sky. Cloud, haze and hills in the west are not counted.")
                   : String(localized: "Worked out for \(model.place), and drawn larger than it looks in the sky. Cloud, haze and hills in the west are not counted."))
        }
    }

    /// The moon's age is told in hours, however many: "28 hours" is how sightings are written down.
    private static func hours(_ interval: TimeInterval) -> String {
        let hours = Int((interval / 3_600).rounded())
        return String(localized: "\(hours) hours")
    }

    @ViewBuilder
    private var panel: some View {
        HStack(spacing: 12) {
            ARPlayButton(isPlaying: model.isPlaying, plays: String(localized: "Play the Evening"), identifier: "arCrescentPlay") { model.togglePlaying() }

            Slider(value: Binding(get: { model.fraction }, set: { model.scrub(to: $0) }), in: 0 ... 1)
                .tint(settings.accentColor.color)
                .accessibilityLabel("Time of the evening")
                .accessibilityValue(settings.formatDate(model.moment))
                .accessibilityIdentifier("arCrescentTime")

            Text(model.isLive ? String(localized: "Now") : settings.formatDate(model.moment))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .fixedSize()
                // Holds the bar's end still while the time runs.
                .frame(minWidth: 66, alignment: .trailing)
                .accessibilityHidden(true)
        }

        // The way back to this moment is there only on the evening itself.
        if model.isHappening, !model.isLive {
            ARCardButtonPair { find(isPaired: true) } second: {
                ARCardButton(title: String(localized: "Back to Now"), systemImage: "arrow.uturn.backward", identifier: "arCrescentNow", isPaired: true) {
                    model.goLive()
                }
            }
        } else {
            find(isPaired: false).fixedSize(horizontal: false, vertical: true)
        }

        // Always said, not behind Details: what this is not, and the one thing that could hurt an eye.
        ARNote(text: String(localized: "Look only once the sun is fully down, above all through binoculars. This shows where to look: the month begins when the crescent is seen (Sahih al-Bukhari 1909)."))

        ARSkyNotes(model: model)
    }

    private func find(isPaired: Bool) -> some View {
        ARCardButton(title: model.evening?.chance.isWorthLooking == true ? String(localized: "Find the Crescent") : String(localized: "Find the Moon"),
                     systemImage: "moon.fill", isOn: model.isSeeking, identifier: "arFindCrescent", isPaired: isPaired) {
            model.seek(!model.isSeeking)
        }
    }
}
#endif

// MARK: - A model: the Kaaba, the Prophet's Mosque, al-Masjid al-Aqsa

private struct ARSiteScreen: View {
    @StateObject private var model: ARSiteModel
    private let settings = Settings.shared

    init(site: HolySite, startsInRoom: Bool) {
        _model = StateObject(wrappedValue: ARSiteModel(site: site, startsInRoom: startsInRoom))
    }

    var body: some View {
        ARScreen(model: model, closeIdentifier: "arSiteClose", hint: hint, needsNorth: false) {
            menu
        } middle: {
            EmptyView()
        } title: {
            EmptyView()
        } details: {
            EmptyView()
        } panel: {
            if let part = model.selected {
                partPanel(part)
            } else {
                panel
            }
        }
    }

    private var hint: String? {
        // With a place's card open, or a day of the Hajj, the view is up against pale stone or sand, where these
        // words cannot be read, and whoever got there has already found out how to move about.
        if !model.isInRoom { return model.selected == nil && model.step == nil ? String(localized: "Drag to turn, pinch to zoom") : nil }
        return model.isPlaced ? String(localized: "Tap to move it. Pinch to resize, twist to turn.") : nil
    }

    @ViewBuilder
    private var menu: some View {
        Toggle(isOn: $model.showsNames) {
            Label("Names", systemImage: "tag")
        }
        // The app's own switch style cannot draw in a menu row.
        .toggleStyle(.automatic)

        if model.hasRing {
            Toggle(isOn: $model.showsTawaf) {
                Label("Tawaf Path", systemImage: "arrow.triangle.2.circlepath")
            }
            .toggleStyle(.automatic)
        }

        Button {
            model.startOver()
        } label: {
            if model.isInRoom {
                Label("Start Over", systemImage: "arrow.counterclockwise")
            } else {
                Label("Reset View", systemImage: "arrow.counterclockwise")
            }
        }
    }

    @ViewBuilder
    private var panel: some View {
        if model.isInRoom {
            if model.isPlaced, !model.steps.isEmpty {
                days
            } else {
                ARPanelTitle(title: model.site.name,
                             detail: model.isPlaced ? model.size.line : String(localized: "Point the phone at the floor or a table."))
            }

            Picker("Size", selection: Binding(get: { model.size.id }, set: { id in
                if let size = model.sizes.first(where: { $0.id == id }) { model.choose(size) }
            })) {
                ForEach(model.sizes) { size in
                    Text(size.title).tag(size.id)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("arSiteSize")

            ARCardButton(title: String(localized: "Back to the Model"), systemImage: "cube", identifier: "arSiteModel") {
                model.setInRoom(false)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            if model.steps.isEmpty {
                ARPanelTitle(title: model.site.name, detail: model.site.about)
            } else {
                days
            }

            // While a day is being read, its words have the card to themselves.
            if model.step == nil, model.canUseCamera, model.trouble != .denied, model.trouble != .restricted {
                ARCardButton(title: String(localized: "See It in Your Room"), systemImage: "arkit", identifier: "arSiteRoom") {
                    model.setInRoom(true)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            if let trouble = model.trouble {
                ARCameraNote(trouble: trouble, instead: String(localized: "the model stays on its own"))
            }
        }
    }

    /// The days of the Hajj, one at a time, with the whole of the way before the first.
    @ViewBuilder
    private var days: some View {
        HStack(spacing: 8) {
            ARStepButton(isBack: true, label: String(localized: "Previous Day"), identifier: "arHajjBack", isThere: model.canStep(-1)) { model.goStep(-1) }

            VStack(spacing: 3) {
                Text(model.step?.name ?? model.site.name)
                    .font(.title3.weight(.bold))

                Text((model.step?.day ?? String(localized: "8 to 13 Dhul-Hijjah")).localizedDigits)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("arHajjDay")

            ARStepButton(isBack: false, label: String(localized: "Next Day"), identifier: "arHajjNext", isThere: model.canStep(1)) { model.goStep(1) }
        }

        Text((model.step?.detail ?? model.site.about).localizedDigits)
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)

        if let source = model.step?.source {
            Text(source.localizedDigits)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func partPanel(_ part: SitePartInfo) -> some View {
        Group {
            HStack(alignment: .top, spacing: 10) {
                Text(part.name)
                    .font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Button {
                    settings.hapticFeedback()
                    model.selected = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.1)))
                        // A finger's worth to press, whatever the circle's size.
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(-7)
                .accessibilityLabel("Done")
                .accessibilityIdentifier("arSitePartDone")
            }

            Text(part.detail)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            if let source = part.source {
                Text(source)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
#endif
