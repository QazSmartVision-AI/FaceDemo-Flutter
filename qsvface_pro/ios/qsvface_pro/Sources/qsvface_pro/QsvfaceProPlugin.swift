import CoreGraphics
import Flutter
import ImageIO
import QSVFacePro
import UIKit

/// Flutter bridge to Face SDK Pro. Images and the faces detected in them stay on this side;
/// Dart refers to them by ID. SDK calls run on one background queue.
public class QsvfaceProPlugin: NSObject, FlutterPlugin {
    private let queue = DispatchQueue(label: "ai.qazsmartvision.qsvface_pro", qos: .userInitiated)
    private var nextId = 1
    private var engines: [Int: QsvFace] = [:]
    private var images: [Int: ImageRecord] = [:]

    private final class ImageRecord {
        let cgImage: CGImage
        var prepared: FaceImage?
        var faces: [Face] = []

        init(_ cgImage: CGImage) {
            self.cgImage = cgImage
        }
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ai.qazsmartvision.qsvface",
                                           binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(QsvfaceProPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        queue.async {
            let reply: Any?
            do {
                reply = try self.handle(call.method, args)
            } catch let error as FaceError {
                // Code names match Dart's FaceErrorCode (for example "licenseExpired").
                reply = FlutterError(code: "\(error.code)", message: error.errorDescription, details: nil)
            } catch let error as BridgeError {
                reply = FlutterError(code: error.code, message: error.message, details: nil)
            } catch {
                reply = FlutterError(code: "unknown", message: error.localizedDescription, details: nil)
            }
            DispatchQueue.main.async { result(reply) }
        }
    }

    private func handle(_ method: String, _ args: [String: Any]) throws -> Any? {
        switch method {
        case "edition":
            return "pro"
        case "applicationId":
            return Bundle.main.bundleIdentifier ?? ""
        case "create":
            let engine = try QsvFace(license: args["license"] as? String ?? "")
            let handle = newId()
            engines[handle] = engine
            return ["handle": handle, "edition": "pro"]
        case "close":
            engines.removeValue(forKey: int(args, "handle"))?.close()
            return nil
        case "imageFromFile":
            guard let path = args["path"] as? String, let image = UIImage(contentsOfFile: path) else {
                throw BridgeError(code: "invalidImage", message: "The image could not be read.")
            }
            return try add(Images.upright(image, maxEdge: int(args, "maxEdge")))
        case "imageFromBytes":
            guard let data = (args["bytes"] as? FlutterStandardTypedData)?.data,
                  let image = UIImage(data: data) else {
                throw BridgeError(code: "invalidImage", message: "The image could not be decoded.")
            }
            return try add(Images.upright(image, maxEdge: int(args, "maxEdge")))
        case "imageFromFrame":
            return try add(Images.frame(args))
        case "imageDispose":
            images.removeValue(forKey: int(args, "image"))
            return nil
        case "imageCrop":
            let record = try image(args)
            let region = CGRect(x: double(args, "left"), y: double(args, "top"),
                                width: double(args, "right") - double(args, "left"),
                                height: double(args, "bottom") - double(args, "top"))
            return FlutterStandardTypedData(bytes: try Images.crop(record.cgImage, region: region,
                size: int(args, "size"), mirror: args["mirror"] as? Bool ?? false,
                quality: int(args, "quality")))
        case "imageJpeg":
            let record = try image(args)
            return FlutterStandardTypedData(bytes: try Images.jpeg(record.cgImage,
                maxEdge: int(args, "maxEdge"), mirror: args["mirror"] as? Bool ?? false,
                quality: int(args, "quality")))
        case "detect":
            let engine = try engine(args)
            let record = try image(args)
            record.faces = try engine.detect(try prepared(record))
            return record.faces.map { face -> [String: Any] in
                ["left": Double(face.bounds.minX), "top": Double(face.bounds.minY),
                 "right": Double(face.bounds.maxX), "bottom": Double(face.bounds.maxY),
                 "confidence": Double(face.confidence), "sharpness": Double(face.sharpness)]
            }
        case "checkLiveness":
            let (engine, image, face) = try faceCall(args)
            return Double(try engine.checkLiveness(image, face: face).score)
        case "extractTemplate":
            let (engine, image, face) = try faceCall(args)
            return FlutterStandardTypedData(bytes: try engine.extractTemplate(image, face: face).serialized())
        case "analyzeAttributes":
            let (engine, image, face) = try faceCall(args)
            let a = try engine.analyzeAttributes(image, face: face)
            return [
                "yaw": Double(a.yaw), "pitch": Double(a.pitch), "roll": Double(a.roll),
                "ageYears": Double(a.ageYears), "femaleScore": Double(a.femaleScore),
                "maskScore": Double(a.maskScore), "glassesScore": Double(a.glassesScore),
                "imageLeftEyeClosureScore": Double(a.imageLeftEyeClosureScore),
                "imageRightEyeClosureScore": Double(a.imageRightEyeClosureScore),
                "emotionScores": FaceAttributes.Emotion.allCases.map { Double(a.emotionScore($0)) },
            ] as [String: Any]
        default:
            return FlutterMethodNotImplemented
        }
    }

