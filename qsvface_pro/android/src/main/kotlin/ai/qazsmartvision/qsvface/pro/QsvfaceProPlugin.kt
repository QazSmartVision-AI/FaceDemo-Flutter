package ai.qazsmartvision.qsvface.pro

import ai.qazsmartvision.facesdk.Face
import ai.qazsmartvision.facesdk.FaceException
import ai.qazsmartvision.facesdk.QsvFace
import ai.qazsmartvision.facesdk.FaceAttributes
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.graphics.RectF
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.exifinterface.media.ExifInterface
import java.io.ByteArrayInputStream
import java.nio.ByteBuffer
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Flutter bridge to Face SDK Pro (AAR). Images and the faces detected in them stay on this
 * side; Dart refers to them by ID. SDK calls run on one background thread.
 */
class QsvfaceProPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val worker: ExecutorService = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val nextId = AtomicInteger(1)

    // Used only on the worker.
    private val engines = HashMap<Int, QsvFace>()
    private val images = HashMap<Int, ImageRecord>()

    private class ImageRecord(val bitmap: Bitmap) {
        var faces: List<Face> = emptyList()
    }

    private class CallError(val code: String, message: String) : Exception(message)

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "ai.qazsmartvision.qsvface")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        worker.execute {
            engines.values.forEach { it.close() }
            engines.clear()
            images.values.forEach { it.bitmap.recycle() }
            images.clear()
        }
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            try {
                val value = handle(call)
                main.post { result.success(value) }
            } catch (error: FaceException) {
                main.post { result.error(codeName(error.code), error.message, null) }
            } catch (error: CallError) {
                main.post { result.error(error.code, error.message, null) }
            } catch (error: NotImplementedError) {
                main.post { result.notImplemented() }
            } catch (error: IOException) {
                main.post { result.error("invalidImage", error.message ?: "The image could not be read.", null) }
            } catch (error: Exception) {
                main.post { result.error("unknown", error.message ?: error.toString(), null) }
            }
        }
    }

    private fun handle(call: MethodCall): Any? = when (call.method) {
        "edition" -> Edition.NAME
        "applicationId" -> context.packageName
        "create" -> {
            val qsv = QsvFace.create(context, call.argument<String>("license") ?: "")
            val handle = nextId.getAndIncrement()
            engines[handle] = qsv
            mapOf("handle" to handle, "edition" to Edition.NAME)
        }
        "close" -> {
            engines.remove(call.int("handle"))?.close()
            null
        }
        "imageFromFile" -> {
            val path = call.argument<String>("path") ?: throw CallError("invalidImage", "No path.")
            add(Images.decode(File(path).readBytes(), call.int("maxEdge")))
        }
        "imageFromBytes" -> add(Images.decode(call.argument<ByteArray>("bytes")
            ?: throw CallError("invalidImage", "No bytes."), call.int("maxEdge")))
        "imageFromFrame" -> add(frame(call))
        "imageDispose" -> {
            images.remove(call.int("image"))?.bitmap?.recycle()
            null
        }
        "imageCrop" -> {
            val bitmap = image(call).bitmap
            val region = RectF(call.float("left"), call.float("top"), call.float("right"), call.float("bottom"))
            Images.crop(bitmap, region, call.int("size"), call.bool("mirror"), call.int("quality"))
        }
        "imageJpeg" -> Images.jpeg(image(call).bitmap, call.int("maxEdge"), call.bool("mirror"), call.int("quality"))
        "detect" -> {
            val record = image(call)
            record.faces = engine(call).detect(record.bitmap)
            record.faces.map { face ->
                val box = face.bounds()
                mapOf("left" to box.left.toDouble(), "top" to box.top.toDouble(),
                    "right" to box.right.toDouble(), "bottom" to box.bottom.toDouble(),
                    "confidence" to face.confidence.toDouble(), "sharpness" to face.sharpness.toDouble())
            }
        }
        "checkLiveness" -> {
            val record = image(call)
            engine(call).checkLiveness(record.bitmap, face(call, record)).score.toDouble()
        }
        "extractTemplate" -> {
            val record = image(call)
            engine(call).extractTemplate(record.bitmap, face(call, record)).toByteArray()
        }
        "analyzeAttributes" -> {
            val record = image(call)
            Edition.analyzeAttributes(engine(call), record.bitmap, face(call, record))
                ?: throw CallError("unsupported", "Face attributes need Face SDK Pro.")
        }
        else -> throw NotImplementedError()
    }

    private fun add(bitmap: Bitmap): Map<String, Int> {
        val id = nextId.getAndIncrement()
        images[id] = ImageRecord(bitmap)
        return mapOf("id" to id, "width" to bitmap.width, "height" to bitmap.height)
    }

    private fun engine(call: MethodCall): QsvFace =
        engines[call.int("handle")] ?: throw CallError("closed", "This QsvFace was closed.")

    private fun image(call: MethodCall): ImageRecord =
        images[call.int("image")] ?: throw CallError("closed", "This FaceImage was disposed.")

    private fun face(call: MethodCall, record: ImageRecord): Face =
        record.faces.getOrNull(call.int("face"))
            ?: throw CallError("invalidImage", "The face was not detected in this image.")

    /** Converts a camera frame to an upright ARGB bitmap. */
    private fun frame(call: MethodCall): Bitmap {
        val width = call.int("width")
        val height = call.int("height")
        val planes = call.argument<List<Map<String, Any>>>("planes")
            ?: throw CallError("invalidImage", "No planes.")
        val raw = when (call.argument<String>("format")) {
            "yuv420" -> Images.fromYuv420(width, height, planes)
            "nv21" -> Images.fromNv21(width, height, planes)
            else -> throw CallError("invalidImage", "Unsupported frame format.")
        }
        return Images.orient(raw, call.int("rotation"), call.bool("mirror"))
    }

    private fun MethodCall.int(key: String): Int = (argument<Number>(key) ?: 0).toInt()
    private fun MethodCall.float(key: String): Float = (argument<Number>(key) ?: 0).toFloat()
    private fun MethodCall.bool(key: String): Boolean = argument<Boolean>(key) ?: false

    private companion object {
        /** LICENSE_APP_MISMATCH -> licenseAppMismatch, matching Dart's FaceErrorCode. */
        fun codeName(code: FaceException.Code): String {
            val parts = code.name.lowercase().split('_')
            return parts.first() + parts.drop(1).joinToString("") { it.replaceFirstChar(Char::uppercaseChar) }
        }
    }
}

