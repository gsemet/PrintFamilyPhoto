// Copies the JPEGs of a folder to another and gives each an EXIF capture date, spread over several
// years, without re-encoding the pixels. The grid sorts by date, so the sample photos end up after
// any photo the simulator ships with, and the dated print preview shows a date that is not today.
// Usage: swift scripts/set-exif-dates.swift <source folder> <destination folder>
import Foundation
import ImageIO
import UniformTypeIdentifiers

let dates = [
    "2018:03:14 10:30:00", "2019:07:22 15:05:00", "2020:12:24 19:45:00", "2021:05:09 12:10:00",
    "2022:08:15 17:20:00", "2023:10:31 18:00:00", "2024:02:29 09:15:00"
]

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: set-exif-dates.swift <source> <destination>\n".utf8))
    exit(2)
}
let source = URL(fileURLWithPath: arguments[1])
let destination = URL(fileURLWithPath: arguments[2])
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
let files = try FileManager.default.contentsOfDirectory(atPath: source.path)
    .filter { $0.hasSuffix(".jpg") }
    .sorted()
for (index, name) in files.enumerated() {
    let date = dates[index % dates.count]
    guard let input = CGImageSourceCreateWithURL(source.appendingPathComponent(name) as CFURL, nil),
          let type = CGImageSourceGetType(input),
          let output = CGImageDestinationCreateWithURL(
            destination.appendingPathComponent(name) as CFURL, type, 1, nil) else {
        FileHandle.standardError.write(Data("cannot read \(name)\n".utf8))
        exit(1)
    }
    let properties: [CFString: Any] = [
        kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifDateTimeOriginal: date,
            kCGImagePropertyExifDateTimeDigitized: date
        ],
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFDateTime: date]
    ]
    CGImageDestinationAddImageFromSource(output, input, 0, properties as CFDictionary)
    guard CGImageDestinationFinalize(output) else {
        FileHandle.standardError.write(Data("cannot write \(name)\n".utf8))
        exit(1)
    }
    print("\(name): \(date)")
}