    private func newId() -> Int {
        defer { nextId += 1 }
        return nextId
    }

    private func add(_ image: CGImage) throws -> [String: Int] {
        let id = newId()
        images[id] = ImageRecord(image)
        return ["id": id, "width": image.width, "height": image.height]
    }

    private func engine(_ args: [String: Any]) throws -> QsvFace {
        guard let engine = engines[int(args, "handle")] else {
            throw BridgeError(code: "closed", message: "This QsvFace was closed.")
        }
        return engine
    }

    private func image(_ args: [String: Any]) throws -> ImageRecord {
        guard let record = images[int(args, "image")] else {
            throw BridgeError(code: "closed", message: "This FaceImage was disposed.")
        }
        return record
    }

    /// The SDK's FaceImage for the record, made on first use.
    private func prepared(_ record: ImageRecord) throws -> FaceImage {
        if let prepared = record.prepared { return prepared }
        let prepared = try FaceImage(record.cgImage)
        record.prepared = prepared
        return prepared
    }

    private func faceCall(_ args: [String: Any]) throws -> (QsvFace, FaceImage, Face) {
        let engine = try engine(args)
        let record = try image(args)
        let index = int(args, "face")
        guard index >= 0, index < record.faces.count else {
            throw BridgeError(code: "invalidImage", message: "The face was not detected in this image.")
        }
        return (engine, try prepared(record), record.faces[index])
    }

    private func int(_ args: [String: Any], _ key: String) -> Int {
        (args[key] as? NSNumber)?.intValue ?? 0
    }

    private func double(_ args: [String: Any], _ key: String) -> Double {
        (args[key] as? NSNumber)?.doubleValue ?? 0
    }
}

/// A bridge error, with the code named as in Dart's FaceErrorCode.
struct BridgeError: Error {
    let code: String
    let message: String
}

enum Images {
    /// Draws the image upright (applying its orientation), no larger than maxEdge.
    static func upright(_ image: UIImage, maxEdge: Int) throws -> CGImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > 0 else {
            throw BridgeError(code: "invalidImage", message: "The image is empty.")
        }
        let scale = maxEdge > 0 && longest > CGFloat(maxEdge) ? CGFloat(maxEdge) / longest : 1
        let target = CGSize(width: max(1, (size.width * scale).rounded()),
                            height: max(1, (size.height * scale).rounded()))
        guard let context = bitmapContext(Int(target.width), Int(target.height)) else {
            throw BridgeError(code: "invalidImage", message: "The image could not be drawn.")
        }
        UIGraphicsPushContext(context)
        context.translateBy(x: 0, y: target.height)
        context.scaleBy(x: 1, y: -1)
        image.draw(in: CGRect(origin: .zero, size: target))
        UIGraphicsPopContext()
        guard let result = context.makeImage() else {
            throw BridgeError(code: "invalidImage", message: "The image could not be drawn.")
        }
        return result
    }

