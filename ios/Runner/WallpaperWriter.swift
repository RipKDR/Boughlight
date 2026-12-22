import Accelerate
import AVFoundation
import Flutter
import ImageIO
import Photos
import UniformTypeIdentifiers

private struct ExportError: Error {
  let code: String
  let message: String

  init(_ code: String, _ message: String) {
    self.code = code
    self.message = message
  }
}

actor WallpaperWriter {
  private var movie: LiveMovie?

  @MainActor static func register(with messenger: FlutterBinaryMessenger) {
    let writer = WallpaperWriter()
    let channel = FlutterMethodChannel(name: "studio.boughlight/wallpaper", binaryMessenger: messenger)
    // Reject overlapping calls before they can queue up full-resolution frames.
    var busy = false
    channel.setMethodCallHandler { call, reply in
      guard !busy else {
        reply(FlutterError(code: "busy", message: "Wait for the previous export call.", details: nil))
        return
      }
      busy = true
      Task { @MainActor in
        let response: Any?
        do {
          response = try await writer.perform(call)
        } catch let error as ExportError {
          response = FlutterError(code: error.code, message: error.message, details: nil)
        } catch {
          response = FlutterError(code: "export_failed", message: error.localizedDescription, details: nil)
        }
        busy = false
        reply(response)
      }
    }
  }

  private func perform(_ call: FlutterMethodCall) async throws -> Any? {
    switch call.method {
    case "savePng":
      let data = try bytes(call.arguments)
      guard data.count <= 64 * 1024 * 1024,
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let type = CGImageSourceGetType(source), type as String == UTType.png.identifier,
            CGImageSourceGetCount(source) == 1,
            CGImageSourceCreateImageAtIndex(source, 0, nil) != nil,
            CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else {
        throw ExportError("invalid_png", "Expected a complete PNG image up to 64 MB.")
      }
      try await authorize()
      try await save(data)
      return "Saved to Photos."
    case "liveStart":
      guard movie == nil else {
        throw ExportError("live_active", "Finish or cancel the current Live Photo first.")
      }
      let settings = try LiveMovie.Settings(call.arguments)
      try await authorize()
      let newMovie = try LiveMovie(settings)
      try await newMovie.start()
      movie = newMovie
    case "liveFrame":
      guard let current = movie else {
        throw ExportError("no_live_photo", "Start a Live Photo before sending frames.")
      }
      do {
        try await current.append(bytes(call.arguments))
      } catch {
        movie = nil
        throw error
      }
    case "liveFinish":
      guard call.arguments == nil else {
        throw ExportError("invalid_arguments", "liveFinish takes no arguments.")
      }
      guard let current = movie else {
        throw ExportError("no_live_photo", "There is no Live Photo to finish.")
      }
      // Keep the temporary movie alive until Photos has finished reading it.
      defer { movie = nil }
      let jpeg = try await current.finish()
      try await save(jpeg, pairedVideo: current.url)
    case "liveCancel":
      guard call.arguments == nil else {
        throw ExportError("invalid_arguments", "liveCancel takes no arguments.")
      }
      movie = nil
    default:
      return FlutterMethodNotImplemented
    }
    return nil
  }

  private func bytes(_ argument: Any?) throws -> Data {
    guard let buffer = argument as? FlutterStandardTypedData, buffer.elementSize == 1 else {
      throw ExportError("invalid_arguments", "Expected a Uint8List.")
    }
    return buffer.data
  }

  private func authorize() async throws {
    switch await PHPhotoLibrary.requestAuthorization(for: .addOnly) {
    case .authorized, .limited: return
    case .restricted:
      throw ExportError("photos_restricted", "This device restricts adding photos.")
    default:
      throw ExportError("photos_denied", "Allow Boughlight to add photos in Settings, then retry.")
    }
  }

  private func save(_ data: Data, pairedVideo: URL? = nil) async throws {
    do {
      try await PHPhotoLibrary.shared().performChanges {
        let asset = PHAssetCreationRequest.forAsset()
        asset.addResource(with: .photo, data: data, options: nil)
        if let url = pairedVideo {
          asset.addResource(with: .pairedVideo, fileURL: url, options: nil)
        }
      }
    } catch {
      throw ExportError("photos_save_failed", "Photos could not save the export: \(error.localizedDescription)")
    }
  }
}