internal object Images {
    /** Decodes an upright software bitmap no larger than maxEdge on its longest side. */
    fun decode(bytes: ByteArray, maxEdge: Int): Bitmap {
        val decoded = if (Build.VERSION.SDK_INT >= 28) {
            val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
            ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                val edge = max(info.size.width, info.size.height)
                if (maxEdge > 0 && edge > maxEdge) {
                    val scale = maxEdge.toFloat() / edge
                    decoder.setTargetSize(max(1, (info.size.width * scale).roundToInt()),
                        max(1, (info.size.height * scale).roundToInt()))
                }
            }
        } else {
            decodeLegacy(bytes, maxEdge)
        }
        return if (decoded.config == Bitmap.Config.ARGB_8888) decoded
            else decoded.copy(Bitmap.Config.ARGB_8888, false).also { decoded.recycle() }
    }

    /** Android 7 to 8.1: BitmapFactory, then the EXIF orientation and the size limit. */
    private fun decodeLegacy(bytes: ByteArray, maxEdge: Int): Bitmap {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        val edge = max(options.outWidth, options.outHeight)
        if (edge <= 0) throw IOException("The image could not be decoded.")
        options.inJustDecodeBounds = false
        while (maxEdge > 0 && edge / options.inSampleSize > maxEdge * 2) options.inSampleSize *= 2
        val image = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
            ?: throw IOException("The image could not be decoded.")
        val orientation = ExifInterface(ByteArrayInputStream(bytes))
            .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        val transform = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> transform.setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> transform.setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> transform.setScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> { transform.setRotate(90f); transform.postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_90 -> transform.setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> { transform.setRotate(-90f); transform.postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_270 -> transform.setRotate(-90f)
        }
        val longest = max(image.width, image.height)
        if (maxEdge in 1 until longest) {
            val scale = maxEdge.toFloat() / longest
            transform.postScale(scale, scale)
        }
        if (transform.isIdentity) return image
        val result = Bitmap.createBitmap(image, 0, 0, image.width, image.height, transform, true)
        if (result != image) image.recycle()
        return result
    }

    /** YUV_420_888 planes (Y, U, V) with their row and pixel strides. */
    fun fromYuv420(width: Int, height: Int, planes: List<Map<String, Any>>): Bitmap {
        require(planes.size >= 3) { "A YUV 4:2:0 frame needs three planes." }
        val y = planes[0]["bytes"] as ByteArray
        val u = planes[1]["bytes"] as ByteArray
        val v = planes[2]["bytes"] as ByteArray
        val yRow = (planes[0]["rowStride"] as Number).toInt()
        val uvRow = (planes[1]["rowStride"] as Number).toInt()
        val uvPixel = (planes[1]["pixelStride"] as Number).toInt()
        val argb = IntArray(width * height)
        for (row in 0 until height) {
            val yBase = row * yRow
            val uvBase = (row shr 1) * uvRow
            val out = row * width
            for (col in 0 until width) {
                val uvIndex = uvBase + (col shr 1) * uvPixel
                argb[out + col] = yuvToArgb(y[yBase + col].toInt() and 0xFF,
                    u[uvIndex].toInt() and 0xFF, v[uvIndex].toInt() and 0xFF)
            }
        }
        return Bitmap.createBitmap(argb, width, height, Bitmap.Config.ARGB_8888)
    }

    /** One NV21 plane: Y, then interleaved V and U. */
    fun fromNv21(width: Int, height: Int, planes: List<Map<String, Any>>): Bitmap {
        val data = planes[0]["bytes"] as ByteArray
        val argb = IntArray(width * height)
        val frame = width * height
        for (row in 0 until height) {
            val uvBase = frame + (row shr 1) * width
            for (col in 0 until width) {
                val uv = uvBase + (col and 1.inv())
                argb[row * width + col] = yuvToArgb(data[row * width + col].toInt() and 0xFF,
                    data[uv + 1].toInt() and 0xFF, data[uv].toInt() and 0xFF)
            }
        }
        return Bitmap.createBitmap(argb, width, height, Bitmap.Config.ARGB_8888)
    }

    private fun yuvToArgb(y: Int, u: Int, v: Int): Int {
        val c = y - 16
        val d = u - 128
        val e = v - 128
        val r = clamp((298 * c + 409 * e + 128) shr 8)
        val g = clamp((298 * c - 100 * d - 208 * e + 128) shr 8)
        val b = clamp((298 * c + 516 * d + 128) shr 8)
        return (0xFF shl 24) or (r shl 16) or (g shl 8) or b
    }

    private fun clamp(value: Int) = if (value < 0) 0 else if (value > 255) 255 else value

    /** Mirrors (optional), then rotates clockwise by rotation degrees. */
    fun orient(raw: Bitmap, rotation: Int, mirror: Boolean): Bitmap {
        if (rotation % 360 == 0 && !mirror) return raw
        val transform = Matrix()
        if (mirror) transform.postScale(-1f, 1f)
        transform.postRotate(rotation.toFloat())
        val result = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, transform, true)
        if (result != raw) raw.recycle()
        return result
    }

    /** Crops region (clamped to the image), scales it to size x size and encodes JPEG. */
    fun crop(image: Bitmap, region: RectF, size: Int, mirror: Boolean, quality: Int): ByteArray {
        val left = region.left.roundToInt().coerceIn(0, image.width - 1)
        val top = region.top.roundToInt().coerceIn(0, image.height - 1)
        val right = region.right.roundToInt().coerceIn(left + 1, image.width)
        val bottom = region.bottom.roundToInt().coerceIn(top + 1, image.height)
        val transform = Matrix().apply {
            setScale((if (mirror) -size else size).toFloat() / (right - left), size.toFloat() / (bottom - top))
        }
        val crop = Bitmap.createBitmap(image, left, top, right - left, bottom - top, transform, true)
        return encode(crop, quality).also { if (crop != image) crop.recycle() }
    }

    fun jpeg(image: Bitmap, maxEdge: Int, mirror: Boolean, quality: Int): ByteArray {
        val edge = max(image.width, image.height)
        val scale = if (maxEdge > 0 && edge > maxEdge) maxEdge.toFloat() / edge else 1f
        if (scale == 1f && !mirror) return encode(image, quality)
        val transform = Matrix().apply { setScale(if (mirror) -scale else scale, scale) }
        val scaled = Bitmap.createBitmap(image, 0, 0, image.width, image.height, transform, true)
        return encode(scaled, quality).also { if (scaled != image) scaled.recycle() }
    }

    private fun encode(bitmap: Bitmap, quality: Int): ByteArray {
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, min(100, max(1, quality)), out)
        return out.toByteArray()
    }
}

/** Face SDK Pro: adds face attributes. */
internal object Edition {
    const val NAME = "pro"

    fun analyzeAttributes(qsv: QsvFace, image: Bitmap, face: Face): Map<String, Any> {
        val a = qsv.analyzeAttributes(image, face)
        return mapOf(
            "yaw" to a.yaw.toDouble(),
            "pitch" to a.pitch.toDouble(),
            "roll" to a.roll.toDouble(),
            "ageYears" to a.ageYears.toDouble(),
            "femaleScore" to a.femaleScore.toDouble(),
            "maskScore" to a.maskScore.toDouble(),
            "glassesScore" to a.glassesScore.toDouble(),
            "imageLeftEyeClosureScore" to a.imageLeftEyeClosureScore.toDouble(),
            "imageRightEyeClosureScore" to a.imageRightEyeClosureScore.toDouble(),
            "emotionScores" to FaceAttributes.Emotion.values().map { a.emotionScore(it).toDouble() },
        )
    }
}
