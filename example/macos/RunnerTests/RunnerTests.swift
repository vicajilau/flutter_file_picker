import Foundation
import Testing
import UniformTypeIdentifiers

@testable import file_picker_darwin

@Suite("PickerTemporaryFiles")
struct PickerTemporaryFilesTests {
    @Test("Repeated exports have separate destinations and preserve the extension")
    func separateExports() {
        let first = PickerTemporaryFiles.uniqueExportURL(fileName: "report.pdf")
        let second = PickerTemporaryFiles.uniqueExportURL(fileName: "report.pdf")
        #expect(first != second)
        #expect(first.lastPathComponent == "report.pdf")
        #expect(first.deletingLastPathComponent().deletingLastPathComponent()
            == PickerTemporaryFiles.root())
    }

    @Test("Export names cannot escape the plugin directory")
    func confinedNames() {
        for name in ["../../report.pdf", "/tmp/report.pdf", "", ".", ".."] {
            let file = PickerTemporaryFiles.uniqueExportURL(fileName: name)
            #expect(file.deletingLastPathComponent().deletingLastPathComponent()
                == PickerTemporaryFiles.root())
            #expect(!file.lastPathComponent.isEmpty)
            #expect(file.lastPathComponent != ".")
            #expect(file.lastPathComponent != "..")
        }
    }

    @Test("Clearing picker files preserves unrelated host temporary files")
    func preservesHostFiles() throws {
        let manager = FileManager.default
        let temporary = manager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: temporary) }
        let hostFile = temporary.appendingPathComponent("host.txt")
        try Data([1]).write(to: hostFile)
        let export = PickerTemporaryFiles.uniqueExportURL(fileName: "report.pdf", in: temporary)
        try manager.createDirectory(at: export.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([2]).write(to: export)

        try PickerTemporaryFiles.clear(in: temporary)
        #expect(manager.fileExists(atPath: hostFile.path))
        #expect(!manager.fileExists(atPath: export.path))
        try PickerTemporaryFiles.clear(in: temporary)
    }

    @Test("Clearing during a save keeps the file being exported")
    func keepsTheOpenExport() throws {
        let manager = FileManager.default
        let temporary = manager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: temporary) }
        let open = PickerTemporaryFiles.uniqueExportURL(fileName: "report.pdf", in: temporary)
        let other = PickerTemporaryFiles.uniqueExportURL(fileName: "report.pdf", in: temporary)
        for file in [open, other] {
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data([2]).write(to: file)
        }
        let picked = PickerTemporaryFiles.root(in: temporary).appendingPathComponent("picked.txt")
        try Data([3]).write(to: picked)

        try PickerTemporaryFiles.clear(keeping: open, in: temporary)
        #expect(manager.fileExists(atPath: open.path))
        #expect(!manager.fileExists(atPath: other.deletingLastPathComponent().path))
        #expect(!manager.fileExists(atPath: picked.path))
    }

    @Test("Removing an export deletes its directory and nothing else")
    func removesOnlyTheExport() throws {
        let manager = FileManager.default
        let temporary = manager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: temporary) }
        let hostFile = temporary.appendingPathComponent("host.txt")
        try Data([1]).write(to: hostFile)
        let kept = PickerTemporaryFiles.uniqueExportURL(fileName: "kept.pdf", in: temporary)
        let removed = PickerTemporaryFiles.uniqueExportURL(fileName: "report.pdf", in: temporary)
        for file in [kept, removed] {
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data([2]).write(to: file)
        }

        PickerTemporaryFiles.removeExport(removed, in: temporary)
        #expect(!manager.fileExists(atPath: removed.path))
        #expect(!manager.fileExists(atPath: removed.deletingLastPathComponent().path))
        #expect(manager.fileExists(atPath: kept.path))
        #expect(manager.fileExists(atPath: hostFile.path))

        // A second removal, of a file that is already gone, does nothing.
        PickerTemporaryFiles.removeExport(removed, in: temporary)
    }

    @Test("Removing a file outside the plugin directory does nothing")
    func ignoresOtherFiles() throws {
        let manager = FileManager.default
        let temporary = manager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let other = temporary.appendingPathComponent("other", isDirectory: true)
        try manager.createDirectory(at: other, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: temporary) }
        let file = other.appendingPathComponent("data.txt")
        try Data([1]).write(to: file)

        PickerTemporaryFiles.removeExport(file, in: temporary)
        #expect(manager.fileExists(atPath: file.path))
    }
}

