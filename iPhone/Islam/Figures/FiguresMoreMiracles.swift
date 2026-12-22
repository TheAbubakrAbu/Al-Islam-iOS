import SwiftUI

#if os(iOS)
// Figures for the miracles of the Quran that had none: the plain science each page speaks of, with its limits said. What an
// ayah means rests with the scholars of tafsir; a note keeps the two apart where a reader could join them too quickly.
extension ArticleFigures {
    static let moreMiracles: [String: ArticleFigure] = [
        // The body
        "ageMemory": ArticleFigure("The older, the more", note: "People in the United States with Alzheimer\u{2019}s dementia, by age (Alzheimer\u{2019}s Association, 2022). Even past 85, two in three do not have it.", .bars(FigureBars(bars: [
            .init("65 to 74", 5, "5% of them", 5), .init("75 to 84", 13.1, "13%", 2), .init("85 and older", 33.2, "33%", 0)]))),
        "brainMap": ArticleFigure("Which part does what", note: "The broad map only: every task calls on many parts at once.", .drawing(.brainMap)),
        "nerveCells": ArticleFigure("How many nerve cells", note: "The Quran speaks of hearts that reason (22:46). What that means is for the scholars of tafsir, not for this count.", .bars(FigureBars(bars: [
            .init("The brain", 86_000, "about 86 billion", 4), .init("The gut", 300, "hundreds of millions", 2), .init("The heart", 0.04, "about 40,000", 0)]))),
        "fearRound": ArticleFigure("Fear, round and round", note: "The heart is pushed by the brain, and its beat is felt by the brain again.", .cycle(FigureCycle(stages: [
            .init("exclamationmark.triangle.fill", "A fright", "Seen or heard", 0), .init("bell.fill", "The alarm", "The brain raises it", 4), .init("drop.fill", "Adrenaline", "Poured into the blood", 2), .init("heart.fill", "A racing heart", "Its beat reaches the brain", 6)], center: "In seconds"))),
        "bedTurns": ArticleFigure("Turned through a day", note: "A common rule of nursing is about every two hours: twelve turns a day. \u{201C}And We turned them to the right and to the left\u{201D} (Quran 18:18).", .dots(FigureDots(groups: (0 ..< 12).map { .init("", 1, $0 % 2 == 0 ? 1 : 2) }, across: 12, legend: [("Onto the right side", 1), ("Onto the left", 2)]))),
        "jawOrder": ArticleFigure("In the jaw, bone first", note: "The days as the article gives them, for the jaw. Elsewhere bone and muscle grow side by side.", .stack(FigureStack(shape: .wall, levels: [
            .init("A bar of cartilage", "The bone forms beside it", says: "first", paint: 7), .init("The first true bone", "In the jaw", says: "day 41", paint: 2), .init("The muscles attach", "Three days after", says: "day 44", paint: 0)]))),
        "embryoStages": ArticleFigure("The stages Allah names", note: "Quran 23:14. The ayah gives their order and no number of days.", .stack(FigureStack(shape: .wall, levels: [
            .init("A drop", "Nutfah", says: "1", paint: 3), .init("A clinging thing", "\u{2018}Alaqah: also a leech, also clotted blood", says: "2", paint: 0), .init("A chewed lump", "Mudghah", says: "3", paint: 6), .init("Bones", says: "4", paint: 7), .init("Flesh over them", says: "5", paint: 2), .init("Another creation", "\u{201C}So blessed is Allah, the best of creators\u{201D}", says: "6", paint: 5)]))),
        "secondYear": ArticleFigure("What milk gives in the second year", note: "By the World Health Organization, which advises breastfeeding to two years and beyond. \u{201C}Two complete years\u{201D} (Quran 2:233).", .share(FigureShare(parts: [
            .init("Mother\u{2019}s milk", 1, "a third of the energy", 6), .init("Other food", 2, "the rest", 5)]))),
        "lossCauses": ArticleFigure("Why pregnancies are lost early", note: "Half or more, by most studies. Stress has been studied as one cause among many; a loss is very rarely anything a mother did.", .share(FigureShare(parts: [
            .init("An extra or a missing chromosome", 50, "about half", 4), .init("Other causes, and causes unknown", 50, "the rest", 7)]))),
        "eyeCut": ArticleFigure("Where a cataract is", note: "Of Ya\u{2018}qub: his eyes became white from grief (Quran 12:84). The ayah does not name an illness.", .drawing(.eyeCut)),
        "flashBlind": ArticleFigure("Blinded by a flash", note: "\u{201C}The lightning almost snatches away their sight\u{201D} (Quran 2:20). For most the sight comes back.", .stack(FigureStack(shape: .wall, levels: [
            .init("A flash", "Far brighter than the eye is set for", says: "1", paint: 2), .init("The retina is bleached", "Its light-catching pigment is used up", says: "2", paint: 0), .init("Nothing is seen", "For seconds, or for minutes", says: "3", paint: 7)]))),
        "whiteHair": ArticleFigure("How stress can whiten hair", note: "Shown in mice in 2020. A hair already grown does not change, so it is the next one that comes in white.", .stack(FigureStack(shape: .wall, levels: [
            .init("Great stress", "The alarm nerves fire", says: "1", paint: 0), .init("The root\u{2019}s colour cells", "They wake all at once and are used up", says: "2", paint: 4), .init("The next hair", "It grows without colour", says: "3", paint: 7)]))),
        "boneSignal": ArticleFigure("A message from the bones", note: "Reported in male mice in 2011; two later studies in mice did not find it. In people it is unsettled.", .cycle(FigureCycle(stages: [
            .init("cube.fill", "Bone", "Makes the hormone osteocalcin", 7), .init("drop.fill", "Blood", "Carries it", 0), .init("bolt.fill", "Testes", "Make more testosterone", 3)], center: "Osteocalcin", turns: true))),
        "fuelStores": ArticleFigure("How long each fuel lasts", note: "In hard, steady effort. The body burns a mixture, and the share of fat grows with the hours.", .stack(FigureStack(levels: [
            .init("Ready in the muscle", "A sprint", says: "10 sec", paint: 0), .init("Stored sugar", "In muscle and liver", says: "2 hours", paint: 2), .init("Fat", "The slowest, and the largest store", says: "days", paint: 5)]))),
        "fastHours": ArticleFigure("A day without food", note: "Roughly, and it varies. The Nobel Prize of 2016 was for how cells break down and reuse their own parts, found in yeast; hunger is one thing that sets it off.", .lives(FigureLives(from: 0, to: 24, ticks: [0, 6, 12, 18, 24], rows: [
            .init("Living on the last meal", 0, 4, 2, when: "to about 4 hours"), .init("On sugar stored in the liver", 4, 16, 0, when: "to about 16"), .init("More and more on fat", 12, 24, 5, when: "from about 12", fades: true)], era: ""))),

        // What lives
        "waysToSpeak": ArticleFigure("More than one way to speak", note: "\u{201C}But you do not understand their [way of] exalting\u{201D} (Quran 17:44).", .split(FigureSplit(root: "How creatures tell one another", branches: [
            .init("By sound", "", ["Birdsong", "The songs of whales"], 3), .init("By movement", "", ["A honeybee\u{2019}s dance, which points to the flowers"], 2), .init("By scent", "", ["An ant\u{2019}s trail", "A marked border"], 5)]))),
        "antNest": ArticleFigure("Who is who in the nest", note: "In most kinds. Some have males without wings, which stay inside. The ant that warned the rest is spoken of in the feminine (Quran 27:18), as the word namlah is for either sex.", .grid(FigureGrid(columns: ["Queen", "Male", "Worker"], rows: [
            .init("Female", [true, false, true]), .init("Has wings at first", [true, true, false]), .init("Lays the eggs of the nest", [true, false, false]), .init("Goes out for food", [false, false, true])]))),
        "nationsLikeYou": ArticleFigure("Nations like you", note: "\u{201C}There is no creature on [or within] the earth or bird that flies with its wings except [that they are] communities like you\u{201D} (Quran 6:38).", .split(FigureSplit(root: "Living together", branches: [
            .init("Families", "", ["Elephants, led by the oldest mother", "Wolves, by the parents"], 1), .init("Flocks", "", ["Geese in their lines", "Starlings, turning as one"], 3), .init("Colonies", "", ["Penguins", "Bats", "Honeybees"], 2)]))),
        "crowGathering": ArticleFigure("When crows find their dead", note: "Those who study it read it as learning what is dangerous. The crow of the Quran was sent to show a man how to bury (5:31).", .stack(FigureStack(shape: .wall, levels: [
            .init("One finds it", "And calls out", says: "1", paint: 7), .init("Others come", "They gather and call together", says: "2", paint: 4), .init("They keep away", "From that place, for days", says: "3", paint: 0)]))),
        "flyMeal": ArticleFigure("How a housefly eats", note: "It has no mouth for biting, only for sponging up. \u{201C}And if the fly should steal away from them a [tiny] thing, they could not recover it from him\u{201D} (Quran 22:73).", .stack(FigureStack(shape: .wall, levels: [
            .init("It lands", says: "1", paint: 7), .init("It lets out a drop", "With enzymes that break food down", says: "2", paint: 2), .init("The food turns to liquid", says: "3", paint: 0), .init("It is drawn up", "Changed already", says: "4", paint: 4)]))),
        "spiderWeb": ArticleFigure("The parts of a web", note: "Weight for weight the silk is strong; it is the house that is weak. \u{201C}And indeed, the weakest of homes is the home of the spider\u{201D} (Quran 29:41).", .drawing(.spiderWeb)),
        "honeyMade": ArticleFigure("Why little can grow in honey", note: "So much sugar and so little water dries microbes out, and honey is acid too. \u{201C}In which there is healing for people\u{201D} (Quran 16:69).", .share(FigureShare(parts: [
            .init("Sugars", 80, "about 80%", 2), .init("Water", 17, "about 17%", 3), .init("All the rest", 3, "about 3%", 5)]))),
        "milkBlood": ArticleFigure("The blood behind one litre", note: "In a dairy cow, about 400 to 500 litres of blood pass through the udder for each litre of milk. \u{201C}We give you drink from what is in their bellies\u{201D} (Quran 16:66).", .bars(FigureBars(bars: [
            .init("Blood that passes through", 450, "400 to 500 litres", 0), .init("Milk that is made", 1, "1 litre", 7)]))),
        "nightShift": ArticleFigure("Who is out, and when", note: "Drawn for one spring day. Many keep to more than one of these.", .ring(FigureRing(kind: .day, parts: [
            .init("By day", FigureRing.hour(7), FigureRing.hour(17), 2, "Most birds, bees, squirrels"), .init("At dusk", FigureRing.hour(17.5), FigureRing.hour(20), 0, "Deer, rabbits"), .init("By night", FigureRing.hour(20.5), FigureRing.hour(28), 4, "Owls, bats, hedgehogs"), .init("At dawn", FigureRing.hour(28.5), FigureRing.hour(30.5), 6, "Deer and rabbits again")], center: "Awake"))),

        // What grows
        "gardenMentions": ArticleFigure("Where the Quran speaks of a garden", note: "Ayahs that say jannah, garden: the Garden of the next life for the most part, and some of this one\u{2019}s.", .mentions(FigureMentions("paradise", 5))),
        "leafWater": ArticleFigure("Yellow from either side", note: "A drying wind acts like too little water. \u{201C}Then it dries and you see it turned yellow\u{201D} (Quran 57:20).", .between(FigureBetween(rows: [
            .init("The roots", "Dry", "Moist, with air", "Drowned, no air"), .init("The leaves", "Yellow, then brown", "Green", "Yellow and limp")], less: "Too little water", middle: "Enough", more: "Too much water"))),
        "windAndBee": ArticleFigure("A wind that stops the bees", note: "As the article gives them. Many trees and most grasses are pollinated by the wind itself.", .bars(FigureBars(bars: [
            .init("A honeybee flying empty", 18, "18 mph", 2), .init("A honeybee with a load", 15, "15 mph", 2), .init("The wind that keeps it home", 12, "above 12 mph", 7)]))),
        "iceGrows": ArticleFigure("Water takes more room as ice", note: "Ice between the cells also draws water out of them, which kills as surely as bursting.", .bars(FigureBars(bars: [
            .init("Water", 100, "100 litres", 3), .init("The same water, frozen", 109, "109 litres", 7)]))),
        "nitrogenRound": ArticleFigure("The round of nitrogen", note: "Lightning fixes a small part of it; the bacteria of the soil fix far more.", .cycle(FigureCycle(stages: [
            .init("cloud.bolt.fill", "Taken from air", "By lightning, and by soil bacteria", 3), .init("square.stack.3d.up.fill", "Into the soil", "As nitrates", 2), .init("leaf.fill", "Into plants", "And into what eats them", 5), .init("arrow.down.circle.fill", "Back to soil", "When they die and rot", 0), .init("wind", "Back to air", "Bacteria set it free", 7)], center: "Nitrogen"))),
        "lifeRound": ArticleFigure("The living from the dead", note: "\u{201C}He brings the living out of the dead and brings the dead out of the living\u{201D} (Quran 30:19).", .cycle(FigureCycle(stages: [
            .init("leaf.fill", "A plant grows", "From what is in the soil", 5), .init("fork.knife", "It is eaten", "And becomes a body", 2), .init("moon.zzz.fill", "It dies", "Plant or creature", 7), .init("arrow.triangle.2.circlepath", "It decays", "Fungi and bacteria free what it held", 0)], center: "Nothing is lost"))),

        // The ground, the sky and matter
        "coalLayers": ArticleFigure("How coal is made", note: "Over millions of years. The thickness of the layers is not to scale.", .drawing(.coalLayers)),
        "slopeSlide": ArticleFigure("A slope lets go", note: "Rock slides as well as sand, most often after heavy rain or an earthquake.", .drawing(.slopeSlide)),
        "soilRound": ArticleFigure("How the ground lifts a road", .cycle(FigureCycle(stages: [
            .init("cloud.rain.fill", "Rain", "Clay drinks it in", 3), .init("arrow.up", "The soil swells", "And lifts the road", 2), .init("sun.max.fill", "It dries", "The soil shrinks back", 0), .init("circle.dashed", "A hollow", "The road sinks into a pothole", 7)], center: "Wet and dry"))),
        "rockColours": ArticleFigure("What paints a mountain", note: "The colours of the streaked mountain in Peru. \u{201C}And in the mountains are tracts, white and red of varying shades\u{201D} (Quran 35:27).", .stack(FigureStack(shape: .wall, levels: [
            .init("Red", "Iron that has rusted", paint: 0), .init("Gold", "Iron joined with sulphur", paint: 2), .init("Green", "Chlorite, a soft clay-like mineral", paint: 5), .init("White", "Quartz and limestone", paint: 7)]))),
        "greenArabia": ArticleFigure("When Arabia was green", note: "From cave stone and old lake beds in the south. No one knows the years in which \u{2018}Ad lived, so none are drawn.", .lives(FigureLives(from: -10_000, to: 2_100, ticks: [-10_000, -6_000, -2_000, 2_000], rows: [
            .init("Rains, lakes and grass", -8_000, -3_500, 5, when: "about 10,000 to 5,500 years ago"), .init("Desert, as now", -3_500, 2_025, 2, when: "since then")], era: "CE"))),
        "fireWhirl": ArticleFigure("How fire begins to turn", note: "\u{201C}And it is hit by a whirlwind containing fire and is burned\u{201D} (Quran 2:266).", .drawing(.fireWhirl)),
        "soundScale": ArticleFigure("From talk to harm", note: "Every ten decibels is ten times the power, so the last is trillions of times the first. In a blast the pressure itself does the harm.", .bars(FigureBars(bars: [
            .init("People talking", 60, "60 decibels", 5), .init("Where it begins to hurt", 130, "120 to 140", 2), .init("Where a blast can tear the lungs", 190, "about 190 and above", 0)]))),
        "cosmicWeb": ArticleFigure("The web of the galaxies", note: "Drawn after maps of the sky, not to scale; each point stands for many galaxies.", .drawing(.cosmicWeb)),
        "mirrorMatter": ArticleFigure("Each with its opposite", note: "The bars are the masses, equal in each pair. When the two meet, both are gone in a flash of light. \u{201C}And of all things We created two mates\u{201D} (Quran 51:49).", .sides(FigureSides(left: "Matter", right: "Antimatter", rows: [
            .init("the same mass", 1, "Electron, negative", 1, "Positron, positive"), .init("the same mass", 1, "Proton, positive", 1, "Antiproton, negative"), .init("the same mass", 1, "Quark", 1, "Antiquark")], leftPaint: 3, rightPaint: 0))),
    ]
}
#endif
