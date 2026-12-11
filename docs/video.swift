// Puts the recording's stills together as an H.264 video, each shown for its
// own time: video LIST OUT, with LIST lines of "hundredths path".
import AVFoundation
import AppKit

let arguments = CommandLine.arguments
let shots = try! String(contentsOfFile: arguments[1], encoding: .utf8).split(separator: "\n").map {
  line -> (Int64, CGImage) in
  let parts = line.split(separator: " ", maxSplits: 1)
  let image = NSImage(contentsOfFile: String(parts[1]))!
  return (Int64(parts[0])!, image.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
}

let width = shots[0].1.width / 2 * 2
let height = shots[0].1.height / 2 * 2
let out = URL(fileURLWithPath: arguments[2])
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(
  mediaType: .video,
  outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
  ])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(
  assetWriterInput: input,
  sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
    kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
  ])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)

func append(_ image: CGImage, at: Int64) {
  while !input.isReadyForMoreMediaData { usleep(1000) }
  var buffer: CVPixelBuffer?
  CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
  CVPixelBufferLockBaseAddress(buffer!, [])
  let context = CGContext(
    data: CVPixelBufferGetBaseAddress(buffer!), width: width, height: height, bitsPerComponent: 8,
    bytesPerRow: CVPixelBufferGetBytesPerRow(buffer!), space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
  context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
  CVPixelBufferUnlockBaseAddress(buffer!, [])
  adaptor.append(buffer!, withPresentationTime: CMTime(value: at, timescale: 100))
}

var time: Int64 = 0
for (hold, image) in shots {
  append(image, at: time)
  time += hold
}
// The last still holds until the end only if something marks the end.
append(shots[shots.count - 1].1, at: time)
input.markAsFinished()
writer.endSession(atSourceTime: CMTime(value: time, timescale: 100))
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
if writer.status != .completed {
  FileHandle.standardError.write("video: \(String(describing: writer.error))\n".data(using: .utf8)!)
  exit(1)
}
print("video: \(Double(time) / 100) seconds in \(arguments[2])")