final class LiveMovie {
  struct Settings {
    let width, height, frames, stillIndex: Int
    let fps: CMTimeScale

    init(_ arguments: Any?) throws {
      let values = arguments as? [String: NSNumber]
      func integer(_ key: String) -> Int? {
        guard let value = values?[key], ["i", "q", "l", "s"].contains(String(cString: value.objCType)) else {
          return nil
        }
        return value.intValue
      }
      guard let w = integer("width"), let h = integer("height"),
            (16...4096).contains(w), (16...4096).contains(h), w * h <= 4096 * 2160,
            w.isMultiple(of: 2), h.isMultiple(of: 2),
            let rate = integer("fps"), (1...60).contains(rate),
            let count = integer("frames"), (2...300).contains(count),
            let index = integer("stillIndex"), (0..<count).contains(index) else {
        throw ExportError("invalid_settings", "Expected even video dimensions, 1–60 fps, 2–300 frames and a valid stillIndex.")
      }
      width = w
      height = h
      frames = count
      stillIndex = index
      fps = CMTimeScale(rate)
    }

    func time(_ index: Int) -> CMTime { CMTime(value: Int64(index), timescale: fps) }
  }

  let url: URL
  private let settings: Settings
  private let identifier = UUID().uuidString
  private let writer: AVAssetWriter
  private let video: AVAssetWriterInput
  private let pixels: AVAssetWriterInputPixelBufferAdaptor
  private var frame = 0
  private var jpeg: Data?

