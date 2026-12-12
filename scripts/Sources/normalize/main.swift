/*
  Puts the corpus into NFC, the Unicode normalization form Makhzan is published in.

  swift run normalize           rewrites any file that is not in NFC
  swift run normalize --check   changes nothing, and exits with an error if a file needs fixing

  Run from the scripts directory. Both modes also report invalid XML and Arabic presentation
  forms (positional glyphs that should be written as ordinary letters), which need a manual fix.
*/

import Foundation

let checkOnly = CommandLine.arguments.contains("--check")

let textDirectoryURL = URL(fileURLWithPath: "../text/")
let textFiles = try! FileManager.default.contentsOfDirectory(at: textDirectoryURL,
                                                             includingPropertiesForKeys: nil,
                                                             options: [.skipsHiddenFiles])

// word lists used to edit the corpus are matched code point by code point, so they need NFC too
let wordListFiles = ["./Sources/stringReplacer/replacements",
                     "./Sources/wordBreakingValidator/approveList"].map { URL(fileURLWithPath: $0) }

// positional letter forms. Ligatures and symbols such as ﷲ and ﷺ are used deliberately, so the
// ranges holding them are left out
func isPresentationLetter(_ scalar: Unicode.Scalar) -> Bool {
    return (0xFB50...0xFBB1).contains(scalar.value) || (0xFE70...0xFEFC).contains(scalar.value)
}

var failures = 0
var rewritten = 0

func report(_ file: URL, _ problem: String) {
    print("\(file.lastPathComponent): \(problem)")
    failures += 1
}

for file in (textFiles + wordListFiles).sorted(by: { $0.path < $1.path }) {

    // decoding the bytes directly keeps any byte order mark in place
    let contents = String(decoding: try! Data(contentsOf: file), as: UTF8.self)

    if file.pathExtension == "xml" {
        do {
            let _ = try XMLDocument(xmlString: contents, options: .documentIncludeContentTypeDeclaration)
        } catch {
            report(file, "invalid XML")
            continue
        }
        if contents.unicodeScalars.contains(where: isPresentationLetter) {
            report(file, "contains Arabic presentation forms")
        }
    }

    // compare bytes: Swift's == treats NFC and NFD strings as equal
    let normalized = contents.precomposedStringWithCanonicalMapping
    if normalized.utf8.elementsEqual(contents.utf8) { continue }

    if checkOnly {
        report(file, "not in NFC")
    } else {
        try! normalized.write(to: file, atomically: true, encoding: .utf8)
        rewritten += 1
    }
}

if !checkOnly { print("Normalized \(rewritten) files") }
if failures > 0 {
    print("\(failures) problems found")
    exit(1)
}
