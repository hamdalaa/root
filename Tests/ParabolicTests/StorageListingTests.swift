import Foundation
import Testing
@testable import Parabolic

@Suite struct StorageListingTests {
    private let folder = URL(fileURLWithPath: "/synthetic", isDirectory: true)

    private func check(_ rows: [StorageItem], keep: Int) {
        let sorted = rows.sorted(by: StorageListing.order)
        let tail = sorted.dropFirst(keep)
        let expected = StorageListing(folder: folder, items: Array(sorted.prefix(keep)),
                                      otherBytes: tail.reduce(0) { $0 + $1.bytes },
                                      otherCount: tail.reduce(0) { $0 + max(1, $1.fileCount) },
                                      unreadable: 5, unreadableSamples: ["sample"], skippedVolumes: 2,
                                      isComplete: false, selfBytes: 1024)
        let listing = StorageListing.make(folder: folder, items: rows, unreadable: 5,
                                          unreadableSamples: ["sample"], skippedVolumes: 2, selfBytes: 1024,
                                          keep: keep, isComplete: false)
        #expect(listing == expected)
    }

    @Test func limitsAndStableLocalizedTies() {
        let names = ["x10", "x2", "é", "e\u{301}", "صورة 10", "صورة 2", "X", "x", "x2"]
        let rows = (0..<219).map { i in
            StorageItem(url: folder.appendingPathComponent(names[i % names.count], isDirectory: false),
                        kind: .file, bytes: 4096, fileCount: i, unreadable: i % 3)
        }
        check([], keep: 0)
        check([], keep: StorageListing.keep)
        for limit in [0, 1, 2, 7, 20, 90, 109, 218, 219, 400, Int.max] {
            check(rows, keep: limit)
        }
    }

    @Test func identicalNamesAtCutoffKeepEarlierRows() {
        let rows = (0..<2000).map { i -> StorageItem in
            let item = folder.appendingPathComponent("same", isDirectory: false)
            return StorageItem(url: item, kind: .file, bytes: Int64(i / 17), fileCount: i)
        }
        check(rows, keep: StorageListing.keep)
        check(rows, keep: 1)
        check(rows, keep: 1000)
        check(rows, keep: 1001)
    }

    @Test func mixedSizesAndOrdersCrossMultipleBatches() {
        let rows = (0..<5000).map { i -> StorageItem in
            let number = (i * 7919) % 5000
            let url = folder.appendingPathComponent("item-\(number)", isDirectory: false)
            return StorageItem(url: url, kind: i.isMultiple(of: 3) ? .file : .folder,
                               bytes: Int64(number % 19) * 4096, fileCount: i % 5, isSizing: i.isMultiple(of: 7))
        }
        let sorted = rows.sorted(by: StorageListing.order)
        check(rows, keep: StorageListing.keep)
        check(sorted, keep: StorageListing.keep)
        check(Array(sorted.reversed()), keep: StorageListing.keep)
        check(rows, keep: .max)
    }
}