  init(_ settings: Settings) throws {
    self.settings = settings
    url = FileManager.default.temporaryDirectory.appendingPathComponent("\(identifier).mov")
    do {
      writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    } catch {
      throw ExportError("movie_failed", "Could not create a temporary movie: \(error.localizedDescription)")
    }
    let output: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: settings.width, AVVideoHeightKey: settings.height,
      AVVideoCompressionPropertiesKey: [
        AVVideoExpectedSourceFrameRateKey: Int(settings.fps), AVVideoAllowFrameReorderingKey: false,
      ],
    ]
    guard writer.canApply(outputSettings: output, forMediaType: .video) else {
      throw ExportError("invalid_settings", "Unsupported H.264 video settings.")
    }
    video = AVAssetWriterInput(mediaType: .video, outputSettings: output)
    pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: settings.width,
      kCVPixelBufferHeightKey as String: settings.height,
    ])
  }

  deinit {
    if writer.status == .writing { writer.cancelWriting() }
    try? FileManager.default.removeItem(at: url)
  }

  func start() async throws {
    let content = AVMutableMetadataItem()
    content.identifier = .quickTimeMetadataContentIdentifier
    content.dataType = kCMMetadataBaseDataType_UTF8 as String
    content.value = identifier as NSString
    writer.metadata = [content]

    // The marker's timestamp, not its signed byte value, selects the key photo.
    let marker = AVMutableMetadataItem()
    marker.keySpace = .quickTimeMetadata
    marker.key = "com.apple.quicktime.still-image-time" as NSString
    marker.value = NSNumber(value: Int8(0))
    marker.dataType = kCMMetadataBaseDataType_SInt8 as String
    let range = CMTimeRange(start: settings.time(settings.stillIndex), duration: settings.time(1))
    let group = AVTimedMetadataGroup(items: [marker], timeRange: range)
    guard let format = group.copyFormatDescription() else {
      throw ExportError("metadata_failed", "Could not describe the still-image timestamp.")
    }
    let metadata = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: format)
    let adaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: metadata)
    guard writer.canAdd(video) else { throw failure("Could not add H.264 video.") }
    writer.add(video)
    guard writer.canAdd(metadata) else { throw failure("Could not add timed metadata.") }
    writer.add(metadata)
    guard writer.startWriting() else { throw failure("Could not start the movie.") }
    writer.startSession(atSourceTime: .zero)
    try await waitUntilReady(metadata)
    guard adaptor.append(group) else { throw failure("Could not write the still-image timestamp.") }
    metadata.markAsFinished()
  }

  func append(_ rgba: Data) async throws {
    let byteCount = settings.width * settings.height * 4
    guard frame < settings.frames, rgba.count == byteCount else {
      throw ExportError("invalid_frame", "Expected \(byteCount) RGBA bytes per frame and exactly \(settings.frames) frames.")
    }
    try await waitUntilReady(video)
    try autoreleasepool {
      if frame == settings.stillIndex { jpeg = try makeJPEG(rgba) }
      let buffer = try pixelBuffer(rgba)
      guard pixels.append(buffer, withPresentationTime: settings.time(frame)) else {
        throw failure("Could not encode frame \(frame).")
      }
    }
    frame += 1
  }

  func finish() async throws -> Data {
    guard frame == settings.frames, let image = jpeg else {
      throw ExportError("incomplete_movie", "Received \(frame) of \(settings.frames) frames.")
    }
    guard writer.status == .writing else { throw failure("The video encoder stopped.") }
    writer.endSession(atSourceTime: settings.time(frame))
    video.markAsFinished()
    await writer.finishWriting()
    guard writer.status == .completed else { throw failure("Could not finalize the movie.") }
    return image
  }

  private func failure(_ message: String) -> ExportError {
    ExportError("movie_failed", writer.error.map { "\(message) \($0.localizedDescription)" } ?? message)
  }

  private func waitUntilReady(_ input: AVAssetWriterInput) async throws {
    let deadline = DispatchTime.now() + .seconds(10)
    while writer.status == .writing {
      if input.isReadyForMoreMediaData { return }
      guard DispatchTime.now() < deadline else {
        throw ExportError("encoder_timeout", "Timed out waiting for the movie encoder.")
      }
      try await Task.sleep(nanoseconds: 2_000_000)
    }
    throw failure("The movie encoder stopped.")
  }

  private func pixelBuffer(_ rgba: Data) throws -> CVPixelBuffer {
    var output: CVPixelBuffer?
    guard let pool = pixels.pixelBufferPool,
          CVPixelBufferPoolCreatePixelBuffer(nil, pool, &output) == kCVReturnSuccess,
          let buffer = output, CVPixelBufferLockBaseAddress(buffer, []) == kCVReturnSuccess else {
      throw ExportError("buffer_failed", "Could not allocate a video frame.")
    }
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard let address = CVPixelBufferGetBaseAddress(buffer) else {
      throw ExportError("buffer_failed", "Could not access the video frame.")
    }
    // Preserve top-down rows; the encoder's pool may pad each row.
    let result = rgba.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> vImage_Error in
      var source = vImage_Buffer(data: UnsafeMutableRawPointer(mutating: bytes.baseAddress),
                                 height: vImagePixelCount(settings.height),
                                 width: vImagePixelCount(settings.width), rowBytes: settings.width * 4)
      var target = vImage_Buffer(data: address, height: source.height, width: source.width,
                                 rowBytes: CVPixelBufferGetBytesPerRow(buffer))
      return vImagePermuteChannels_ARGB8888(&source, &target, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags))
    }
    guard result == kvImageNoError else {
      throw ExportError("conversion_failed", "Could not convert RGBA to BGRA (\(result)).")
    }
    return buffer
  }

  private func makeJPEG(_ rgba: Data) throws -> Data {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil),
          let provider = CGDataProvider(data: rgba as CFData),
          let space = CGColorSpace(name: CGColorSpace.sRGB),
          let image = CGImage(width: settings.width, height: settings.height, bitsPerComponent: 8,
                              bitsPerPixel: 32, bytesPerRow: settings.width * 4, space: space,
                              bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                              provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
      throw ExportError("jpeg_failed", "Could not prepare the Live Photo still.")
    }
    let properties: [String: Any] = [
      kCGImagePropertyMakerAppleDictionary as String: ["17": identifier],
      kCGImageDestinationLossyCompressionQuality as String: 0.97,
    ]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(destination) else {
      throw ExportError("jpeg_failed", "Could not encode the Live Photo still.")
    }
    return data as Data
  }
}
