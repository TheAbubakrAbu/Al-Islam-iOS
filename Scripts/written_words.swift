// swiftc iPhone/Helpers/UI/ArabicWriting.swift Scripts/written_words.swift -parse-as-library
//
// One Arabic word a line in, the same word as the app writes it out (its vowels on their letters, Quranic Sukoon and Quranic Madd, `ArabicWriting`):
// patch_crowded_marks.py measures those words too, and asks the app's own code for them.
import Foundation

@main
struct WrittenWords {
    static func main() {
        var out = ""
        while let word = readLine() { out += ArabicWriting.written(word, [.typing, .sukoon, .madd]) + "\n" }
        FileHandle.standardOutput.write(Data(out.utf8))
    }
}
