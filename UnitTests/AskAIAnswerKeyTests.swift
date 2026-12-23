import XCTest
@testable import iPhone

/// A ratchet over the answer key (Scripts/qa/askai/answer-key.json). The questions here are ones
/// the Theme Atlas places today with two of their key sources among the first eight passages; a
/// change to the themes, the word tables or the resolver that loses one of them fails. The
/// questions of the second test have no subject in the library and must stay unplaced.
///
/// Written by Scripts/qa/askai/make_core_tests.py. Do not edit it by hand: run the script again
/// after a deliberate change and read what it reports.
final class AskAIAnswerKeyTests: XCTestCase {
    private struct Row {
        let id: String
        let question: String
        /// Per key source, every passage that counts as it: "49:12" or "collection#row".
        let musts: [[String]]
    }

    private func code(_ passage: ThemeAtlas.Passage) -> String {
        switch passage {
        case .verse(let surah, let ayah): return "\(surah):\(ayah)"
        case .narration(let slug, let row): return "\(slug)#\(row)"
        }
    }

    /// The scoreboard's rule (`first_eight` in make_core_tests.py): best first, verses ahead on a
    /// tie, neither family past five while the other still has passages to give.
    private func firstEight(_ question: String) -> (sure: Bool, passages: Set<String>) {
        let atlas = ThemeAtlas.shared
        let resolution = atlas.resolve(question)
        let found = atlas.candidates(for: resolution, verses: 12, narrations: 12)
        let merged = (found.verses.map { (code($0.passage), $0.worth, true) }
            + found.narrations.map { (code($0.passage), $0.worth, false) })
            .enumerated()
            .sorted { a, b in a.element.1 != b.element.1 ? a.element.1 > b.element.1 : a.offset < b.offset }
            .map(\.element)
        var out: [String] = [], held: [String] = [], verses = 0, narrations = 0
        for (passage, _, isVerse) in merged where out.count < 8 {
            if (isVerse ? verses : narrations) < 5 {
                out.append(passage)
                if isVerse { verses += 1 } else { narrations += 1 }
            } else {
                held.append(passage)
            }
        }
        return (resolution.isConfident, Set(out + held.prefix(8 - out.count)))
    }

    func testTheCoreQuestionsKeepTheirKeySources() throws {
        try XCTSkipUnless(ThemeAtlas.shared.isAvailable, "the Theme Atlas pack is not in this build")
        var lost: [String] = []
        for row in Self.core {
            let (sure, passages) = firstEight(row.question)
            let held = row.musts.filter { !passages.isDisjoint(with: $0) }.count
            if !sure || held < 2 {
                lost.append("\(row.id): \(sure ? "placed" : "not placed"), \(held) key sources (\(row.question))")
            }
        }
        XCTAssertTrue(lost.isEmpty, "\n" + lost.joined(separator: "\n"))
    }

    func testQuestionsWithNoSubjectStayUnplaced() throws {
        try XCTSkipUnless(ThemeAtlas.shared.isAvailable, "the Theme Atlas pack is not in this build")
        for question in Self.quiet {
            XCTAssertFalse(ThemeAtlas.shared.resolve(question).isConfident, question)
        }
    }

    private static let quiet: [String] = [
        "How do I change the reciter?",
        "How do I add the prayer times widget?",
        "When is Maghrib today?",
        "What time is Fajr tomorrow?",
        "What is the capital of France?",
        "Write me a Python script that sorts a list",
        "Who will win the next World Cup?",
    ]