/// Unit tests for the parts of the native implementation that do not depend
/// on a system picker, which tests cannot drive.
@Suite("PickOutcome")
struct PickOutcomeTests {
    @Test("Nothing picked is a cancellation")
    func nothingPicked() {
        let outcome = PickOutcome<String>.resolve(pickedCount: 0, loaded: [])
        guard case .cancelled = outcome else {
            Issue.record("Expected cancelled, got \(outcome)")
            return
        }
    }

    @Test("Every picked item loaded")
    func everythingLoaded() {
        let outcome = PickOutcome.resolve(pickedCount: 2, loaded: ["a", "b"])
        guard case .loaded(let items) = outcome else {
            Issue.record("Expected loaded, got \(outcome)")
            return
        }
        #expect(items == ["a", "b"])
    }

    // Picking items that cannot be loaded, such as iCloud only photos while
    // offline, must not look like a cancellation (#2248).
    @Test("Nothing loaded is a failure, not a cancellation")
    func nothingLoaded() {
        let outcome = PickOutcome<String>.resolve(pickedCount: 2, loaded: [])
        guard case .loadFailed = outcome else {
            Issue.record("Expected loadFailed, got \(outcome)")
            return
        }
    }

    @Test("Partial failures keep the loaded items")
    func partialFailure() {
        let outcome = PickOutcome.resolve(pickedCount: 3, loaded: ["a"])
        guard case .loaded(let items) = outcome else {
            Issue.record("Expected loaded, got \(outcome)")
            return
        }
        #expect(items == ["a"])
    }
}

@Suite("PendingRequest")
struct PendingRequestTests {
    // A picker swiped away while still appearing can leave without any
    // delegate callback (#2291).
    @Test("A shown picker that is gone without a callback is stale")
    func pickerGone() {
        #expect(PendingRequest.isStale(
            wasPresented: true, isStillPresented: false, isLoadingPickedItems: false))
    }

    @Test("A picker still on screen is not stale")
    func pickerStillShown() {
        #expect(!PendingRequest.isStale(
            wasPresented: true, isStillPresented: true, isLoadingPickedItems: false))
    }

    @Test("A request whose picker is not shown yet is not stale")
    func pickerNotShownYet() {
        #expect(!PendingRequest.isStale(
            wasPresented: false, isStillPresented: false, isLoadingPickedItems: false))
    }

    @Test("A request still loading its picked items is not stale")
    func stillLoading() {
        #expect(!PendingRequest.isStale(
            wasPresented: true, isStillPresented: false, isLoadingPickedItems: true))
    }
}

