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
        // The kinds Proofs & Dawah brought (FigureProofKinds.swift, FigureNature.swift).
        case dominoes(FigureDominoes)
        case grid(FigureGrid)
        case dial(FigureDial)
        case reach(FigureReach)
        case nature(FigureNature)
        // The kinds of the second round (FigureKindsMore.swift, FigureDrawings.swift).
        case ask(FigureAsk)
        case cycle(FigureCycle)
        case stack(FigureStack)
        case overlap(FigureOverlap)
        case between(FigureBetween)
        case years(FigureYears)
        case share(FigureShare)
        case bands(FigureBands)
        case plans(FigurePlans)
        case sides(FigureSides)
        case links(FigureLinks)
        case split(FigureSplit)
        case pairs(FigurePairs)
        case mentions(FigureMentions)
        case drawing(FigureDrawing)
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
        case .dominoes: return "rectangle.split.3x1"
        case .grid: return "checklist"
        case .dial: return "dial.medium"
        case .reach: return "circle.circle"
        case .nature: return "globe.europe.africa"
        case .ask: return "arrow.triangle.branch"
        case .cycle: return "arrow.triangle.2.circlepath"
        case .stack: return "square.stack.3d.up"
        case .overlap: return "circlebadge.2"
        case .between: return "arrow.left.and.right"
        case .years: return "calendar"
        case .share: return "chart.pie"
        case .bands: return "ruler"
        case .plans: return "squareshape.split.2x2"
        case .sides: return "arrow.left.arrow.right"
        case .links: return "link"
        case .split: return "list.bullet.indent"
        case .pairs: return "arrow.right.square"
        case .mentions: return "chart.bar"
        case .drawing: return "scribble.variable"
        }
    }
}

enum ArticleFigures {
    static let all: [String: ArticleFigure] = {
        var all: [String: ArticleFigure] = [:]
        for part in [stories, people, scripture, practice, proofs, signs, creation] + [moreBelief, moreFaiths, moreMiracles, morePeople, moreScripture, moreSigns, moreStories, moreWorship, sunnahFigures] { all.merge(part) { _, new in new } }
        return all
    }()
}

/// The kinds of the second round, apart so neither switch is a view too deep to type-check quickly.
private struct ArticleFigureDrawingMore: View {
    let kind: ArticleFigure.Kind

    var body: some View {
        switch kind {
        case .ask(let ask): FigureAskView(ask: ask)
        case .cycle(let cycle): FigureCycleView(cycle: cycle)
        case .stack(let stack): FigureStackView(stack: stack)
        case .overlap(let overlap): FigureOverlapView(overlap: overlap)
        case .between(let between): FigureBetweenView(between: between)
        case .years(let years): FigureYearsView(years: years)
        case .share(let share): FigureShareView(share: share)
        case .bands(let bands): FigureBandsView(bands: bands)
        case .plans(let plans): FigurePlansView(plans: plans)
        case .sides(let sides): FigureSidesView(sides: sides)
        case .links(let links): FigureLinksView(links: links)
        case .split(let split): FigureSplitView(split: split)
        case .pairs(let pairs): FigurePairsView(pairs: pairs)
        case .mentions(let mentions): FigureMentionsView(mentions: mentions)
        case .drawing(let drawing): FigureDrawingView(drawing: drawing)
        default: EmptyView()
        }
    }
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
        case .dominoes(let dominoes): FigureDominoesView(dominoes: dominoes)
        case .grid(let grid): FigureGridView(grid: grid)
        case .dial(let dial): FigureDialView(dial: dial)
        case .reach(let reach): FigureReachView(reach: reach)
        case .nature(let nature): FigureNatureView(nature: nature)
        default: ArticleFigureDrawingMore(kind: kind)
        }
    }
}
#endif
