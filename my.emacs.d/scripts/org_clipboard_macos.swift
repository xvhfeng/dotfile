import AppKit
import Foundation

let board = NSPasteboard.general
func emit(_ object: Any) {
    do {
        let data = try JSONSerialization.data(withJSONObject: object)
        FileHandle.standardOutput.write(data)
    } catch {
        fputs("剪贴板数据无法编码: \(error)\n", stderr)
        exit(1)
    }
}

// HTML retains table structure; prefer it to the plain-text RTFD extraction.
if let html = board.string(forType: .html) {
    emit(["kind": "html", "value": html]); exit(0)
}
if let data = board.data(forType: .rtfd),
   let rich = NSAttributedString(rtfd: data, documentAttributes: nil) {
    var parts: [[String: String]] = []
    var text = ""
    let string = rich.string as NSString
    var index = 0
    while index < string.length {
        if let attachment = rich.attribute(.attachment, at: index, effectiveRange: nil) as? NSTextAttachment {
            if !text.isEmpty { parts.append(["type": "text", "value": text]); text = "" }
            guard let bytes = attachment.fileWrapper?.regularFileContents ?? attachment.contents else {
                fputs("RTFD 包含无法读取的图片附件\n", stderr); exit(1)
            }
            parts.append(["type": "image", "value": bytes.base64EncodedString()])
        } else {
            let range = string.rangeOfComposedCharacterSequence(at: index)
            text += string.substring(with: range)
            index = NSMaxRange(range)
            continue
        }
        index += 1
    }
    if !text.isEmpty { parts.append(["type": "text", "value": text]) }
    if parts.contains(where: { $0["type"] == "image" }) {
        emit(["kind": "parts", "parts": parts]); exit(0)
    }
}
if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
    let imageURLs = urls.filter { ["png", "jpg", "jpeg", "gif", "webp", "tiff", "tif"].contains($0.pathExtension.lowercased()) }
    if imageURLs.count == urls.count {
        do {
            let parts = try imageURLs.map { ["type": "image", "value": try Data(contentsOf: $0).base64EncodedString()] }
            emit(["kind": "parts", "parts": parts]); exit(0)
        } catch { fputs("无法读取剪贴板图片文件: \(error)\n", stderr); exit(1) }
    }
}
if let bytes = board.data(forType: .png) ?? board.data(forType: .tiff) {
    if board.string(forType: .string) != nil {
        fputs("剪贴板同时包含文字和图片，但没有可还原顺序的图文格式\n", stderr); exit(1)
    }
    emit(["kind": "parts", "parts": [["type": "image", "value": bytes.base64EncodedString()]]]); exit(0)
}
emit(["kind": "text"])
