import Foundation
import Photos
import UIKit
import XCTest

/// Settings given by `scripts/bench.sh` (`TEST_RUNNER_BENCH_*` environment variables).
enum BenchmarkSettings {
    static func value(_ name: String) -> String? {
        ProcessInfo.processInfo.environment["BENCH_\(name)"].flatMap { $0.isEmpty ? nil : $0 }
    }
}

/// Appends one `name metric value` line per figure to the file named by `BENCH_OUT`.
enum BenchmarkReport {
    static func record(_ name: String, _ metric: String, _ value: Double) {
        write("\(name)\t\(metric)\t\(String(format: "%.3f", value))")
    }

    static func write(_ line: String) {
        print("BENCH \(line)")
        guard let path = BenchmarkSettings.value("OUT") else { return }
        if !FileManager.default.fileExists(atPath: path) {
            FileManager.default.createFile(atPath: path, contents: nil)
        }
        guard let handle = FileHandle(forWritingAtPath: path) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data((line + "\n").utf8))
    }
}

/// Memory of this process as counted by Jetsam (`phys_footprint`), in MB.
func footprintMB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let status = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    return status == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
}

/// Samples the footprint every 5 ms on its own thread and keeps the highest value.
final class PeakFootprint: @unchecked Sendable {
    private let lock = NSLock()
    private var peak = footprintMB()
    private var running = true

    init() {
        Thread.detachNewThread { [self] in
            while lock.withLock({ running }) {
                let now = footprintMB()
                lock.withLock { peak = max(peak, now) }
                usleep(5000)
            }
        }
    }

    func stop() -> Double {
        lock.withLock {
            running = false
            return peak
        }
    }
}

/// Measures how long the main run loop stays busy between two waits: the longest one is a visible hang.
@MainActor
final class MainThreadMonitor {
    private(set) var longestMS = 0.0
    private(set) var busyMS = 0.0
    private var wokeAt = CACurrentMediaTime()
    private var observer: CFRunLoopObserver?

    func start() {
        let activities = CFRunLoopActivity.afterWaiting.rawValue | CFRunLoopActivity.beforeWaiting.rawValue
        wokeAt = CACurrentMediaTime()
        observer = CFRunLoopObserverCreateWithHandler(nil, activities, true, 0) { [weak self] _, activity in
            MainActor.assumeIsolated {
                guard let self else { return }
                if activity == .afterWaiting {
                    self.wokeAt = CACurrentMediaTime()
                } else {
                    let busy = (CACurrentMediaTime() - self.wokeAt) * 1000
                    self.busyMS += busy
                    self.longestMS = max(self.longestMS, busy)
                }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }

    func stop() {
        if let observer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) }
        observer = nil
    }
}

/// CPU time used by the calling thread, in ms: much less sensitive to a busy Mac than wall-clock time.
func threadCPUMS() -> Double {
    Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1_000_000
}

func percentile(_ values: [Double], _ fraction: Double) -> Double {
    let sorted = values.sorted()
    guard !sorted.isEmpty else { return 0 }
    return sorted[min(sorted.count - 1, Int(Double(sorted.count) * fraction))]
}

/// Library photos, oldest first, optionally only those of one width.
func libraryPhotos(width: Int = 0) -> PHFetchResult<PHAsset> {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
    if width > 0 { options.predicate = NSPredicate(format: "pixelWidth == %d", width) }
    return PHAsset.fetchAssets(with: .image, options: options)
}

/// The 12-megapixel photos made by `scripts/make-bench-photos.swift` (not those shipped with the simulator).
func largePhotos(_ count: Int) -> [PHAsset] {
    let all = libraryPhotos(width: 4032)
    return (0..<min(count, all.count)).map { all.object(at: $0) }
}

@MainActor
func descendants<View: UIView>(of view: UIView, as type: View.Type) -> [View] {
    view.subviews.flatMap { child in
        ((child as? View).map { [$0] } ?? []) + descendants(of: child, as: type)
    }
}

/// Shows `controller` in a window of its own over the app.
@MainActor
func makeWindow(_ controller: UIViewController) throws -> UIWindow {
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let window = UIWindow(windowScene: scene)
    window.rootViewController = controller
    window.windowLevel = .alert
    window.makeKeyAndVisible()
    return window
}

/// Polls `condition` every few ms while the main run loop keeps running.
@MainActor
func waitUntil(upTo seconds: Double = 60, until condition: () -> Bool) async throws {
    let deadline = CACurrentMediaTime() + seconds
    while !condition() {
        guard CACurrentMediaTime() < deadline else { return XCTFail("Timed out") }
        try await Task.sleep(nanoseconds: 2_000_000)
    }
}