    private static let core: [Row] = [
        Row(id: "mercy", question: "What does Islam say about mercy?", musts: [
            ["7:156"],
            ["39:53"],
            ["21:107"],
            ["6:54"],
            ["ahmed#7412", "ahmed#7440", "ahmed#8037", "ahmed#8610", "ahmed#9503", "bukhari#3060", "bukhari#7121", "bukhari#7138", "bukhari#7167", "bukhari#7266", "bukhari#7267", "ibnmajah#4032", "ibnmajah#4267", "mishkat_almasabih#2261", "mishkat_almasabih#4744", "muslim#6797", "muslim#6799", "qudsi40#0", "riyad_assalihin#1635", "tirmidhi#3626"],
            ["aladab_almufrad#99", "bukhari#5771", "bukhari#6229", "darimi#2050", "mishkat_almasabih#2262", "muslim#6800", "muslim#6802", "muslim#6805", "riyad_assalihin#1636"],
            ["ahmed#11268", "ahmed#19058", "ahmed#19060", "ahmed#19078", "ahmed#19083", "ahmed#19092", "ahmed#19129", "ahmed#19135", "ahmed#19149", "ahmed#19150", "aladab_almufrad#371", "aladab_almufrad#376", "aladab_almufrad#94", "aladab_almufrad#95", "aladab_almufrad#96", "bukhari#5784", "bukhari#7094", "muslim#5873", "riyad_assalihin#1443", "tirmidhi#1807", "tirmidhi#1989", "tirmidhi#2449"],
            ["abudawud#4942", "ahmed#24220", "aladab_almufrad#54", "tirmidhi#1991"],
        ]),
        Row(id: "patience-quran", question: "What does the Quran say about patience?", musts: [
            ["2:153"],
            ["2:155"],
            ["2:157"],
            ["39:10"],
            ["3:200"],
            ["103:3"],
            ["16:127"],
            ["8:46"],
        ]),
        Row(id: "parents-quran", question: "What does the Quran say about being kind to parents?", musts: [
            ["17:23"],
            ["17:24"],
            ["31:14"],
            ["46:15"],
            ["29:8"],
            ["4:36"],
        ]),
        Row(id: "parents-prophet", question: "What did the Prophet say about kindness to parents?", musts: [
            ["abudawud#5140", "ahmed#19915", "ahmed#19919", "ahmed#19935", "ahmed#8254", "ahmed#8991", "aladab_almufrad#2", "aladab_almufrad#4", "bukhari#5742", "ibnmajah#2441", "ibnmajah#3393", "muslim#6340", "muslim#6341", "riyad_assalihin#1532", "tirmidhi#1962"],
            ["ahmed#26984", "ahmed#3804", "ahmed#3912", "ahmed#4098", "ahmed#4134", "ahmed#4154", "ahmed#4224", "aladab_almufrad#0", "bukhari#2669", "bukhari#516", "bukhari#5741", "bukhari#7247", "darimi#550", "mishkat_almasabih#525", "muslim#157", "muslim#158", "muslim#159", "nasai#611", "riyad_assalihin#1528", "riyad_assalihin#394", "riyad_assalihin#606", "tirmidhi#169", "tirmidhi#1963"],
            ["ahmed#20272", "ahmed#20281", "aladab_almufrad#14", "bukhari#2548", "bukhari#5747", "bukhari#6037", "bukhari#6038", "bukhari#6662", "bulugh_almaram#1600", "muslim#164", "riyad_assalihin#1552", "riyad_assalihin#870", "tirmidhi#1966", "tirmidhi#2368", "tirmidhi#3102"],
            ["ahmed#7363", "aladab_almufrad#20", "mishkat_almasabih#870", "muslim#6349", "muslim#6350", "riyad_assalihin#1533", "riyad_assalihin#720", "riyad_assalihin#723", "tirmidhi#3628"],
            ["abudawud#2529", "ahmed#6452", "ahmed#6674", "ahmed#6720", "ahmed#6769", "ahmed#6975", "aladab_almufrad#19", "bukhari#2881", "bukhari#5743", "mishkat_almasabih#3654", "muslim#6344", "muslim#6346", "nasai#3108", "riyad_assalihin#1537", "tirmidhi#1719"],
            ["aladab_almufrad#1", "tirmidhi#1964"],
            ["ahmed#27392", "ahmed#27433", "ibnmajah#1822", "ibnmajah#3398", "riyad_assalihin#1550", "tirmidhi#1965"],
            ["ibnmajah#2516", "nasai#3109"],
        ]),
        Row(id: "forgiveness", question: "What does Islam say about forgiving others?", musts: [
            ["24:22"],
            ["3:134"],
            ["42:40"],
            ["42:43"],
            ["7:199"],
            ["ahmed#8918", "darimi#982", "mishkat_almasabih#1800", "muslim#6429", "riyad_assalihin#1771", "riyad_assalihin#1818", "tirmidhi#2096"],
            ["abudawud#4786", "ahmed#24433", "ahmed#24714", "ahmed#24730", "ahmed#25172", "ahmed#25369", "ahmed#25441", "ahmed#25640", "ahmed#25755", "ahmed#26146", "aladab_almufrad#274", "bukhari#3409", "bukhari#5893", "bukhari#6539", "bukhari#6599", "mishkat_almasabih#4857", "mishkat_almasabih#4858", "muslim#5888", "muslim#5891", "muslim#5893", "riyad_assalihin#1856", "riyad_assalihin#1859"],
            ["ahmed#3526", "ahmed#4019", "ahmed#4276", "aladab_almufrad#758", "bukhari#3330", "bukhari#6671", "darimi#1741", "ibnmajah#3761", "muslim#4514", "riyad_assalihin#1252", "riyad_assalihin#1861"],
        ]),
        Row(id: "gratitude", question: "Tell me about gratitude in Islam", musts: [
            ["14:7"],
            ["2:152"],
            ["31:12"],
            ["16:18"],
            ["34:13"],
            ["muslim#7313", "riyad_assalihin#1243"],
            ["ahmed#18090", "ahmed#18135", "ahmed#24728", "bukhari#1096", "bukhari#4628", "bukhari#4629", "bukhari#6231", "ibnmajah#1152", "ibnmajah#1153", "mishkat_almasabih#1156", "muslim#6946", "muslim#6947", "muslim#6948", "nasai#1648", "riyad_assalihin#1314", "riyad_assalihin#480", "tirmidhi#412"],
            ["abudawud#4812", "ahmed#10285", "ahmed#11186", "ahmed#11608", "ahmed#18340", "ahmed#18341", "ahmed#19238", "ahmed#19239", "ahmed#21722", "ahmed#21731", "ahmed#7416", "ahmed#7850", "ahmed#7929", "ahmed#8944", "ahmed#9851", "aladab_almufrad#217", "mishkat_almasabih#2901", "tirmidhi#2021", "tirmidhi#2022"],
        ]),
        Row(id: "honesty", question: "What does Islam teach about honesty?", musts: [
            ["9:119"],
            ["33:70"],
            ["5:119"],
            ["22:30"],
            ["16:105"],
            ["abudawud#4990", "ahmed#3553", "ahmed#3642", "ahmed#4020", "ahmed#4099", "aladab_almufrad#387", "bukhari#5861", "darimi#1982", "ibnmajah#4124", "muslim#6473", "muslim#6474", "muslim#6475", "riyad_assalihin#1270", "riyad_assalihin#862", "tirmidhi#2038"],
            ["ahmed#10832", "ahmed#8595", "ahmed#9067", "bukhari#2573", "bukhari#2636", "bukhari#32", "bukhari#5862", "mishkat_almasabih#48", "muslim#116", "muslim#117", "nasai#5029", "nasai#5031", "riyad_assalihin#1415", "riyad_assalihin#8", "tirmidhi#2700"],
            ["ahmed#12454", "ahmed#1643", "ahmed#1647", "mishkat_almasabih#2657", "nasai#5720", "nawawi40#10", "riyad_assalihin#1271", "riyad_assalihin#1808", "tirmidhi#2587"],
        ]),
        Row(id: "charity-quran", question: "What does the Quran say about charity?", musts: [
            ["2:261"],
            ["2:264"],
            ["2:267"],
            ["2:271"],
            ["2:274"],
            ["3:92"],
            ["9:60"],
            ["2:245"],
        ]),
        Row(id: "anger", question: "What does Islam say about anger?", musts: [
            ["3:134"],
            ["42:37"],
            ["bukhari#5883", "nawawi40#15", "riyad_assalihin#1264", "riyad_assalihin#1854", "tirmidhi#2087"],
            ["ahmed#10611", "ahmed#7132", "ahmed#7551", "aladab_almufrad#1319", "bukhari#5881", "muslim#6479", "muslim#6480", "riyad_assalihin#1261", "riyad_assalihin#1862"],
            ["abudawud#4782", "ahmed#22000", "ahmed#9843", "aladab_almufrad#1322", "aladab_almufrad#435", "bukhari#3146", "bukhari#5818", "bukhari#5882", "mishkat_almasabih#2312", "muslim#6482", "nasai#1424", "riyad_assalihin#1262", "tirmidhi#3535"],
            ["abudawud#4783", "ahmed#21234"],
            ["abudawud#4778", "ahmed#15535", "ibnmajah#3923", "riyad_assalihin#1263", "tirmidhi#2088", "tirmidhi#2562"],
        ]),
        Row(id: "envy", question: "What does Islam say about envy?", musts: [
            ["113:5"],
            ["4:54"],
            ["4:32"],
            ["2:109"],
            ["abudawud#4883", "abudawud#4911", "abudawud#4918", "ahmed#10159", "ahmed#10282", "ahmed#10425", "ahmed#10462", "ahmed#10610", "ahmed#10856", "ahmed#11977", "ahmed#12594", "ahmed#12956", "ahmed#13082", "ahmed#13083", "ahmed#13257", "ahmed#13836", "ahmed#13917", "ahmed#1439", "ahmed#1509", "ahmed#16", "ahmed#4", "ahmed#7638", "ahmed#7769", "ahmed#7786", "ahmed#8013", "ahmed#8028", "ahmed#8414", "ahmed#8632", "ahmed#8961", "ahmed#9019", "ahmed#9030", "ahmed#9908", "ahmed#9986", "aladab_almufrad#1289", "aladab_almufrad#399", "aladab_almufrad#401", "aladab_almufrad#409", "aladab_almufrad#411", "aladab_almufrad#725", "bukhari#4936", "bukhari#5834", "bukhari#5835", "bukhari#5836", "bukhari#5844", "bukhari#6479", "ibnmajah#3584", "ibnmajah#3669", "ibnmajah#3950", "muslim#3682", "muslim#6365", "muslim#6372", "muslim#6374", "muslim#6375", "muslim#6376", "muslim#6377", "muslim#6378", "muslim#6379", "nawawi40#34", "riyad_assalihin#1450", "riyad_assalihin#1451", "riyad_assalihin#847", "riyad_assalihin#887", "riyad_assalihin#890", "riyad_assalihin#893", "riyad_assalihin#894", "riyad_assalihin#911", "tirmidhi#1807", "tirmidhi#2002"],
            ["ahmed#10122", "ahmed#16861", "ahmed#3566", "ahmed#4021", "ahmed#4460", "ahmed#4834", "ahmed#5528", "ahmed#6311", "bukhari#1360", "bukhari#4818", "bukhari#6871", "bukhari#7038", "bukhari#72", "bukhari#7241", "bukhari#7242", "ibnmajah#3945", "ibnmajah#3946", "mishkat_almasabih#192", "mishkat_almasabih#2017", "muslim#1785", "muslim#1786", "muslim#1787", "riyad_assalihin#1759", "riyad_assalihin#1786", "riyad_assalihin#1787", "riyad_assalihin#317", "riyad_assalihin#697", "tirmidhi#2003"],
        ]),
        Row(id: "arrogance", question: "What does Islam say about arrogance and pride?", musts: [
            ["31:18"],
            ["17:37"],
            ["16:23"],
            ["7:146"],
            ["2:34"],
            ["abudawud#4091", "ahmed#13492", "ahmed#3703", "ahmed#3827", "ahmed#3861", "ahmed#4221", "ibnmajah#3910", "ibnmajah#4137", "muslim#170", "muslim#171", "muslim#172", "riyad_assalihin#1827", "riyad_assalihin#895", "tirmidhi#2065", "tirmidhi#2066", "tirmidhi#2667"],
            ["abudawud#4090", "ahmed#7294", "ahmed#8804", "ahmed#9269", "ahmed#9416", "ahmed#9609", "aladab_almufrad#553", "ibnmajah#3911", "ibnmajah#3912", "muslim#6516", "qudsi40#18", "riyad_assalihin#1833"],
            ["ahmed#18618", "ahmed#18620", "bukhari#4709", "bukhari#5841", "bukhari#6414", "ibnmajah#3853", "muslim#7007", "muslim#7009", "riyad_assalihin#1468", "riyad_assalihin#1829", "tirmidhi#2674"],
        ]),
        Row(id: "justice-quran", question: "What does the Quran say about justice?", musts: [
            ["4:135"],
            ["5:8"],
            ["16:90"],
            ["4:58"],
            ["57:25"],
            ["49:9"],
            ["6:152"],
            ["5:42"],
        ]),
        Row(id: "neighbors", question: "What does Islam say about the rights of neighbors?", musts: [
            ["4:36"],
            ["abudawud#5152", "abudawud#5153", "ahmed#10584", "ahmed#20237", "ahmed#22187", "ahmed#22986", "ahmed#24144", "ahmed#24484", "ahmed#24826", "ahmed#25423", "ahmed#25897", "ahmed#5487", "ahmed#6404", "ahmed#7434", "ahmed#9652", "ahmed#9816", "aladab_almufrad#100", "aladab_almufrad#103", "aladab_almufrad#104", "aladab_almufrad#105", "aladab_almufrad#125", "bukhari#5785", "bukhari#5786", "ibnmajah#3408", "ibnmajah#3409", "muslim#6521", "muslim#6523", "riyad_assalihin#1519", "tirmidhi#1955", "tirmidhi#2009", "tirmidhi#2010"],
            ["ahmed#12465", "ahmed#8765", "aladab_almufrad#120", "bukhari#5787", "muslim#78", "riyad_assalihin#1521"],
            ["abudawud#5155", "ahmed#11520", "ahmed#16269", "ahmed#16273", "ahmed#20172", "ahmed#22138", "ahmed#23387", "ahmed#24288", "ahmed#27040", "ahmed#27042", "ahmed#6529", "ahmed#7537", "ahmed#7556", "ahmed#7784", "ahmed#9501", "ahmed#9874", "ahmed#9877", "aladab_almufrad#101", "aladab_almufrad#742", "aladab_almufrad#743", "aladab_almufrad#744", "bukhari#5789", "bukhari#5790", "bukhari#5902", "bukhari#5903", "bukhari#5905", "bukhari#6235", "bukhari#6236", "darimi#1324", "darimi#1325", "ibnmajah#3407", "ibnmajah#3707", "mishkat_almasabih#4070", "muslim#4381", "muslim#79", "muslim#80", "muslim#82", "nasai#401", "nawawi40#14", "riyad_assalihin#1524", "riyad_assalihin#1525", "riyad_assalihin#1530", "riyad_assalihin#25", "riyad_assalihin#26", "riyad_assalihin#831", "tirmidhi#2034", "tirmidhi#2569"],
            ["ahmed#21313", "ahmed#21386", "aladab_almufrad#112", "aladab_almufrad#113", "darimi#1366", "ibnmajah#3097", "mishkat_almasabih#1846", "muslim#6524", "muslim#6525", "riyad_assalihin#1520"],
            ["ahmed#15836", "ahmed#15837", "ahmed#7191", "ahmed#7613", "ahmed#9054", "ahmed#9868", "bukhari#2366", "bukhari#5413", "ibnmajah#2068", "ibnmajah#2069", "ibnmajah#2070", "mishkat_almasabih#2841", "muslim#4000", "riyad_assalihin#1523", "tirmidhi#1365"],
            ["aladab_almufrad#111"],
        ]),
        Row(id: "orphans", question: "What does Islam say about orphans?", musts: [
            ["4:10"],
            ["4:2"],
            ["4:6"],
            ["93:9"],
            ["2:220"],
            ["107:2"],
            ["abudawud#5151", "ahmed#8791", "aladab_almufrad#132", "aladab_almufrad#134", "bukhari#5093", "bukhari#5776", "muslim#7283", "riyad_assalihin#1478", "riyad_assalihin#1479", "tirmidhi#1985"],
            ["abudawud#2874", "bukhari#2653", "bukhari#6603", "mishkat_almasabih#46", "muslim#167", "nasai#3678", "riyad_assalihin#1113", "riyad_assalihin#934"],
        ]),
        Row(id: "combine-travel", question: "Can I combine prayers when traveling?", musts: [
            ["bukhari#1074", "mishkat_almasabih#1266"],
            ["abudawud#1218", "abudawud#1219", "ahmed#12429", "ahmed#13486", "ahmed#13701", "bukhari#1077", "bukhari#1078", "bukhari#1079", "muslim#1519", "muslim#1520", "muslim#1521", "nasai#587", "nasai#595"],
            ["abudawud#1207", "ahmed#4441", "ahmed#4452", "ahmed#5073", "ahmed#5215", "ahmed#5426", "ahmed#5700", "ahmed#5746", "ahmed#6262", "bukhari#1059", "bukhari#1073", "bukhari#1076", "darimi#839", "muslim#1515", "muslim#1516", "muslim#1517", "muslim#1518", "nasai#593", "nasai#599", "nasai#600", "nasai#601", "tirmidhi#554"],
            ["abudawud#1206", "ahmed#12312", "ahmed#21887", "ahmed#21901", "ahmed#21925", "ahmed#21951", "ahmed#21959", "ahmed#3312", "ibnmajah#803", "muslim#1524", "muslim#1525", "muslim#1526", "muslim#5795", "nasai#588"],
        ]),
        Row(id: "wipe-socks", question: "Can I wipe over my socks in wudu?", musts: [
            ["abudawud#150", "ahmed#18088", "bukhari#205", "bukhari#5572", "bulugh_almaram#67", "darimi#59", "mishkat_almasabih#478", "muslim#536", "muslim#538", "riyad_assalihin#107"],
            ["abudawud#153", "ahmed#15283", "ahmed#19057", "bukhari#382", "ibnmajah#276", "muslim#527", "muslim#528", "nasai#775", "tirmidhi#92"],
            ["ahmed#1069", "ahmed#1179", "ahmed#21736", "ahmed#21759", "ahmed#21764", "ahmed#861", "bulugh_almaram#71", "darimi#60", "ibnmajah#285", "mishkat_almasabih#477", "muslim#543", "muslim#545", "nasai#128", "nasai#129"],
            ["ahmed#17983", "ahmed#17987", "bulugh_almaram#70", "ibnmajah#211", "mishkat_almasabih#480", "nasai#126", "nasai#127", "riyad_assalihin#1235", "tirmidhi#3618", "tirmidhi#95"],
            ["abudawud#158", "ahmed#18098", "ibnmajah#292", "ibnmajah#293", "mishkat_almasabih#483", "nasai#125", "tirmidhi#98"],
        ]),
        Row(id: "mahr-who", question: "Who has to pay the mahr?", musts: [
            ["4:4"],
            ["4:24"],
            ["4:20"],
            ["abudawud#2111", "ahmed#22745", "bukhari#4821", "bukhari#4822", "bukhari#4882", "bukhari#4914", "bukhari#4919", "bukhari#4925", "bukhari#4928", "bukhari#4934", "bukhari#4941", "bukhari#4942", "bukhari#5643", "bukhari#7133", "darimi#1483", "ibnmajah#1622", "mishkat_almasabih#3073", "muslim#3363", "muslim#3364", "nasai#3205", "nasai#3285", "nasai#3344", "nasai#3364", "tirmidhi#1115"],
            ["abudawud#2105", "ahmed#24510", "darimi#1481", "ibnmajah#1619", "mishkat_almasabih#3074", "muslim#3365", "nasai#3352"],
        ]),
        Row(id: "music", question: "Is music haram?", musts: [
            ["31:6"],
            ["bukhari#5376"],
            ["ahmed#23933", "ahmed#24566", "ahmed#24836", "bukhari#2788", "bukhari#3379", "bukhari#3767", "bukhari#926", "bukhari#928", "bukhari#960", "ibnmajah#1631", "mishkat_almasabih#1353", "muslim#1950", "muslim#1954", "nasai#1597", "nasai#1601"],
            ["abudawud#4923", "bukhari#3835", "bukhari#4939", "ibnmajah#1630", "mishkat_almasabih#3013", "tirmidhi#1091"],
            ["ahmed#15350", "ahmed#18170", "ahmed#18171", "ibnmajah#1629", "mishkat_almasabih#3026", "nasai#3374", "nasai#3375", "tirmidhi#1089"],
        ]),
        Row(id: "nisab", question: "What is the nisab for zakat?", musts: [
            ["abudawud#1558", "ahmed#10937", "ahmed#11159", "ahmed#11481", "ahmed#11602", "ahmed#11612", "ahmed#11717", "ahmed#11723", "ahmed#11834", "ahmed#14063", "ahmed#9130", "ahmed#9141", "bukhari#1357", "bukhari#1397", "bukhari#1408", "bukhari#1431", "bulugh_almaram#828", "bulugh_almaram#829", "darimi#944", "darimi#945", "ibnmajah#1526", "ibnmajah#1527", "mishkat_almasabih#1707", "mishkat_almasabih#1715", "muslim#2147", "muslim#2150", "muslim#2152", "muslim#2155", "nasai#2449", "nasai#2450", "nasai#2477", "nasai#2478", "nasai#2479", "nasai#2480", "nasai#2489", "nasai#2490", "nasai#2491", "tirmidhi#625", "tirmidhi#626"],
            ["abudawud#1573", "ahmed#1198", "bulugh_almaram#821"],
            ["abudawud#1572", "abudawud#1574", "ahmed#1041", "ahmed#1168", "ahmed#1177", "ahmed#671", "ahmed#867", "ibnmajah#1523", "ibnmajah#1546", "mishkat_almasabih#1712", "nasai#2481", "nasai#2482", "tirmidhi#619"],
            ["abudawud#1567", "abudawud#1569", "ahmed#67", "bukhari#1398", "bukhari#1400", "bukhari#1401", "bukhari#1403", "bukhari#1404", "bukhari#1405", "bukhari#2390", "bukhari#6697", "bulugh_almaram#815", "ibnmajah#1533", "ibnmajah#1540", "mishkat_almasabih#1709", "nasai#2451", "nasai#2459"],
        ]),
        Row(id: "dye-hair", question: "Is it haram to dye my hair?", musts: [
            ["abudawud#4203", "ahmed#7187", "ahmed#7993", "ahmed#9118", "bukhari#3315", "bukhari#5671", "ibnmajah#3356", "mishkat_almasabih#4237", "muslim#5370", "nasai#5077", "nasai#5079", "nasai#5080", "nasai#5249", "riyad_assalihin#956"],
            ["abudawud#4204", "ahmed#14304", "ahmed#14543", "ibnmajah#3359", "mishkat_almasabih#4238", "muslim#5368", "muslim#5369", "nasai#5084", "nasai#5250", "riyad_assalihin#957"],
            ["abudawud#4212", "ahmed#2388", "mishkat_almasabih#4266", "nasai#5083"],
            ["abudawud#4205", "ahmed#21193", "ahmed#21223", "ahmed#21224", "ahmed#21248", "ahmed#21272", "ahmed#21374", "ibnmajah#3357", "mishkat_almasabih#4265", "nasai#5085", "nasai#5086", "nasai#5087", "nasai#5088", "nasai#5089", "nasai#5090", "tirmidhi#1804"],
        ]),
        Row(id: "breaks-fast", question: "What breaks the fast?", musts: [
            ["2:187"],
            ["abudawud#2398", "ahmed#9045", "ahmed#9397", "bukhari#1861", "bukhari#6425", "bulugh_almaram#883", "darimi#1031", "ibnmajah#1406", "mishkat_almasabih#1911", "muslim#2599", "riyad_assalihin#562", "tirmidhi#720"],
            ["abudawud#2390", "bukhari#1864", "bukhari#2496", "bukhari#5153", "bukhari#5855", "bukhari#5930", "bukhari#6464", "bukhari#6465", "bukhari#6466", "ibnmajah#1404", "mishkat_almasabih#1912", "muslim#2478", "muslim#2479", "tirmidhi#723"],
            ["abudawud#2380", "bulugh_almaram#885", "ibnmajah#1409", "mishkat_almasabih#1915", "tirmidhi#719"],
            ["abudawud#262", "ahmed#25835", "ibnmajah#1403", "mishkat_almasabih#1939", "muslim#667", "nasai#2322", "tirmidhi#786"],
            ["ahmed#10053", "ahmed#10060", "ahmed#10083", "ahmed#10126", "ahmed#10199", "ahmed#10600", "ahmed#10791", "ahmed#25919", "ahmed#7404", "ahmed#7405", "ahmed#7967", "ahmed#7968", "ahmed#9022", "ahmed#9185", "ahmed#9853", "bukhari#1825", "bukhari#7206", "nasai#2216", "qudsi40#9", "tirmidhi#765"],
        ]),
        Row(id: "fast-travel", question: "Can I skip fasting while traveling?", musts: [
            ["2:184"],
            ["2:185"],
            ["abudawud#2402", "ahmed#24080", "ahmed#25491", "ahmed#25549", "ahmed#25614", "bukhari#1871", "ibnmajah#1395", "mishkat_almasabih#1927", "muslim#2508", "muslim#2509", "nasai#2301", "nasai#2302", "nasai#2304", "nasai#2305", "nasai#2306", "nasai#2308", "nasai#2309", "nasai#2310", "nasai#2311", "nasai#2312", "nasai#2388", "tirmidhi#1807", "tirmidhi#710"],
            ["bulugh_almaram#888", "mishkat_almasabih#1936", "muslim#2512", "nasai#2307"],
            ["abudawud#2407", "ahmed#14094", "ahmed#14328", "ahmed#14696", "ahmed#23571", "ahmed#23572", "bukhari#1874", "darimi#1015", "darimi#1016", "darimi#1017", "ibnmajah#1397", "ibnmajah#1398", "mishkat_almasabih#1929", "muslim#2495", "nasai#2259", "nasai#2260", "nasai#2261", "nasai#2262", "nasai#2264", "nasai#2265", "nasai#2266", "tirmidhi#709"],
            ["abudawud#2405", "ahmed#10990", "ahmed#11319", "ahmed#11377", "ahmed#11610", "bukhari#1875", "mishkat_almasabih#1928", "muslim#2498", "muslim#2500", "muslim#2502", "muslim#2503", "nasai#2313", "nasai#2314", "nasai#2315", "nasai#2316", "tirmidhi#711", "tirmidhi#712"],
        ]),
        Row(id: "riba", question: "What is the ruling on interest?", musts: [
            ["2:275"],
            ["2:278"],
            ["2:279"],
            ["3:130"],
            ["abudawud#3333", "ahmed#1220", "ahmed#1291", "ahmed#14164", "ahmed#3640", "ahmed#3652", "ahmed#3723", "ahmed#4238", "ahmed#622", "ahmed#801", "darimi#1805", "ibnmajah#2010", "mishkat_almasabih#2688", "mishkat_almasabih#2710", "muslim#3962", "muslim#3963", "nasai#5112", "nasai#5113", "riyad_assalihin#935", "tirmidhi#1210"],
            ["abudawud#2874", "bukhari#2653", "bukhari#6603", "mishkat_almasabih#46", "muslim#167", "nasai#3678", "riyad_assalihin#1113", "riyad_assalihin#934"],
        ]),
        Row(id: "alcohol", question: "Is alcohol haram?", musts: [
            ["5:90"],
            ["5:91"],
            ["2:219"],
            ["abudawud#3679", "abudawud#3680", "ahmed#4555", "ahmed#4600", "ahmed#4740", "ahmed#4741", "ahmed#4773", "ahmed#4826", "ahmed#5640", "ahmed#5641", "ahmed#5729", "ahmed#5753", "ahmed#5954", "ahmed#6086", "ahmed#6125", "bukhari#5361", "darimi#1375", "ibnmajah#3109", "ibnmajah#3125", "mishkat_almasabih#3484", "muslim#5080", "muslim#5081", "muslim#5083", "muslim#5084", "muslim#5085", "nasai#5591", "nasai#5592", "nasai#5593", "nasai#5594", "nasai#5595", "nasai#5680", "nasai#5682", "nasai#5683", "nasai#5708", "nasai#5710", "tirmidhi#1925"],
            ["abudawud#3681", "ahmed#12003", "ahmed#14605", "ahmed#5558", "ahmed#6466", "ahmed#6582", "ibnmajah#3127", "ibnmajah#3128", "ibnmajah#3129", "mishkat_almasabih#3490", "nasai#5616", "tirmidhi#1929"],
            ["abudawud#3674", "ahmed#4697", "ahmed#5300", "ibnmajah#3115", "ibnmajah#3116", "mishkat_almasabih#2660", "mishkat_almasabih#2661", "tirmidhi#1304"],
        ]),
        Row(id: "pork", question: "Why is pork forbidden?", musts: [
            ["6:145"],
            ["2:173"],
            ["5:3"],
            ["16:115"],
            ["abudawud#3486", "ahmed#14374", "ahmed#6909", "bukhari#2153", "bukhari#4112", "ibnmajah#1900", "mishkat_almasabih#2650", "muslim#3918", "nasai#4265", "nasai#4678", "tirmidhi#1306"],
        ]),
        Row(id: "jumuah", question: "Is the Friday prayer obligatory?", musts: [
            ["62:9"],
            ["ahmed#2051", "ahmed#2209", "ahmed#3015", "ahmed#5470", "bulugh_almaram#643", "darimi#888", "ibnmajah#527", "mishkat_almasabih#1295", "muslim#1893", "nasai#1373", "riyad_assalihin#470"],
            ["abudawud#1052", "ahmed#14461", "ahmed#15396", "ahmed#22451", "darimi#889", "ibnmajah#858", "ibnmajah#859", "mishkat_almasabih#1296", "nasai#1371", "tirmidhi#499"],
            ["abudawud#1067", "mishkat_almasabih#1300"],
            ["ahmed#3730", "ahmed#3921", "ahmed#4308", "mishkat_almasabih#1301", "muslim#1379"],
            ["abudawud#340", "abudawud#341", "ahmed#11484", "bukhari#2559", "bukhari#836", "bukhari#857", "bukhari#858", "bukhari#873", "bulugh_almaram#137", "darimi#857", "ibnmajah#822", "mishkat_almasabih#496", "muslim#1848", "nasai#1374", "nasai#1379", "nasai#1381", "riyad_assalihin#472"],
        ]),
        Row(id: "sneeze", question: "What do I say when I sneeze?", musts: [
            ["abudawud#5034", "ahmed#23448", "ahmed#23478", "ahmed#8541", "ahmed#923", "ahmed#924", "ahmed#946", "aladab_almufrad#922", "aladab_almufrad#928", "bukhari#5988", "ibnmajah#3450", "riyad_assalihin#199", "tirmidhi#2810"],
            ["abudawud#5029", "aladab_almufrad#920", "aladab_almufrad#929", "bukhari#3153", "bukhari#5987", "bukhari#5990", "muslim#7304", "riyad_assalihin#198", "tirmidhi#2821"],
            ["abudawud#5040", "ahmed#12701", "aladab_almufrad#932", "bukhari#5985", "bukhari#5989", "darimi#1928", "ibnmajah#3448", "muslim#7300", "riyad_assalihin#201", "tirmidhi#2813"],
            ["ahmed#19583", "aladab_almufrad#942", "muslim#7302", "riyad_assalihin#200"],
        ]),
        Row(id: "congregation", question: "What is the reward for praying in congregation?", musts: [
            ["ahmed#11427", "ahmed#11435", "ahmed#5242", "ahmed#5688", "ahmed#5829", "bukhari#629", "bukhari#630", "bukhari#633", "darimi#600", "ibnmajah#522", "ibnmajah#523", "mishkat_almasabih#990", "muslim#1371", "muslim#1372", "nasai#838", "riyad_assalihin#384", "tirmidhi#214", "tirmidhi#215"],
            ["abudawud#558", "ahmed#10063", "ahmed#10207", "ahmed#10213", "ahmed#10215", "ahmed#11427", "ahmed#11435", "ahmed#7098", "ahmed#7342", "ahmed#8031", "ahmed#9029", "ahmed#9059", "bukhari#2043", "bukhari#4510", "bukhari#468", "bukhari#629", "bukhari#630", "bukhari#631", "bukhari#632", "darimi#600", "ibnmajah#14", "ibnmajah#403", "ibnmajah#507", "ibnmajah#519", "ibnmajah#520", "ibnmajah#521", "ibnmajah#523", "ibnmajah#532", "mishkat_almasabih#653", "mishkat_almasabih#990", "muslim#1366", "muslim#1367", "muslim#1369", "muslim#1372", "muslim#1400", "muslim#1402", "nasai#487", "nasai#734", "nasai#839", "riyad_assalihin#1226", "riyad_assalihin#385", "tirmidhi#215"],
            ["abudawud#554", "ahmed#385", "ahmed#386", "ahmed#459", "darimi#549", "mishkat_almasabih#584", "muslim#1385", "riyad_assalihin#391", "tirmidhi#220"],
            ["abudawud#549", "ahmed#3538", "ahmed#3850", "ahmed#3893", "ahmed#4265", "ibnmajah#510", "mishkat_almasabih#1010", "muslim#1381", "muslim#1382", "nasai#850", "riyad_assalihin#389"],
        ]),
        Row(id: "mom-dad", question: "How should I treat my mom and dad?", musts: [
            ["17:23"],
            ["17:24"],
            ["31:14"],
            ["46:15"],
            ["abudawud#5140", "ahmed#19915", "ahmed#19919", "ahmed#19935", "aladab_almufrad#2", "aladab_almufrad#4", "bukhari#5742", "ibnmajah#3393", "muslim#6340", "riyad_assalihin#1532", "tirmidhi#1962"],
            ["ahmed#26984", "ahmed#3804", "ahmed#3912", "ahmed#4098", "ahmed#4134", "ahmed#4154", "ahmed#4224", "aladab_almufrad#0", "bukhari#2669", "bukhari#516", "bukhari#5741", "bukhari#7247", "mishkat_almasabih#525", "muslim#157", "muslim#159", "nasai#611", "riyad_assalihin#1528", "riyad_assalihin#394", "riyad_assalihin#606", "tirmidhi#169", "tirmidhi#1963"],
            ["ahmed#20272", "ahmed#20281", "aladab_almufrad#14", "bukhari#2548", "bukhari#5747", "bukhari#6037", "bukhari#6038", "bukhari#6662", "bulugh_almaram#1600", "muslim#164", "riyad_assalihin#1552", "riyad_assalihin#870", "tirmidhi#1966", "tirmidhi#2368", "tirmidhi#3102"],
        ]),
        Row(id: "temper-kids", question: "I keep losing my temper with my kids", musts: [
            ["3:134"],
            ["ahmed#10611", "ahmed#7132", "ahmed#7551", "aladab_almufrad#1319", "bukhari#5881", "muslim#6479", "muslim#6480", "riyad_assalihin#1261", "riyad_assalihin#1862"],
            ["bukhari#5883", "nawawi40#15", "riyad_assalihin#1264", "riyad_assalihin#1854"],
            ["abudawud#4782", "ahmed#22000", "aladab_almufrad#1322", "bukhari#3146", "bukhari#5882", "mishkat_almasabih#2312", "muslim#6482", "riyad_assalihin#1262"],
            ["abudawud#4783", "ahmed#21234"],
            ["abudawud#5219", "ahmed#10582", "aladab_almufrad#90", "bukhari#5768", "muslim#5871", "riyad_assalihin#1441", "riyad_assalihin#213", "tirmidhi#1807", "tirmidhi#1978"],
            ["ahmed#24822", "ahmed#25270", "aladab_almufrad#470", "aladab_almufrad#476", "muslim#6439", "riyad_assalihin#1850"],
            ["abudawud#4808", "ahmed#16698", "ahmed#16701", "ahmed#23974", "ahmed#23975", "ahmed#24437", "ahmed#25517", "ahmed#857", "aladab_almufrad#463", "aladab_almufrad#473", "bukhari#5795", "bukhari#6020", "bukhari#6155", "bukhari#6669", "darimi#2057", "darimi#2058", "ibnmajah#3423", "ibnmajah#3424", "muslim#5509", "muslim#6438", "riyad_assalihin#1848", "riyad_assalihin#1849", "tirmidhi#2770"],
        ]),
        Row(id: "bad-things", question: "Why do bad things happen to good people?", musts: [
            ["2:155"],
            ["29:2"],
            ["2:214"],
            ["21:35"],
            ["ahmed#1527", "ibnmajah#3759", "tirmidhi#2467"],
            ["muslim#7313", "riyad_assalihin#1243"],
            ["ahmed#11047", "ahmed#11356", "ahmed#11675", "ahmed#7937", "ahmed#8334", "aladab_almufrad#493", "bukhari#5427", "mishkat_almasabih#1456", "muslim#6405", "riyad_assalihin#1253"],
            ["ahmed#13311", "ahmed#16733", "ahmed#16742", "ahmed#16745", "ahmed#16756", "ahmed#16774", "ahmed#16790", "ahmed#16805", "ahmed#16824", "ahmed#16826", "ahmed#2708", "ahmed#7107", "ahmed#7148", "bukhari#2987", "bukhari#5430", "bukhari#70", "bukhari#7034", "darimi#1973", "darimi#2982", "darimi#2983", "darimi#2984", "ibnmajah#4298", "mishkat_almasabih#1455", "mishkat_almasabih#190", "muslim#2272", "muslim#2275", "muslim#4819", "riyad_assalihin#1255", "riyad_assalihin#696", "tirmidhi#2714"],
        ]),
        Row(id: "after-die", question: "What happens after we die?", musts: [
            ["23:100"],
            ["14:27"],
            ["3:185"],
            ["39:68"],
            ["abudawud#3231", "ahmed#12175", "ahmed#13349", "bukhari#1292", "bukhari#1325", "mishkat_almasabih#118", "muslim#7036", "nasai#2053", "nasai#2054", "nasai#2055"],
            ["abudawud#4754", "ahmed#18425", "ahmed#18515", "ahmed#8473", "mishkat_almasabih#123", "mishkat_almasabih#1547"],
            ["bukhari#1320"],
            ["ahmed#4568", "ahmed#5029", "ahmed#5834", "ahmed#5967", "bukhari#1330", "bukhari#3106", "ibnmajah#4007", "mishkat_almasabih#119", "muslim#7031", "nasai#2074", "nasai#2076", "tirmidhi#1073"],
        ]),
        Row(id: "forgive-me", question: "I did something really bad, will Allah forgive me?", musts: [
            ["39:53"],
            ["4:110"],
            ["25:70"],
            ["3:135"],
            ["mishkat_almasabih#2234", "nawawi40#41", "qudsi40#33", "riyad_assalihin#1198", "riyad_assalihin#1658", "tirmidhi#3279", "tirmidhi#3623", "tirmidhi#964"],
            ["bukhari#6071", "mishkat_almasabih#2230", "muslim#6789", "riyad_assalihin#1231"],
            ["bukhari#3323", "mishkat_almasabih#2225", "muslim#6834", "riyad_assalihin#1236"],
            ["ahmed#19416", "ahmed#19506", "mishkat_almasabih#2227", "muslim#6816", "riyad_assalihin#1232", "riyad_assalihin#1653"],
        ]),
        Row(id: "worry-future", question: "How do I stop worrying about the future?", musts: [
            ["65:3"],
            ["9:51"],
            ["11:6"],
            ["ahmed#198", "ahmed#348", "ahmed#351", "ibnmajah#3901", "riyad_assalihin#1295", "tirmidhi#2412", "tirmidhi#3279", "tirmidhi#964"],
            ["ahmed#2587", "nawawi40#18", "riyad_assalihin#1278", "tirmidhi#2585"],
            ["tirmidhi#2586", "tirmidhi#3279", "tirmidhi#653", "tirmidhi#964"],
            ["abudawud#1541", "abudawud#2995", "abudawud#3972", "ahmed#12519", "ahmed#13207", "ahmed#13268", "ahmed#13426", "aladab_almufrad#673", "aladab_almufrad#802", "bukhari#2152", "bukhari#2776", "bukhari#4034", "bukhari#5210", "bukhari#6125", "bukhari#6131", "mishkat_almasabih#2351", "nasai#5457", "nasai#5458", "nasai#5461", "nasai#5484", "nasai#5511", "tirmidhi#3567"],
            ["ibnmajah#3905", "ibnmajah#4157", "muslim#6608", "riyad_assalihin#1316"],
        ]),
        Row(id: "two-prayers-trip", question: "Can I pray two prayers together on a trip?", musts: [
            ["bukhari#1074", "mishkat_almasabih#1266"],
            ["abudawud#1218", "ahmed#13486", "ahmed#13701", "bukhari#1078", "bukhari#1079", "muslim#1519", "nasai#587"],
            ["ahmed#4441", "ahmed#4452", "ahmed#5215", "ahmed#5426", "ahmed#5700", "ahmed#5746", "ahmed#6262", "bukhari#1059", "bukhari#1073", "bukhari#1076", "darimi#839", "muslim#1515", "muslim#1516", "muslim#1517", "muslim#1518", "nasai#593", "nasai#599", "nasai#600", "nasai#601", "tirmidhi#554"],
            ["abudawud#1206", "ahmed#12312", "ahmed#21887", "ahmed#21901", "ahmed#21925", "ahmed#21951", "ahmed#21959", "ahmed#3312", "ibnmajah#803", "muslim#1524", "muslim#1525", "muslim#5795", "nasai#588"],
            ["abudawud#1220", "ahmed#21983", "tirmidhi#552"],
            ["bukhari#1621"],
        ]),
        Row(id: "husband-money", question: "My husband does not give me money for the house", musts: [
            ["4:34"],
            ["2:233"],
            ["65:7"],
            ["abudawud#3532", "ahmed#24001", "ahmed#24115", "ahmed#25597", "bukhari#2128", "bukhari#5149", "bukhari#5155", "bukhari#6909", "darimi#1538", "ibnmajah#2026", "mishkat_almasabih#3209", "muslim#4346", "nasai#5428", "riyad_assalihin#855"],
            ["abudawud#1256", "abudawud#1905", "abudawud#3969", "ahmed#15073", "ahmed#23924", "ahmed#25802", "ahmed#2672", "ahmed#3811", "ahmed#4731", "ahmed#4805", "ahmed#4907", "ahmed#4929", "ahmed#4934", "ahmed#4996", "ahmed#5064", "ahmed#5418", "ahmed#6872", "bukhari#1494", "bulugh_almaram#849", "darimi#1109", "darimi#1148", "ibnmajah#2654", "ibnmajah#2809", "ibnmajah#566", "ibnmajah#881", "ibnmajah#899", "mishkat_almasabih#2445", "muslim#1583", "muslim#2832", "nasai#2752", "nasai#2753", "nasai#2755", "nasai#2975", "nasai#2986", "nasai#3059", "nasai#3081", "nasai#605", "nasai#656", "nasai#657", "nasai#946"],
            ["abudawud#2142", "ahmed#19898", "ahmed#19900", "ahmed#19909", "ahmed#19914", "ibnmajah#1583", "mishkat_almasabih#3129", "riyad_assalihin#1493"],
            ["abudawud#1692", "ahmed#6403", "ahmed#6737", "ahmed#6751", "mishkat_almasabih#3213", "muslim#2195", "riyad_assalihin#1510"],
            ["mishkat_almasabih#1840", "muslim#2194", "riyad_assalihin#1505"],
        ]),
        Row(id: "zina-punishment", question: "What is the punishment for zina?", musts: [
            ["24:2"],
            ["24:4"],
            ["4:15"],
            ["abudawud#4416", "ahmed#15808", "ahmed#22560", "ahmed#22597", "ahmed#22609", "ahmed#22629", "ahmed#22675", "bulugh_almaram#1574", "darimi#1603", "ibnmajah#2285", "mishkat_almasabih#3413", "muslim#4283", "muslim#4285", "tirmidhi#1453"],
            ["abudawud#4419", "ahmed#264", "ahmed#368", "bukhari#2365", "bukhari#6579", "bukhari#6580", "bulugh_almaram#1577", "darimi#1598", "darimi#1599", "ibnmajah#2288", "mishkat_almasabih#3412", "muslim#4287", "tirmidhi#1449"],
            ["abudawud#4446", "ahmed#16933", "ahmed#16937", "bukhari#2225", "bukhari#2586", "bukhari#2613", "bukhari#6391", "bukhari#6578", "bukhari#6584", "bukhari#6589", "bukhari#6605", "bukhari#6921", "bukhari#6984", "bukhari#7002", "bulugh_almaram#1573", "darimi#1593", "ibnmajah#2284", "mishkat_almasabih#3410", "muslim#4304", "nasai#5418", "nasai#5419", "tirmidhi#1446", "tirmidhi#1450"],
            ["abudawud#4423", "abudawud#4428", "ahmed#2351", "bukhari#6576", "bulugh_almaram#1576", "mishkat_almasabih#3416", "muslim#4293"],
            ["abudawud#4443", "mishkat_almasabih#3417", "muslim#4300", "muslim#4301"],
        ]),
        Row(id: "kill-disbelievers", question: "What does the Quran say about killing the disbelievers?", musts: [
            ["2:190"],
            ["2:191"],
            ["2:193"],
            ["9:5"],
            ["9:6"],
            ["22:39"],
            ["8:61"],
            ["60:8"],
        ]),
        Row(id: "hit-wife", question: "Can a man hit his wife?", musts: [
            ["4:34"],
            ["4:35"],
            ["4:19"],
            ["abudawud#4787", "ahmed#23918", "ahmed#25599", "ahmed#25807", "ahmed#25840", "darimi#1500", "ibnmajah#1717", "mishkat_almasabih#4858", "muslim#5893", "riyad_assalihin#1859"],
            ["abudawud#1256", "abudawud#1905", "abudawud#3969", "ahmed#15073", "ahmed#15961", "ahmed#23924", "ahmed#25802", "ahmed#2672", "ahmed#3811", "ahmed#4731", "ahmed#4805", "ahmed#4907", "ahmed#4929", "ahmed#4934", "ahmed#4996", "ahmed#5064", "ahmed#5418", "ahmed#6872", "bukhari#1494", "bulugh_almaram#849", "darimi#1109", "darimi#1148", "ibnmajah#1584", "ibnmajah#2404", "ibnmajah#2654", "ibnmajah#2809", "ibnmajah#566", "ibnmajah#881", "ibnmajah#899", "mishkat_almasabih#2445", "mishkat_almasabih#788", "muslim#1583", "muslim#2832", "nasai#2752", "nasai#2753", "nasai#2755", "nasai#2975", "nasai#2986", "nasai#3059", "nasai#3081", "nasai#605", "nasai#656", "nasai#657", "nasai#946", "riyad_assalihin#1492", "tirmidhi#1165", "tirmidhi#3170"],
            ["ahmed#16118", "ahmed#16119", "bukhari#4734", "bukhari#4995", "bukhari#5812", "ibnmajah#1716", "mishkat_almasabih#3113", "muslim#7011", "riyad_assalihin#1490", "tirmidhi#3426"],
            ["abudawud#2146", "darimi#1501", "ibnmajah#1718", "mishkat_almasabih#3131", "riyad_assalihin#1495"],
            ["abudawud#2142", "ahmed#19898", "ahmed#19900", "ahmed#19909", "ahmed#19914", "ibnmajah#1583", "mishkat_almasabih#3129", "riyad_assalihin#1493"],
        ]),
        Row(id: "homosexuality", question: "What does Islam say about homosexuality?", musts: [
            ["7:80"],
            ["7:81"],
            ["26:165"],
            ["26:166"],
            ["4:16"],
            ["abudawud#4463", "ahmed#2650", "bulugh_almaram#1584", "ibnmajah#2296", "mishkat_almasabih#3430", "tirmidhi#1477", "tirmidhi#1955"],
            ["ahmed#14994", "ibnmajah#2298", "mishkat_almasabih#3432", "tirmidhi#1478"],
            ["abudawud#4929", "mishkat_almasabih#4293"],
        ]),
    ]
}
