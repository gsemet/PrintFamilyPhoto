// Writes synthetic JPEGs for the benchmarks: many small ones (a large library) and a few 12-megapixel
// ones (the size of a phone photo), each with an EXIF capture date. The large ones have the newest dates.
// Usage: swift scripts/make-bench-photos.swift <sample photo folder> <destination> <small count> <large count>
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 5, let smallCount = Int(arguments[3]), let largeCount = Int(arguments[4]) else {
    FileHandle.standardError.write(Data("usage: make-bench-photos.swift <samples> <destination> <small> <large>\n".utf8))
    exit(2)
}
let samples = URL(fileURLWithPath: arguments[1])
let destination = URL(fileURLWithPath: arguments[2])
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)

let images: [CGImage] = try FileManager.default.contentsOfDirectory(atPath: samples.path)
    .filter { $0.hasSuffix(".jpg") }
    .sorted()
    .compactMap { name in
        CGImageSourceCreateWithURL(samples.appendingPathComponent(name) as CFURL, nil)
            .flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
    }
guard !images.isEmpty else { exit(1) }

let exifDate = DateFormatter()
exifDate.locale = Locale(identifier: "en_US_POSIX")
exifDate.timeZone = TimeZone(secondsFromGMT: 0)
exifDate.dateFormat = "yyyy:MM:dd HH:mm:ss"
let firstDate = Date(timeIntervalSince1970: 1_262_304_000) // 2010-01-01
let total = smallCount + largeCount

func write(index: Int, width: Int, height: Int, name: String) {
    guard let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { return }
    context.draw(images[index % images.count], in: CGRect(x: 0, y: 0, width: width, height: height))
    // A tint that depends on the index makes every file different, so that Photos keeps them all.
    context.setFillColor(red: CGFloat(index % 251) / 250, green: CGFloat(index % 241) / 240,
                         blue: CGFloat(index % 239) / 238, alpha: 0.35)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height / 3))
    let url = destination.appendingPathComponent(name)
    guard let image = context.makeImage(),
          let output = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { return }
    let text = exifDate.string(from: firstDate.addingTimeInterval(Double(index) * 500_000_000 / Double(total)))
    let properties: [CFString: Any] = [
        kCGImageDestinationLossyCompressionQuality: 0.85,
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: text]
    ]
    CGImageDestinationAddImage(output, image, properties as CFDictionary)
    CGImageDestinationFinalize(output)
}

DispatchQueue.concurrentPerform(iterations: total) { index in
    autoreleasepool {
        let name = String(format: "bench-%06d.jpg", index)
        if index < smallCount {
            write(index: index, width: 1024, height: 768, name: name)
        } else {
            write(index: index, width: 4032, height: 3024, name: name)
        }
    }
}
print("\(smallCount) small and \(largeCount) large photos written")
