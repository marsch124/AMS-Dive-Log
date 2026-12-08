import XCTest
@testable import DiveCore

final class DiveMediaTests: XCTestCase {
    private func file(_ id: String, kind: String, ext: String) -> FileRef {
        var f = FileRef(); f.id = id; f.kind = kind; f.ext = ext; return f
    }

    func testPicturesAndVideosSplitAndSignatureSkipsVideos() {
        var a = AppData()
        a.files = [file("v1", kind: "video", ext: "mov"), file("p1", kind: "photo", ext: "jpg"), file("p2", kind: "photo", ext: "jpg"),
                   file("v2", kind: "photo", ext: "mp4"), file("p3", kind: "photo", ext: "jpg")]
        var d = Dive(); d.photoFileIDs = ["v1", "p1", "p2", "v2", "p3"]
        XCTAssertEqual(DiveMedia.pictures(d, in: a), ["p1", "p2", "p3"])
        XCTAssertEqual(DiveMedia.videos(d, in: a), ["v1", "v2"])
        XCTAssertEqual(DiveMedia.signature(d, in: a), ["p1", "p2", "p3"])

        let moved = DiveMedia.makingSignature("p3", of: d)
        XCTAssertEqual(moved.photoFileIDs, ["p3", "v1", "p1", "p2", "v2"])
        XCTAssertEqual(DiveMedia.signature(moved, in: a), ["p3", "p1", "p2"])
        XCTAssertEqual(DiveMedia.makingSignature("p3", of: moved).photoFileIDs, moved.photoFileIDs)
    }
}
