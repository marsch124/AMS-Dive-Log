import Foundation

/// A dive's photos list holds photos AND videos (videos are files of kind "video", or with a video ending).
/// The first two photos (never a video) are the dive's signature pictures in the top band.
public enum DiveMedia {
    public static let videoEndings: Set<String> = ["mov", "mp4", "m4v"]
    public static func isVideo(_ f: FileRef?) -> Bool { f.map { $0.kind == "video" || videoEndings.contains($0.ext.lowercased()) } ?? false }
    public static func pictures(_ d: Dive, in data: AppData) -> [String] { d.photoFileIDs.filter { !isVideo(data.file($0)) } }
    public static func videos(_ d: Dive, in data: AppData) -> [String] { d.photoFileIDs.filter { isVideo(data.file($0)) } }
    /// How many photos stand in the dive's top band (his pick 8 Dec: three).
    public static let signatureCount = 3
    public static func signature(_ d: Dive, in data: AppData) -> [String] { Array(pictures(d, in: data).prefix(signatureCount)) }
    /// "Make it a signature picture": the photo moves to the very front of the list.
    public static func makingSignature(_ id: String, of d: Dive) -> Dive {
        var out = d
        guard let i = out.photoFileIDs.firstIndex(of: id), i > 0 else { return out }
        out.photoFileIDs.remove(at: i)
        out.photoFileIDs.insert(id, at: 0)
        return out
    }
}
