import Foundation
import Testing
import UniformTypeIdentifiers

@testable import file_picker_darwin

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
