import AVFoundation
import ImageIO
import XCTest
@testable import Runner

class RunnerTests: XCTestCase {
  func testFrameContract() throws {
    var arguments = ["width": 1080, "height": 1920, "fps": 30, "frames": 90, "stillIndex": 45]
    let settings = try LiveMovie.Settings(arguments)
    XCTAssertEqual(settings.time(settings.stillIndex).seconds, 1.5)
    XCTAssertEqual(settings.time(settings.frames).seconds, 3)
    arguments["stillIndex"] = 90
    XCTAssertThrowsError(try LiveMovie.Settings(arguments))
    arguments["stillIndex"] = 0
    arguments["width"] = Int.max
    XCTAssertThrowsError(try LiveMovie.Settings(arguments))
  }

  func testLivePhotoResources() async throws {
    let settings = try LiveMovie.Settings([
      "width": 320, "height": 480, "fps": 30, "frames": 6, "stillIndex": 3,
    ])
    let movie = try LiveMovie(settings)
    try await movie.start()
    for _ in 0..<6 {
      try await movie.append(Data(repeating: 255, count: 320 * 480 * 4))
    }
    let jpeg = try await movie.finish()
    let source = try XCTUnwrap(CGImageSourceCreateWithData(jpeg as CFData, nil))
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any]
    let maker = properties?[kCGImagePropertyMakerAppleDictionary as String] as? [String: Any]
    let identifier = try XCTUnwrap(maker?["17"] as? String)

    let asset = AVURLAsset(url: movie.url)
    let metadata = try await asset.load(.metadata)
    let contentID = try XCTUnwrap(metadata.first { $0.identifier == .quickTimeMetadataContentIdentifier })
    let value = try await contentID.load(.stringValue)
    XCTAssertEqual(value, identifier)
    let duration = try await asset.load(.duration)
    XCTAssertEqual(duration.seconds, 6.0 / 30, accuracy: 0.001)

    let tracks = try await asset.loadTracks(withMediaType: .metadata)
    let output = AVAssetReaderTrackOutput(track: try XCTUnwrap(tracks.first), outputSettings: nil)
    let groups = AVAssetReaderOutputMetadataAdaptor(assetReaderTrackOutput: output)
    let reader = try AVAssetReader(asset: asset)
    reader.add(output)
    XCTAssertTrue(reader.startReading())
    let group = try XCTUnwrap(groups.nextTimedMetadataGroup())
    XCTAssertEqual(group.timeRange.start.seconds, 3.0 / 30, accuracy: 0.001)
    XCTAssertEqual(group.items.first?.key as? String, "com.apple.quicktime.still-image-time")
    withExtendedLifetime(movie) {}
  }
}