    /// A camera frame (bgra8888) as an upright CGImage: mirrored if asked, then rotated.
    static func frame(_ args: [String: Any]) throws -> CGImage {
        let width = (args["width"] as? NSNumber)?.intValue ?? 0
        let height = (args["height"] as? NSNumber)?.intValue ?? 0
        guard (args["format"] as? String) == "bgra8888",
              let plane = (args["planes"] as? [[String: Any]])?.first,
              let data = (plane["bytes"] as? FlutterStandardTypedData)?.data,
              let rowStride = (plane["rowStride"] as? NSNumber)?.intValue,
              width > 0, height > 0, data.count >= rowStride * height,
              let provider = CGDataProvider(data: data as CFData),
              let raw = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                bytesPerRow: rowStride, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue
                                    | CGImageAlphaInfo.premultipliedFirst.rawValue),
                                provider: provider, decode: nil, shouldInterpolate: false,
                                intent: .defaultIntent)
        else {
            throw BridgeError(code: "invalidImage", message: "Unsupported camera frame.")
        }
        let rotation = (((args["rotation"] as? NSNumber)?.intValue ?? 0) % 360 + 360) % 360
        let mirror = args["mirror"] as? Bool ?? false
        let outWidth = rotation == 90 || rotation == 270 ? height : width
        let outHeight = rotation == 90 || rotation == 270 ? width : height
        guard let context = bitmapContext(outWidth, outHeight) else {
            throw BridgeError(code: "invalidImage", message: "The frame could not be drawn.")
        }
        // CoreGraphics has y up. Work in image coordinates (y down) by flipping once, then
        // rotate clockwise about the centre and mirror.
        context.translateBy(x: 0, y: CGFloat(outHeight))
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: CGFloat(outWidth) / 2, y: CGFloat(outHeight) / 2)
        context.rotate(by: CGFloat(rotation) * .pi / 180)
        if mirror { context.scaleBy(x: -1, y: 1) }
        // Draw the y-down source upright in this y-down space.
        context.translateBy(x: -CGFloat(width) / 2, y: CGFloat(height) / 2)
        context.scaleBy(x: 1, y: -1)
        context.draw(raw, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let result = context.makeImage() else {
            throw BridgeError(code: "invalidImage", message: "The frame could not be drawn.")
        }
        return result
    }

    /// Crops region (clamped to the image), scales it to size x size and encodes JPEG.
    static func crop(_ image: CGImage, region: CGRect, size: Int, mirror: Bool, quality: Int) throws -> Data {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let clamped = region.integral.intersection(bounds)
        guard !clamped.isEmpty, let cropped = image.cropping(to: clamped),
              let context = bitmapContext(size, size) else {
            throw BridgeError(code: "invalidImage", message: "The region is outside the image.")
        }
        context.interpolationQuality = .high
        if mirror {
            context.translateBy(x: CGFloat(size), y: 0)
            context.scaleBy(x: -1, y: 1)
        }
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: size, height: size))
        return try encode(context, quality: quality)
    }

    static func jpeg(_ image: CGImage, maxEdge: Int, mirror: Bool, quality: Int) throws -> Data {
        let longest = max(image.width, image.height)
        let scale = maxEdge > 0 && longest > maxEdge ? Double(maxEdge) / Double(longest) : 1
        let width = max(1, Int((Double(image.width) * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))
        guard let context = bitmapContext(width, height) else {
            throw BridgeError(code: "invalidImage", message: "The image could not be drawn.")
        }
        context.interpolationQuality = .high
        if mirror {
            context.translateBy(x: CGFloat(width), y: 0)
            context.scaleBy(x: -1, y: 1)
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try encode(context, quality: quality)
    }

    private static func encode(_ context: CGContext, quality: Int) throws -> Data {
        guard let image = context.makeImage(),
              let data = UIImage(cgImage: image).jpegData(compressionQuality: CGFloat(quality) / 100) else {
            throw BridgeError(code: "invalidImage", message: "The image could not be encoded.")
        }
        return data
    }

    private static func bitmapContext(_ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                      | CGBitmapInfo.byteOrder32Little.rawValue)
    }
}
