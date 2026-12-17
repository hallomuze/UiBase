//
//  EvLogFileWriter.swift
//  UiBase / DebugCenter
//
//  EvLogBus 의 이벤트를 파일로 저장한다. 배치 flush + 크기 기반 회전 + 보관 개수 제한.
//  실행할 때마다 새 파일(log-<시각>.log)을 만든다.
//

import Foundation

public actor EvLogFileWriter {
    public static let shared = EvLogFileWriter()

    /// 파일 하나의 최대 크기. 넘으면 새 파일로 회전.
    public private(set) var maxBytes: Int = 2 * 1024 * 1024
    /// 보관할 파일 개수. 오래된 것부터 지운다.
    public private(set) var keepFiles: Int = 6

    private var handle: FileHandle?
    private var buffer: [String] = []
    private var bytesWritten = 0
    private var flushTask: Task<Void, Never>?

    public nonisolated var directory: URL { EvDebugPaths.logs }

    public func configure(maxBytes: Int? = nil, keepFiles: Int? = nil) {
        if let maxBytes { self.maxBytes = max(64 * 1024, maxBytes) }
        if let keepFiles { self.keepFiles = max(1, keepFiles) }
    }

    func consume(_ stream: AsyncStream<EvLogEvent>) async {
        for await event in stream { append(event.oneLine) }
    }

    private func append(_ line: String) {
        buffer.append(line)
        if buffer.count >= 40 { flushNow(); return }
        guard flushTask == nil else { return }
        flushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            await self?.flushNow()
        }
    }

    public func flushNow() {
        flushTask?.cancel(); flushTask = nil
        guard !buffer.isEmpty else { return }
        let payload = buffer.joined(separator: "\n") + "\n"
        buffer.removeAll(keepingCapacity: true)
        let data = Data(payload.utf8)
        do {
            let fileHandle = try openHandleIfNeeded()
            try fileHandle.seekToEnd()
            try fileHandle.write(contentsOf: data)
            bytesWritten += data.count
            if bytesWritten >= maxBytes { rotate() }
        } catch {
            // 로거가 로거를 부르면 재귀가 되므로 stderr 에만 남긴다.
            FileHandle.standardError.write(Data("EvLogFileWriter fail: \(error)\n".utf8))
        }
    }

    private func openHandleIfNeeded() throws -> FileHandle {
        if let existing = handle { return existing }
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let stamp = Date.now.formatted(.iso8601.year().month().day().dateSeparator(.omitted)
            .time(includingFractionalSeconds: false).timeSeparator(.omitted).dateTimeSeparator(.standard))
        let url = directory.appendingPathComponent("log-\(stamp).log")
        if !fileManager.fileExists(atPath: url.path(percentEncoded: false)) {
            fileManager.createFile(atPath: url.path(percentEncoded: false), contents: nil)
            pruneOldFiles()
        }
        let fileHandle = try FileHandle(forWritingTo: url)
        handle = fileHandle
        bytesWritten = (try? fileManager.attributesOfItem(atPath: url.path(percentEncoded: false))[.size] as? Int) ?? 0
        return fileHandle
    }

    private func rotate() {
        try? handle?.close()
        handle = nil; bytesWritten = 0
        pruneOldFiles()
    }

    private func pruneOldFiles() {
        for oldFile in files().dropFirst(keepFiles) { try? FileManager.default.removeItem(at: oldFile) }
    }

    /// 최신순 로그 파일 목록
    public func files() -> [URL] {
        let list = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return list.filter { $0.pathExtension == "log" }.sorted { left, right in
            let leftDate = (try? left.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            let rightDate = (try? right.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            return leftDate > rightDate
        }
    }

    /// 공유용 단일 텍스트 파일 생성 (임시 폴더). header 에는 보통 기기 요약을 넣는다.
    public func makeExportBundle(header: String) -> URL? {
        flushNow()
        let name = (Bundle.main.bundleIdentifier ?? "app").replacingOccurrences(of: ".", with: "-")
        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(name)-logs-\(Int(Date.now.timeIntervalSince1970)).txt")
        var text = "== Log Bundle ==\n\(header)\n\n"
        for logFile in files().reversed() {
            text += "\n----- \(logFile.lastPathComponent) -----\n"
            text += (try? String(contentsOf: logFile, encoding: .utf8)) ?? "(unreadable)"
        }
        do { try text.write(to: out, atomically: true, encoding: .utf8); return out } catch { return nil }
    }

    public func deleteAll() {
        try? handle?.close(); handle = nil; bytesWritten = 0
        for logFile in files() { try? FileManager.default.removeItem(at: logFile) }
    }
}
