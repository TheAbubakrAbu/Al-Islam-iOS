import SwiftUI

#if os(iOS)
// The figures of the articles: every picture, map and chart an article's `.figure("key")` or
// `ArticleFigureCard("key")` names, written once here as data and drawn by its kind. Nothing here draws a
// prophet, a Companion, an angel or anything unseen: a figure is places, dates, counts and objects. A date
// or a lineage the scholars differ over says so in its note.

struct ArticleFigure {
    enum Kind {
        case map(FigureMap)
        case lives(FigureLives)
        case ring(FigureRing)
        case kin(FigureKin)
        case steps(FigureSteps)
        case bars(FigureBars)
        case dots(FigureDots)
        /// A drawing of its own (`FigureSpecialView`).
        case special(FigureSpecial)
    }

    let title: String
    var note = ""
    let kind: Kind

    init(_ title: String, note: String = "", _ kind: Kind) {
        self.title = title; self.note = note; self.kind = kind
    }

    var symbol: String {
        switch kind {
        case .map: return "map"
        case .lives: return "calendar.day.timeline.left"
        case .ring: return "clock"
        case .kin: return "point.3.connected.trianglepath.dotted"
        case .steps: return "list.number"
        case .bars: return "chart.bar.xaxis"
        case .dots: return "circle.grid.3x3.fill"
        case .special: return "scribble.variable"
        }
    }
}

enum ArticleFigures {
    static let all: [String: ArticleFigure] = {
        var all: [String: ArticleFigure] = [:]
        for part in [stories, people, scripture, practice] { all.merge(part) { _, new in new } }
        return all
    }()
}

/// A figure's drawing alone, without its card.
struct ArticleFigureDrawing: View {
    let kind: ArticleFigure.Kind
    let accent: Color

    var body: some View {
        switch kind {
        case .map(let map): FigureMapView(map: map)
        case .lives(let lives): FigureLivesView(lives: lives)
        case .ring(let ring): FigureRingView(ring: ring)
        case .kin(let kin): FigureKinView(kin: kin, accent: accent)
        case .steps(let steps): FigureStepsView(steps: steps)
        case .bars(let bars): FigureBarsView(bars: bars)
        case .dots(let dots): FigureDotsView(dots: dots)
        case .special(let special): FigureSpecialView(special: special)
        }
    }
}
#endif
