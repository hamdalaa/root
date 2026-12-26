// swiftc -O -swift-version 5 Sources/Parabolic/Core/Care/StorageModels.swift scripts/benchmark-storage-listing.swift -o /tmp/listing-bench
// /tmp/listing-bench
// Synthetic models only. URL construction and verification are outside the timer.
// Use CPU time to exclude time waiting for other processes on a busy Mac.
import Darwin
import Foundation

@main
struct ListingBenchmark {
    static let folder = URL(fileURLWithPath: "/synthetic", isDirectory: true)

    static func fullSort(_ rows: [StorageItem], keep: Int) -> StorageListing {
        let sorted = rows.sorted(by: StorageListing.order)
        let rest = sorted.dropFirst(keep)
        return StorageListing(folder: folder, items: Array(sorted.prefix(keep)),
                              otherBytes: rest.reduce(0) { $0 + $1.bytes },
                              otherCount: rest.reduce(0) { $0 + max(1, $1.fileCount) },
                              isComplete: true)
    }

    static func main() {
        for (name, count, keep) in [
            ("small", 100, 400), ("boundary", 405, 400), ("distinct", 10000, 400),
            ("mixed", 10000, 400), ("equal", 10000, 400), ("ascending", 10000, 400),
            ("descending", 10000, 400), ("unlimited", 10000, Int.max), ("large", 50000, 400),
        ] {
            let rows = (0..<count).map { i -> StorageItem in
                let number = name == "ascending" ? i : name == "descending" ? count - i : (i * 7919) % count
                let bytes = name == "distinct" ? number : name == "mixed" ? number % 64 : 1
                let url = folder.appendingPathComponent("item-\(number).bin", isDirectory: false)
                return StorageItem(url: url, kind: .file, bytes: Int64(bytes) * 4096, fileCount: i % 4)
            }
            let expected = fullSort(rows, keep: keep)
            var before = [Double](), after = [Double]()
            for run in 0..<8 {
                for optimized in [run.isMultiple(of: 2), !run.isMultiple(of: 2)] {
                    let start = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
                    let result = optimized
                        ? StorageListing.make(folder: folder, items: rows, keep: keep, isComplete: true)
                        : fullSort(rows, keep: keep)
                    let elapsed = Double(clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - start) / 1e6
                    precondition(result == expected, "Output mismatch: \(name)")
                    guard run > 0 else { continue }
                    if optimized { after.append(elapsed) } else { before.append(elapsed) }
                }
            }
            let old = before.sorted()[3], new = after.sorted()[3]
            print("\(name), \(count) rows, CPU", String(format: "%.3f ms -> %.3f ms (%.2fx)", old, new, old / new))
            fflush(stdout)
        }
    }
}
