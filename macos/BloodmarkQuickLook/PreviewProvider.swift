import Foundation
import QuickLookUI
import UniformTypeIdentifiers

private enum QuickLookError: LocalizedError {
    case trap(code: Int32, message: String)
    case renderFailed(status: Int32)
    case outputTooLarge(bytes: UInt64)

    var errorDescription: String? {
        switch self {
        case .trap(let code, let message):
            return "Bloodmark renderer trapped (\(code)): \(message)"
        case .renderFailed(let status):
            return "Bloodmark renderer failed with status \(status)."
        case .outputTooLarge(let bytes):
            return "Rendered preview exceeded size limit (\(bytes) bytes)."
        }
    }
}

@objc(BloodmarkPreviewProvider)
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let maxInputBytes = 1_048_576
    private static let maxOutputBytes: UInt64 = 16_777_216
    private static let statusOk: Int32 = 0
    private static let statusBufferTooSmall: Int32 = 1
    private static let statusOutputTooLarge: Int32 = 2

    func providePreview(
        for request: QLFilePreviewRequest,
        completionHandler handler: @escaping (QLPreviewReply?, Error?) -> Void
    ) {
        let fileURL = request.fileURL
        let reply = QLPreviewReply(
            dataOfContentType: .html,
            contentSize: CGSize(width: 820, height: 1000)
        ) { replyToUpdate in
            replyToUpdate.stringEncoding = .utf8
            replyToUpdate.title = fileURL.lastPathComponent
            let (markdown, truncatedFrom) = try Self.readBounded(fileURL)
            return try Self.render(markdown: markdown, title: fileURL.lastPathComponent, truncatedFrom: truncatedFrom)
        }
        handler(reply, nil)
    }

    private static func readBounded(_ url: URL) throws -> (Data, UInt64) {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(UInt64.init)
        let readData = try handle.read(upToCount: maxInputBytes + 1) ?? Data()
        if readData.count <= maxInputBytes {
            return (readData, 0)
        }

        var trimmed = readData.prefix(maxInputBytes)
        trimIncompleteTrailingUTF8(&trimmed)
        let total = max(fileSize ?? 0, UInt64(readData.count))
        return (Data(trimmed), total)
    }

    private static func trimIncompleteTrailingUTF8(_ data: inout Data.SubSequence) {
        guard !data.isEmpty else { return }
        var back = 0
        while back < 3 && back < data.count {
            let idx = data.index(data.endIndex, offsetBy: -(back + 1))
            let byte = data[idx]
            if (byte & 0b1100_0000) == 0b1000_0000 {
                back += 1
                continue
            }
            let expected: Int
            if (byte & 0b1000_0000) == 0 {
                expected = 1
            } else if (byte & 0b1110_0000) == 0b1100_0000 {
                expected = 2
            } else if (byte & 0b1111_0000) == 0b1110_0000 {
                expected = 3
            } else if (byte & 0b1111_1000) == 0b1111_0000 {
                expected = 4
            } else {
                return
            }
            if back + 1 < expected {
                data.removeLast(back + 1)
            }
            return
        }
    }

    private static func render(markdown: Data, title: String, truncatedFrom: UInt64) throws -> Data {
        _ = blood_thread_enter()
        defer { blood_thread_leave() }

        let titleBytes = Data(title.utf8)
        let initialCap = max(262_144, min(markdown.count * 8, 2_097_152))
        var outBuf = Data(count: initialCap)
        var outLen: UInt64 = 0

        let status = invoke(markdown: markdown, title: titleBytes, truncatedFrom: truncatedFrom, out: &outBuf, outLen: &outLen)
        try checkTrap()

        if status == statusOk {
            return outBuf.prefix(Int(outLen))
        }
        if status == statusOutputTooLarge || outLen > maxOutputBytes {
            throw QuickLookError.outputTooLarge(bytes: outLen)
        }
        if status == statusBufferTooSmall && outLen > 0 {
            outBuf = Data(count: Int(outLen))
            let retryStatus = invoke(markdown: markdown, title: titleBytes, truncatedFrom: truncatedFrom, out: &outBuf, outLen: &outLen)
            try checkTrap()
            if retryStatus == statusOk && outLen <= UInt64(outBuf.count) {
                return outBuf.prefix(Int(outLen))
            }
            if retryStatus == statusOutputTooLarge || outLen > maxOutputBytes {
                throw QuickLookError.outputTooLarge(bytes: outLen)
            }
            throw QuickLookError.renderFailed(status: retryStatus)
        }
        throw QuickLookError.renderFailed(status: status)
    }

    private static func invoke(
        markdown: Data,
        title: Data,
        truncatedFrom: UInt64,
        out: inout Data,
        outLen: inout UInt64
    ) -> Int32 {
        markdown.withUnsafeBytes { mdRaw in
            title.withUnsafeBytes { titleRaw in
                out.withUnsafeMutableBytes { outRaw in
                    let mdPtr = mdRaw.bindMemory(to: UInt8.self).baseAddress
                    let titlePtr = titleRaw.bindMemory(to: UInt8.self).baseAddress
                    let outPtr = outRaw.bindMemory(to: UInt8.self).baseAddress
                    return bm_ql_render_html(
                        mdPtr,
                        mdRaw.count,
                        titlePtr,
                        titleRaw.count,
                        truncatedFrom,
                        outPtr,
                        outRaw.count,
                        &outLen
                    )
                }
            }
        }
    }

    private static func checkTrap() throws {
        let code = blood_last_trap_code()
        if code != 0 {
            let msg = blood_last_trap_msg().map { String(cString: $0) } ?? "unknown trap"
            throw QuickLookError.trap(code: code, message: msg)
        }
    }
}
