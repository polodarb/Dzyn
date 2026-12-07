import AVFoundation
import DzynCore
import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())

func option(_ name: String) -> String? {
    guard let i = arguments.firstIndex(of: name), i + 1 < arguments.count else { return nil }
    return arguments[i + 1]
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

do {
    switch arguments.first {
    case "asr": try probeASR(language: option("--lang") ?? "auto", wav: option("--wav"), models: option("--models"),
                         threads: option("--threads").flatMap { Int($0) })
    default: fail("usage: dzyn-probe asr [--lang auto|ru|uk|en|ru,en] [--wav path] [--models dir] [--threads n]")
    }
} catch {
    fail("error: \(error)")
}
