import SwiftUI

#if os(iOS)
extension ArticleFigures {
    /// A window on the lands the prophets' stories are told of.
    private static func lands(_ places: [FigureMap.Place], routes: [FigureMap.Route] = [], regions: [FigureMap.Region] = [], west: Double = 28, east: Double = 56, north: Double = 40, south: Double = 12) -> ArticleFigure.Kind {
        .map(FigureMap(west: west, east: east, north: north, south: south, places: places, routes: routes, regions: regions))
    }

    static let stories: [String: ArticleFigure] = [
        "prophetTree": ArticleFigure("The prophets as one family", note: "A dotted line leaves generations out. The rest of the twenty-five are not drawn, because their lineage is only reported by historians and not established.", .kin(prophetTree)),
        "ibrahimTree": ArticleFigure("Two sons, two lines", note: "From Ismāʿīl came one prophet, the last of them. From Isḥāq came the prophets of Banī Isrāʾīl. A dotted line leaves generations out.", .kin(FigureKin(people: [
            .init("ibrahim", "Ibrāhīm", row: 0, x: 0.5, paint: 0),
            .init("ismail", "Ismāʿīl", row: 1, x: 0.24, of: ["ibrahim"], paint: 1, note: "son of Ḥajar"), .init("ishaq", "Isḥāq", row: 1, x: 0.74, of: ["ibrahim"], paint: 3, note: "son of Sārah"),
            .init("yaqub", "Yaʿqūb", row: 2, x: 0.74, of: ["ishaq"], paint: 3),
            .init("yusuf", "Yūsuf", row: 3, x: 0.52, of: ["yaqub"], paint: 3), .init("others", "Mūsā, Dāwūd, ʿĪsā", row: 3, x: 0.82, of: ["yaqub"], paint: 3, note: "and others", far: true),
            .init("muhammad", "Muḥammad \u{FDFA}", row: 3, x: 0.2, of: ["ismail"], paint: 1, far: true),
        ]))),
        "imranTree": ArticleFigure("The family of ʿImrān", note: "Yaḥyā and ʿĪsā were cousins through their mothers\u{2019} side, as the hadith of the night journey calls them (Ṣaḥīḥ al-Bukhārī 3430).", .kin(FigureKin(people: [
            .init("imran", "ʿImrān", row: 0, x: 0.34), .init("wife", "His wife", row: 0, x: 0.66),
            .init("maryam", "Maryam", row: 1, x: 0.7, of: ["imran", "wife"], paint: 6), .init("zakariyya", "Zakariyyā", row: 1, x: 0.24, paint: 1, note: "her guardian"),
            .init("yahya", "Yaḥyā", row: 2, x: 0.24, of: ["zakariyya"], paint: 1), .init("isa", "ʿĪsā", row: 2, x: 0.7, of: ["maryam"], paint: 3, note: "no father"),
        ], couples: [("imran", "wife")]))),
        "nationsMap": ArticleFigure("Where the nations lived", note: "Al-Ḥijr is certain: its carved houses still stand. The others are where the historians place them.", lands([
            .init("Al-Ḥijr", 26.79, 37.95, .right, "Thamūd, the people of Ṣāliḥ"), .init("Madyan", 28.49, 35.01, .right, "The people of Shuʿayb, by the Gulf of ʿAqabah"),
            .init("Makkah", 21.4225, 39.826, .right, "The House Ibrāhīm and Ismāʿīl raised", mark: .kaabah), .init("Dead Sea", 31.4, 35.5, .right, "The towns of Lūṭ, the historians say", mark: .unsure),
            .init("Maʾrib", 15.42, 45.34, .above, "Sabaʾ, with its dam and two gardens"), .init("Memphis", 29.85, 31.25, .below, "Pharaoh\u{2019}s Egypt"),
        ], regions: [.init(name: "ʿĀd", latitude: 18.3, longitude: 50, reach: 3.2, paint: 2, note: "The people of Hūd, in the winding dunes"), .init(name: "Nūḥ", latitude: 32.4, longitude: 45, reach: 3, paint: 3, note: "His people lived in Iraq, the historians say"), .init(name: "Thamūd", latitude: 25.2, longitude: 41.4, reach: 2.4, paint: 0, note: "The people of Ṣāliḥ, who carved the mountains")])),
        "nationsBars": ArticleFigure("How often each people is named", note: "Counted by name in the Quran. Pharaoh is named most, and of the peoples themselves, Thamūd and ʿĀd.", .bars(FigureBars(bars: [
            .init("Pharaoh", 74, "74 times", 0), .init("Thamūd", 26, "26 times", 2), .init("ʿĀd", 24, "24 times", 2), .init("Madyan", 10, "10 times", 1), .init("Sabaʾ", 2, "2 times", 1),
        ]))),
        "nuhMap": ArticleFigure("The mountain of the Ark", note: "The Quran names the mountain: al-Jūdī (11:44). Many of the early scholars placed it near the Tigris in the north of Iraq, by the island of Ibn ʿUmar.", lands([
            .init("Al-Jūdī", 37.37, 42.34, .above, "Where the Ark came to rest", mark: .peak), .init("Mosul", 36.34, 43.13, .right), .init("Kūfah", 32.03, 44.4, .right, "Historians place Nūḥ\u{2019}s people in Iraq"),
        ], regions: [.init(name: "Nūḥ\u{2019}s people", latitude: 33.4, longitude: 43.4, reach: 2.6, paint: 3)], west: 34, east: 52, north: 41, south: 28)),
        "nuhYears": ArticleFigure("950 years of calling", note: "A thousand years less fifty (29:14). Each dot is ten years; the last row is the fifty he did not reach.", .dots(FigureDots(groups: [.init("Decades he called them", 95, 3), .init("Short of a thousand years", 5, 7)], across: 20))),
        "hudMap": ArticleFigure("The dunes of ʿĀd", note: "Al-Aḥqāf means long, winding dunes (46:21). The early scholars place them in the south of Arabia, between Oman and Ḥaḍramawt.", lands([
            .init("Ḥaḍramawt", 15.95, 48.8, .below), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah), .init("Ṣanʿāʾ", 15.354, 44.207, .left),
        ], regions: [.init(name: "Al-Aḥqāf", latitude: 18.6, longitude: 50.6, reach: 3.6, paint: 2)], west: 36, east: 60, north: 27, south: 11)),
        "hudWind": ArticleFigure("Seven nights and eight days", note: "The wind blew over them without a pause (69:7): eight days with the seven nights between them.", .dots(FigureDots(groups: [.init("Days", 8, 2), .init("Nights", 7, 4)], across: 8, apart: true))),
        "salihMap": ArticleFigure("Al-Ḥijr, on the road north", note: "The Prophet \u{FDFA} passed it with his army on the way to Tabūk and told them not to enter except weeping (Ṣaḥīḥ al-Bukhārī 433).", lands([
            .init("Al-Ḥijr", 26.79, 37.95, .right, "The rock-cut houses of Thamūd"), .init("Madinah", 24.467, 39.611, .right), .init("Tabūk", 28.383, 36.566, .left, "Reached in 9 AH"), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ], routes: [.init(points: [24.467, 39.611, 25.6, 38.7, 26.79, 37.95, 27.6, 37.2, 28.38, 36.57], paint: 1, name: "The road to Tabūk")], west: 33, east: 46, north: 31, south: 20)),
        "salihDays": ArticleFigure("The she-camel\u{2019}s turn", note: "She had a day at the water and they had a day (26:155). After they killed her they were given three days (11:65).", .steps(FigureSteps(steps: [
            .init("drop.fill", "Her day", "The water is hers", paint: 1), .init("person.3.fill", "Their day", "The water is theirs", paint: 3), .init("xmark.octagon.fill", "The deed", "They hamstring her", paint: 0), .init("3.circle.fill", "Three days", "Enjoy yourselves in your homes", paint: 2), .init("waveform.path", "The shriek", "By morning they lay still", paint: 7), .init("checkmark.seal.fill", "Saved", "Ṣāliḥ and the believers", paint: 5),
        ]))),
        "shuaybMap": ArticleFigure("Madyan, by the Gulf of ʿAqabah", note: "The land Mūsā later fled to. Its people cheated in the measure and the scale on a road of trade.", lands([
            .init("Madyan", 28.49, 35.01, .right, "The people of Shuʿayb"), .init("Al-Ḥijr", 26.79, 37.95, .right), .init("Aylah", 29.53, 35.0, .above), .init("Memphis", 29.85, 31.25, .below),
        ], routes: [.init(points: [24.4, 39.4, 26.79, 37.95, 28.49, 35.4, 29.6, 35.1, 31.4, 35.7], paint: 2, name: "The caravan road", dashed: true)], west: 29, east: 43, north: 33, south: 23)),
        "ibrahimMap": ArticleFigure("The journeys of Ibrāhīm", note: "The Quran tells of his leaving his people for the blessed land, and of the valley of Makkah. That he began in Iraq, came by Ḥarrān and entered Egypt is from the historians and, for the tyrant king, Ṣaḥīḥ al-Bukhārī 3358.", lands([
            .init("Iraq", 31.6, 45.6, .right, "His people, the historians say", mark: .unsure), .init("Ḥarrān", 36.865, 39.03, .above, "On his road, the historians say", mark: .unsure), .init("Al-Khalīl", 31.529, 35.095, .right, "The blessed land"), .init("Egypt", 30.1, 31.3, .below, "He passed through with Sārah"), .init("Makkah", 21.4225, 39.826, .right, "Where he left Hājar and Ismāʿīl, and built the House", mark: .kaabah),
        ], routes: [.init(points: [31.6, 45.6, 34.6, 42.4, 36.7, 39.4, 34.4, 36.9, 31.7, 35.2], paint: 0), .init(points: [31.4, 34.9, 31, 33, 30.1, 31.4], paint: 2, dashed: true), .init(points: [31.3, 35.3, 28, 36.8, 24.6, 38.9, 21.6, 39.75], paint: 1)])),
        "lutMap": ArticleFigure("The towns by the Dead Sea", note: "The Quran says travellers still pass by them, morning and night (37:137-138). The historians place them by the Dead Sea, the lowest ground on earth.", .map(FigureMap(west: 33, east: 38, north: 33.4, south: 29.4, places: [
            .init("The towns of Lūṭ", 31.2, 35.5, .right, "The historians\u{2019} place for them", mark: .unsure), .init("Jerusalem", 31.778, 35.236, .left), .init("Al-Khalīl", 31.529, 35.095, .left, "Ibrāhīm\u{2019}s home, where the angels came first"), .init("Damascus", 33.2, 36.29, .right),
        ], scale: 100))),
        "kabahPlan": ArticleFigure("The House from above", note: "Its four corners point close to north, south, east and west. The curved wall marks the part Quraysh left out when they rebuilt it (Ṣaḥīḥ al-Bukhārī 1586).", .special(.tawaf)),
        "saiHajar": ArticleFigure("The seven runs of Ḥajar", note: "She ran between the two hills looking for help for her child. The Prophet \u{FDFA} said: that is why people walk between them (Ṣaḥīḥ al-Bukhārī 3364).", .special(.sai)),
        "yaqubMap": ArticleFigure("From Canaan to Egypt", note: "The family of Yaʿqūb came out of the desert to Yūsuf (12:100). The road is drawn where caravans went.", lands([
            .init("The land of Yaʿqūb", 31.53, 35.095, .right, "Where Yūsuf was thrown in the well"), .init("Egypt", 30.0, 31.25, .below, "Where he was sold, and where he ruled over its stores"),
        ], routes: [.init(points: [31.5, 35.0, 31.2, 34, 31, 32.8, 30.2, 31.4], paint: 1)], west: 28, east: 39, north: 34, south: 26)),
        "yusufYears": ArticleFigure("The years of the king\u{2019}s dream", note: "Seven years of steady crops, seven hard ones that eat what was stored, then a year of rain (12:47-49).", .lives(FigureLives(from: 0, to: 15, ticks: [0, 7, 14], rows: [
            .init("Plenty: store it in the ear", 0, 7, 5, when: "7 years"), .init("Drought: live from the stores", 7, 14, 2, when: "7 years"), .init("Rain, and pressing", 14, 15, 3, when: "1 year"),
        ], era: ""))),
        "yusufSteps": ArticleFigure("From the well to the throne", .steps(FigureSteps(steps: [
            .init("moon.stars.fill", "The dream", "Eleven stars, the sun and the moon", paint: 4), .init("circle.dotted", "The well", "Thrown in by his brothers", paint: 7), .init("house.fill", "The house", "Sold in Egypt, tempted, and he refuses", paint: 0), .init("lock.fill", "The prison", "Some years, calling to tawḥīd", paint: 7), .init("shippingbox.fill", "The stores", "Trusted with the land\u{2019}s grain", paint: 2), .init("person.3.fill", "The family", "He forgives, and the dream comes true", paint: 5),
        ]))),
        "yunusMap": ArticleFigure("Nineveh, his city", note: "Historians and mufassirūn place his people at Nineveh, by today\u{2019}s Mosul. The Quran names neither the city nor the sea he sailed.", lands([
            .init("Nineveh", 36.36, 43.15, .right, "A hundred thousand people or more (37:147)"), .init("Jerusalem", 31.778, 35.236, .right), .init("Damascus", 33.51, 36.29, .right),
        ], west: 29, east: 50, north: 41, south: 28)),
        "yunusSteps": ArticleFigure("Three darknesses, one call", note: "The night, the sea and the belly of the fish, as Ibn Masʿūd and others explained 21:87.", .steps(FigureSteps(steps: [
            .init("moon.fill", "The night", paint: 4), .init("water.waves", "The sea", paint: 3), .init("circle.fill", "The fish", paint: 7),
        ], numbered: false))),
        "musaMap": ArticleFigure("Mūsā: Egypt, Madyan and Sinai", note: "The place where the sea parted is not named in the Quran or the Sunnah, so the map does not mark it.", lands([
            .init("Egypt", 29.85, 31.25, .left, "Born under Pharaoh, and raised in his house"), .init("Madyan", 28.49, 35.01, .right, "Eight or ten years with the righteous old man"), .init("The Mount", 28.54, 33.975, .below, "Aṭ-Ṭūr, where Allah spoke to him", mark: .peak), .init("The Holy Land", 31.78, 35.236, .right, "They refused to enter, and wandered forty years"),
        ], routes: [.init(points: [29.9, 31.4, 29.7, 33, 29.3, 34.6, 28.6, 35], paint: 0, name: "His flight"), .init(points: [28.4, 34.9, 28.3, 34.4, 28.45, 34.05], paint: 2, name: "The way back")], regions: [.init(name: "", latitude: 29.9, longitude: 33.9, reach: 1.2, paint: 2)], west: 29, east: 39, north: 33.4, south: 26)),
        "musaSigns": ArticleFigure("The nine clear signs", note: "Mūsā was given nine clear signs (17:101). These are the ones named in 7:107-108 and 7:130-133, as Ibn ʿAbbās and others counted them.", .steps(FigureSteps(steps: [
            .init("wand.and.rays", "The staff", paint: 2), .init("hand.raised.fill", "The white hand", paint: 3), .init("sun.max.fill", "Years of drought", paint: 2), .init("leaf.fill", "Loss of fruits", paint: 5), .init("water.waves", "The flood", paint: 3), .init("cloud.fill", "Locusts", paint: 0), .init("circle.grid.3x3.fill", "Lice", paint: 7), .init("exclamationmark.triangle.fill", "Frogs", paint: 5), .init("drop.fill", "Blood", paint: 0),
        ]))),
        "wilderness": ArticleFigure("Forty nights and forty years", note: "Thirty nights completed with ten (7:142); and forty years of wandering for refusing to enter the land (5:26).", .dots(FigureDots(groups: [.init("Nights on the mountain: thirty, then ten more", 40, 4), .init("Years of wandering", 40, 2)], across: 20, apart: true))),
        "springs": ArticleFigure("Twelve springs from one rock", note: "One for each tribe, and every tribe knew its drinking place (2:60).", .dots(FigureDots(groups: [.init("Springs", 12, 3), .init("Tribes", 12, 1)], across: 12, apart: true))),
        "khidrDeeds": ArticleFigure("What was seen, and what was hidden", .steps(FigureSteps(steps: [
            .init("sailboat.fill", "The ship", "Damaged, so a king would not seize it", paint: 3), .init("person.fill", "The boy", "His parents are given a better child", paint: 4), .init("square.stack.3d.up.fill", "The wall", "Built up over two orphans\u{2019} treasure", paint: 2),
        ]))),
        "dawudNight": ArticleFigure("The night of Dāwūd", note: "The most beloved prayer to Allah: he slept half the night, stood a third and slept a sixth (Ṣaḥīḥ al-Bukhārī 1131). Drawn on a night from 7 pm to 5 am.", .ring(FigureRing(kind: .day, parts: [
            .init("Asleep", FigureRing.hour(19), FigureRing.hour(24), 7, "Half the night"), .init("Standing in prayer", FigureRing.hour(24), FigureRing.hour(27.333), 2, "A third of it"), .init("Asleep again", FigureRing.hour(27.333), FigureRing.hour(29), 4, "A sixth, until dawn"),
        ], center: "\u{00BD}, \u{2153}, \u{2159}", caption: "of the night"))),
        "dawudFast": ArticleFigure("A day fasting, a day not", note: "The most beloved fasting to Allah (Ṣaḥīḥ al-Bukhārī 1131). One month of it.", .dots(FigureDots(groups: (0 ..< 30).map { .init($0 == 0 ? "Fasting" : "", 1, $0 % 2 == 0 ? 1 : 7) }, across: 10, legend: [("Fasting", 1), ("Not fasting", 7)]))),
        "sulaymanMap": ArticleFigure("From Jerusalem to Sabaʾ", note: "The hoopoe came back from Sabaʾ with sure news (27:22), a journey of weeks by caravan.", lands([
            .init("Jerusalem", 31.778, 35.236, .right, "Sulaymān\u{2019}s kingdom"), .init("Maʾrib", 15.42, 45.34, .right, "The queen\u{2019}s people, who prostrated to the sun"), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ], routes: [.init(points: [15.5, 45.2, 18, 43.6, 21.3, 40.4, 25, 38.4, 28.6, 36.4, 31.5, 35.4], paint: 6)])),
        "sabaSteps": ArticleFigure("Sabaʾ: two gardens and a dam", note: "The flood of al-ʿArim swept them away (34:15-19).", .steps(FigureSteps(steps: [
            .init("leaf.fill", "Two gardens", "Right and left", paint: 5), .init("drop.fill", "The dam", "Water held for the fields", paint: 3), .init("hand.raised.slash.fill", "They turned away", paint: 0), .init("water.waves", "The flood", "Al-ʿArim", paint: 3), .init("wind", "Scattered", "Until they became stories", paint: 7),
        ]))),
        "holyLandMap": ArticleFigure("The land of the last prophets of Banī Isrāʾīl", note: "Bethlehem is where the Christians of old, and most Muslim historians, place the birth. The Quran says only a far place, by a palm.", .map(FigureMap(west: 33.4, east: 37.4, north: 33.7, south: 30.6, places: [
            .init("Jerusalem", 31.778, 35.236, .right, "Bayt al-Maqdis: the miḥrāb of Maryam and of Zakariyyā"), .init("Bethlehem", 31.705, 35.202, .below, "The birth of ʿĪsā, the historians say", mark: .unsure), .init("Nazareth", 32.7, 35.3, .right), .init("Damascus", 33.51, 36.29, .left, "ʿĪsā will come down at the white minaret in its east (Ṣaḥīḥ Muslim 2937)"),
        ], scale: 50))),
        "ilyasMap": ArticleFigure("The people who called on Baʿl", note: "Many of the mufassirūn place them at Baʿlabakk, a town named after the idol. The Quran names only the idol (37:125).", .map(FigureMap(west: 33, east: 39, north: 36, south: 31, places: [
            .init("Baʿlabakk", 34.006, 36.204, .right, "Where the mufassirūn place them", mark: .unsure), .init("Damascus", 33.51, 36.29, .right), .init("Jerusalem", 31.778, 35.236, .right),
        ], scale: 100))),
        "isaReturn": ArticleFigure("When he returns", note: "From Ṣaḥīḥ Muslim 156 and 2937, Ṣaḥīḥ al-Bukhārī 2222 and Sunan Abī Dāwūd 4324.", .steps(FigureSteps(steps: [
            .init("building.columns.fill", "He descends", "At the white minaret, east of Damascus", paint: 3), .init("moon.stars.fill", "The prayer", "Behind the Muslims\u{2019} own leader", paint: 1), .init("shield.lefthalf.filled", "The Dajjāl", "ʿĪsā kills him at the gate of Ludd", paint: 0), .init("triangle.fill", "The mountain", "Safe from Yaʾjūj and Maʾjūj", paint: 7), .init("scalemass.fill", "Justice", "The earth gives its blessing", paint: 5), .init("heart.fill", "He dies", "As every soul does", paint: 4),
        ]))),
        "adamSteps": ArticleFigure("From clay to the earth", .steps(FigureSteps(steps: [
            .init("globe.europe.africa.fill", "Earth", "A handful of every kind", paint: 2), .init("drop.fill", "Clay", "Water and dust", paint: 0), .init("wind", "The spirit", "Breathed into him", paint: 3), .init("text.book.closed.fill", "The names", "Taught to him", paint: 1), .init("leaf.fill", "The Garden", "All of it but one tree", paint: 5), .init("arrow.down.to.line", "The earth", "Sent down, forgiven and guided", paint: 7),
        ]))),
        "adamHeight": ArticleFigure("Sixty cubits", note: "Allah created Ādam sixty cubits tall, and people have been getting shorter since (Ṣaḥīḥ al-Bukhārī 3326). A cubit is about 46 cm.", .bars(FigureBars(bars: [.init("Ādam", 27.4, "about 27 metres", 2), .init("A tall man today", 1.9, "1.9 metres", 7)]))),
        "ayyubSteps": ArticleFigure("Patience, then relief", .steps(FigureSteps(steps: [
            .init("bandage.fill", "The harm", "In his body and his family", paint: 7), .init("hands.sparkles.fill", "The call", "You are the most merciful", paint: 1), .init("drop.fill", "The spring", "Strike with your foot", paint: 3), .init("person.3.fill", "The return", "His family, and as many again", paint: 5),
        ], columns: 2))),
        "maryamSteps": ArticleFigure("Under the palm", note: "As Sūrah Maryam tells it (19:22-26).", .steps(FigureSteps(steps: [
            .init("figure.walk", "A far place", "She withdraws", paint: 7), .init("leaf.fill", "The palm", "Pains drive her to its trunk", paint: 5), .init("drop.fill", "The stream", "Below her", paint: 3), .init("circle.hexagongrid.fill", "Ripe dates", "Shake the trunk", paint: 0), .init("mouth.fill", "A vow of silence", "To speak to no one that day", paint: 4), .init("text.bubble.fill", "The child speaks", "I am the servant of Allah", paint: 2),
        ]))),
        "namedBars": ArticleFigure("How often each prophet is named", note: "By name in the Quran. Mūsā is named most, and Muḥammad \u{FDFA} is most often addressed as Prophet or Messenger instead of by name.", .bars(FigureBars(bars: ProphetFacts.all.filter { $0.key != "maryam" }.sorted { $0.times > $1.times }.prefix(10).map { .init($0.name, Double($0.times), "\($0.times) times", $0.key == "musa" ? 2 : 1) }))),
    ]

    private static let prophetTree = FigureKin(people: [
        .init("adam", "Ādam", row: 0, x: 0.5, paint: 7),
        .init("nuh", "Nūḥ", row: 1, x: 0.5, of: ["adam"], paint: 7, far: true),
        .init("ibrahim", "Ibrāhīm", row: 2, x: 0.5, of: ["nuh"], paint: 0, far: true), .init("lut", "Lūṭ", row: 2, x: 0.84, note: "his nephew"),
        .init("ismail", "Ismāʿīl", row: 3, x: 0.16, of: ["ibrahim"], paint: 1), .init("ishaq", "Isḥāq", row: 3, x: 0.62, of: ["ibrahim"], paint: 3),
        .init("yaqub", "Yaʿqūb", row: 4, x: 0.62, of: ["ishaq"], paint: 3),
        .init("yusuf", "Yūsuf", row: 5, x: 0.36, of: ["yaqub"], paint: 3), .init("musa", "Mūsā, Hārūn", row: 5, x: 0.62, of: ["yaqub"], paint: 3, far: true), .init("dawud", "Dāwūd", row: 5, x: 0.88, of: ["yaqub"], paint: 3, far: true),
        .init("sulayman", "Sulaymān", row: 6, x: 0.86, of: ["dawud"], paint: 3), .init("zakariyya", "Zakariyyā", row: 6, x: 0.56, of: ["yaqub"], paint: 3, far: true),
        .init("yahya", "Yaḥyā", row: 7, x: 0.56, of: ["zakariyya"], paint: 3), .init("isa", "ʿĪsā", row: 7, x: 0.86, paint: 3, note: "by Maryam"),
        .init("muhammad", "Muḥammad \u{FDFA}", row: 7, x: 0.18, of: ["ismail"], paint: 1, far: true),
    ], legend: [("The line of Ismāʿīl", 1), ("The line of Isḥāq and Yaʿqūb", 3)])
}
#endif