@Suite("LoadFailure")
struct LoadFailureTests {
    // An error shaped like the photo picker's: a generic description, with
    // the specific cause in the errors underneath it.
    static let outOfSpace = NSError(
        domain: NSItemProvider.errorDomain,
        code: -1000,
        userInfo: [
            NSLocalizedDescriptionKey: "Cannot load representation of type public.movie",
            NSUnderlyingErrorKey: NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteOutOfSpaceError,
                userInfo: [
                    NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: 28)
                ]),
        ])

    @Test("Details carry the index, domain, code and message")
    func topLevel() {
        let details = LoadFailure(index: 2, error: Self.outOfSpace).details
        #expect(details["index"] as? Int == 2)
        #expect(details["domain"] as? String == NSItemProvider.errorDomain)
        #expect(details["code"] as? Int == -1000)
        #expect(details["message"] as? String == "Cannot load representation of type public.movie")
    }

    @Test("Details list the underlying errors, outermost first")
    func underlyingChain() {
        let details = LoadFailure(index: 0, error: Self.outOfSpace).details
        let underlying = details["underlying"] as? [[String: Any]] ?? []
        #expect(underlying.count == 2)
        #expect(underlying.first?["domain"] as? String == NSCocoaErrorDomain)
        #expect(underlying.first?["code"] as? Int == NSFileWriteOutOfSpaceError)
        #expect(underlying.last?["domain"] as? String == NSPOSIXErrorDomain)
        #expect(underlying.last?["code"] as? Int == 28)
    }

    @Test("An error with nothing underneath has no underlying list")
    func noUnderlying() {
        let error = CocoaError(.fileReadNoSuchFile)
        let details = LoadFailure(index: 0, error: error).details
        #expect(details["domain"] as? String == NSCocoaErrorDomain)
        #expect(details["code"] as? Int == CocoaError.fileReadNoSuchFile.rawValue)
        #expect(details["underlying"] == nil)
    }

    @Test("A deep chain stops at the depth limit")
    func depthLimit() {
        var error = NSError(domain: "test", code: 0)
        for code in 1...10 {
            error = NSError(domain: "test", code: code, userInfo: [NSUnderlyingErrorKey: error])
        }
        let details = LoadFailure(index: 0, error: error).details
        let underlying = details["underlying"] as? [[String: Any]] ?? []
        #expect(underlying.count == LoadFailure.maxUnderlyingDepth)
    }
}

@Suite("MediaRepresentation")
struct MediaRepresentationTests {
    // A Live Photo registers its bundle first. Loading that would bring the
    // paired video along with the still image (#2260).
    // As registered by a HEIC Live Photo, JPEG first.
    static let livePhotoTypes = [
        "com.apple.live-photo-bundle",
        "public.jpeg",
        "public.heic",
        "com.apple.private.photos.thumbnail.standard",
    ]

    @Test("A Live Photo loads its original still image, not its bundle")
    func livePhoto() {
        let identifier = MediaRepresentation.typeIdentifier(
            for: Self.livePhotoTypes)
        #expect(identifier == "public.heic")
    }

    @Test("The compatible mode loads the JPEG the picker transcodes to")
    func compatible() {
        let identifier = MediaRepresentation.typeIdentifier(
            for: Self.livePhotoTypes, preferringCompatible: true)
        #expect(identifier == "public.jpeg")
    }

    @Test("A JPEG photo loads as JPEG")
    func jpegOnly() {
        let identifier = MediaRepresentation.typeIdentifier(for: ["public.jpeg"])
        #expect(identifier == "public.jpeg")
    }

    @Test("A video loads as a video")
    func video() {
        let identifier = MediaRepresentation.typeIdentifier(
            for: ["com.apple.quicktime-movie"])
        #expect(identifier == "com.apple.quicktime-movie")
    }

    @Test("An item with no image or video falls back to any representation")
    func noMedia() {
        let identifier = MediaRepresentation.typeIdentifier(
            for: ["com.apple.live-photo-bundle", "com.example.unknown"])
        #expect(identifier == "public.item")
    }
}

// UTType(filenameExtension:) only returns types that conform to public.data,
// so the panels grayed out packages such as ".rtfd" (#2389).
@Suite("Allowed extensions")
struct AllowedExtensionsTests {
    @Test("A package with a listed extension is accepted")
    func packages() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        for (name, ext) in [("Note.rtfd", "rtfd"), ("Tool.app", "app")] {
            let package = directory.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
            let type = try #require(package.resourceValues(forKeys: [.contentTypeKey]).contentType)
            let allowed = MacOSFilePickerHandler.contentTypes(forExtensions: [ext])
            #expect(allowed.contains { type.conforms(to: $0) }, "\(name) is \(type.identifier)")
        }
    }

    // NSSavePanel appends the extension of the first allowed type.
    @Test("The type for an extension stays first, and only package types are added")
    func types() {
        #expect(MacOSFilePickerHandler.contentTypes(forExtensions: ["rtfd"])
            == [UTType(filenameExtension: "rtfd")!, .rtfd])
        let files = ["txt", "ts", "jpg", "zzunknownzz"]
        #expect(MacOSFilePickerHandler.contentTypes(forExtensions: files)
            == files.compactMap { UTType(filenameExtension: $0) })
    }
}
