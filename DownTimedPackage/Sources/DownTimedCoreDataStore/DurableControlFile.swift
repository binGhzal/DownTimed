import Darwin
import Foundation

enum DurableControlFileWriteBoundary: Equatable, Sendable {
  case temporaryFileCreated
  case payloadWriteProgress(written: Int, total: Int)
  case payloadSynchronized
  case targetReplaced
  case targetRemovalPrepared
  case targetRemoved
  case directorySynchronized
}

struct DurableControlFileInjectedCrash: Error, Equatable, Sendable {
  let boundary: DurableControlFileWriteBoundary
}

enum DurableControlFileOperation: Equatable, Sendable {
  case applyProtection
  case openDirectory
  case createTemporaryFile
  case writeTemporaryFile
  case fullSynchronize
  case synchronize
  case closeTemporaryFile
  case inspectTarget
  case replaceTarget
  case openTarget
  case readTarget
  case removeTarget
}

enum DurableControlFileIOError: Error, Equatable, Sendable {
  case missing(operation: DurableControlFileOperation)
  case invalidEntryType(operation: DurableControlFileOperation)
  case exceedsMaximumByteCount(limit: Int)
  case permissionDenied(operation: DurableControlFileOperation, code: Int32)
  case temporarilyUnavailable(operation: DurableControlFileOperation, code: Int32)
  case systemCallFailed(operation: DurableControlFileOperation, code: Int32)

  static func classifying(
    operation: DurableControlFileOperation,
    systemCode: Int32
  ) -> Self {
    if systemCode == ENOENT {
      return .missing(operation: operation)
    }
    if systemCode == EACCES || systemCode == EPERM || systemCode == EROFS {
      return .permissionDenied(operation: operation, code: systemCode)
    }
    if systemCode == EAGAIN || systemCode == EBUSY || systemCode == ETXTBSY
      || systemCode == EDEADLK
    {
      return .temporarilyUnavailable(operation: operation, code: systemCode)
    }
    return .systemCallFailed(operation: operation, code: systemCode)
  }
}

struct DurableControlFileSynchronizer: Sendable {
  static let live = Self(
    attemptFullSync: { descriptor in
      Darwin.fcntl(descriptor, F_FULLFSYNC)
    },
    attemptFSync: { descriptor in
      Darwin.fsync(descriptor)
    }
  )

  private let attemptFullSync: @Sendable (Int32) -> Int32
  private let attemptFSync: @Sendable (Int32) -> Int32

  init(
    attemptFullSync: @escaping @Sendable (Int32) -> Int32,
    attemptFSync: @escaping @Sendable (Int32) -> Int32
  ) {
    self.attemptFullSync = attemptFullSync
    self.attemptFSync = attemptFSync
  }

  func synchronize(
    fileDescriptor: Int32
  ) throws(DurableControlFileIOError) {
    let fullSync = retryingInt32AfterInterruption {
      attemptFullSync(fileDescriptor)
    }
    guard fullSync.result != 0 else { return }

    // Apple documents no F_FULLFSYNC-specific unsupported errno list. ENOTSUP is
    // the one unambiguous operation-not-supported result; all other failures are
    // preserved rather than being hidden behind a weaker synchronization call.
    guard fullSync.systemCode == ENOTSUP else {
      throw .classifying(
        operation: .fullSynchronize,
        systemCode: fullSync.systemCode
      )
    }

    let fallback = retryingInt32AfterInterruption {
      attemptFSync(fileDescriptor)
    }
    guard fallback.result == 0 else {
      throw .classifying(
        operation: .synchronize,
        systemCode: fallback.systemCode
      )
    }
  }
}

struct DurableControlFileDurability: Sendable {
  static let live = Self(
    maximumWriteChunkSize: .max,
    synchronizer: .live,
    crashInjector: { _ in }
  )

  let maximumWriteChunkSize: Int
  let synchronizer: DurableControlFileSynchronizer
  let crashInjector: @Sendable (DurableControlFileWriteBoundary) throws -> Void

  init(
    maximumWriteChunkSize: Int,
    synchronizer: DurableControlFileSynchronizer,
    crashInjector: @escaping @Sendable (DurableControlFileWriteBoundary) throws -> Void
  ) {
    precondition(maximumWriteChunkSize > 0, "A write chunk must contain at least one byte.")
    self.maximumWriteChunkSize = maximumWriteChunkSize
    self.synchronizer = synchronizer
    self.crashInjector = crashInjector
  }
}

struct DurableControlFile: Sendable {
  let url: URL
  let durability: DurableControlFileDurability

  init(
    url: URL,
    durability: DurableControlFileDurability = .live
  ) {
    self.url = url
    self.durability = durability
  }

  func read(
    maximumByteCount: Int
  ) throws(DurableControlFileIOError) -> Data {
    precondition(
      maximumByteCount >= 0 && maximumByteCount < Int.max,
      "A read bound must leave room for one overflow-detection byte."
    )
    let directoryDescriptor = try openDirectory()
    defer { _ = Darwin.close(directoryDescriptor) }

    let descriptor = try openTarget(relativeTo: directoryDescriptor)
    defer { _ = Darwin.close(descriptor) }
    try requireRegularFile(
      descriptor: descriptor,
      operation: .openTarget
    )

    return try read(
      from: descriptor,
      maximumByteCount: maximumByteCount
    )
  }

  func replace(with payload: Data) throws {
    let directoryDescriptor = try openDirectory()
    defer { _ = Darwin.close(directoryDescriptor) }

    let temporaryName = ".\(targetName).\(UUID().uuidString).tmp"
    var temporaryDescriptor: Int32 = -1
    var targetWasReplaced = false

    do {
      temporaryDescriptor = try createTemporaryFile(
        named: temporaryName,
        relativeTo: directoryDescriptor
      )
      let temporaryURL = url.deletingLastPathComponent().appending(path: temporaryName)
      try CoreDataFileProtection.applyAndVerify(to: temporaryURL)
      try durability.crashInjector(.temporaryFileCreated)
      try write(payload, to: temporaryDescriptor)
      try durability.synchronizer.synchronize(fileDescriptor: temporaryDescriptor)
      try durability.crashInjector(.payloadSynchronized)

      let closeResult = capturedInt32SystemCall {
        Darwin.close(temporaryDescriptor)
      }
      temporaryDescriptor = -1
      guard closeResult.result == 0 else {
        throw DurableControlFileIOError.classifying(
          operation: .closeTemporaryFile,
          systemCode: closeResult.systemCode
        )
      }

      try inspectTargetIfPresent(relativeTo: directoryDescriptor)
      let renameResult = temporaryName.withCString { temporaryPath in
        targetName.withCString { targetPath in
          capturedInt32SystemCall {
            Darwin.renameat(
              directoryDescriptor,
              temporaryPath,
              directoryDescriptor,
              targetPath
            )
          }
        }
      }
      guard renameResult.result == 0 else {
        throw DurableControlFileIOError.classifying(
          operation: .replaceTarget,
          systemCode: renameResult.systemCode
        )
      }
      targetWasReplaced = true
      try durability.crashInjector(.targetReplaced)

      try durability.synchronizer.synchronize(fileDescriptor: directoryDescriptor)
      try durability.crashInjector(.directorySynchronized)
    } catch {
      if temporaryDescriptor >= 0 {
        _ = Darwin.close(temporaryDescriptor)
      }
      if !targetWasReplaced, !(error is DurableControlFileInjectedCrash) {
        temporaryName.withCString { temporaryPath in
          _ = Darwin.unlinkat(directoryDescriptor, temporaryPath, 0)
        }
      }
      throw error
    }
  }

  func remove() throws {
    let directoryDescriptor = try openDirectory()
    defer { _ = Darwin.close(directoryDescriptor) }

    try inspectTarget(relativeTo: directoryDescriptor)
    try durability.crashInjector(.targetRemovalPrepared)

    let unlinkResult = targetName.withCString { targetPath in
      capturedInt32SystemCall {
        Darwin.unlinkat(directoryDescriptor, targetPath, 0)
      }
    }
    guard unlinkResult.result == 0 else {
      throw DurableControlFileIOError.classifying(
        operation: .removeTarget,
        systemCode: unlinkResult.systemCode
      )
    }
    try durability.crashInjector(.targetRemoved)

    try durability.synchronizer.synchronize(fileDescriptor: directoryDescriptor)
    try durability.crashInjector(.directorySynchronized)
  }

  private var targetName: String {
    url.lastPathComponent
  }

  private func write(
    _ payload: Data,
    to descriptor: Int32
  ) throws {
    try payload.withUnsafeBytes { buffer in
      guard let baseAddress = buffer.baseAddress else { return }
      var totalWritten = 0
      while totalWritten < buffer.count {
        let requested = min(
          durability.maximumWriteChunkSize,
          buffer.count - totalWritten
        )
        let writeResult = retryingIntAfterInterruption {
          Darwin.write(
            descriptor,
            baseAddress.advanced(by: totalWritten),
            requested
          )
        }
        guard writeResult.result > 0 else {
          throw DurableControlFileIOError.classifying(
            operation: .writeTemporaryFile,
            systemCode: writeResult.systemCode
          )
        }
        totalWritten += writeResult.result
        try durability.crashInjector(
          .payloadWriteProgress(written: totalWritten, total: buffer.count)
        )
      }
    }
  }

  private func read(
    from descriptor: Int32,
    maximumByteCount: Int
  ) throws(DurableControlFileIOError) -> Data {
    var metadata = stat()
    let statResult = capturedInt32SystemCall {
      Darwin.fstat(descriptor, &metadata)
    }
    guard statResult.result == 0 else {
      throw .classifying(
        operation: .readTarget,
        systemCode: statResult.systemCode
      )
    }
    guard metadata.st_size >= 0 else {
      throw .invalidEntryType(operation: .readTarget)
    }
    guard metadata.st_size <= off_t(maximumByteCount) else {
      throw .exceedsMaximumByteCount(limit: maximumByteCount)
    }

    var data = Data()
    data.reserveCapacity(Int(metadata.st_size))
    let bufferSize = min(max(maximumByteCount + 1, 1), 4_096)
    var buffer = [UInt8](repeating: 0, count: bufferSize)

    while data.count <= maximumByteCount {
      let requested = min(buffer.count, maximumByteCount + 1 - data.count)
      let readResult = buffer.withUnsafeMutableBytes { bytes in
        retryingIntAfterInterruption {
          Darwin.read(descriptor, bytes.baseAddress, requested)
        }
      }
      guard readResult.result >= 0 else {
        throw .classifying(
          operation: .readTarget,
          systemCode: readResult.systemCode
        )
      }
      guard readResult.result > 0 else { break }
      data.append(contentsOf: buffer.prefix(readResult.result))
      guard data.count <= maximumByteCount else {
        throw .exceedsMaximumByteCount(limit: maximumByteCount)
      }
    }

    return data
  }

  private func openDirectory() throws(DurableControlFileIOError) -> Int32 {
    let directoryURL = url.deletingLastPathComponent()
    do {
      try CoreDataFileProtection.applyAndVerify(to: directoryURL)
    } catch {
      throw .systemCallFailed(operation: .applyProtection, code: EIO)
    }
    let callResult = directoryURL.withUnsafeFileSystemRepresentation { path in
      guard let path else {
        return DurableControlFileSystemCallResult(result: -1, systemCode: EINVAL)
      }
      return retryingInt32AfterInterruption {
        Darwin.open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
      }
    }
    guard callResult.result >= 0 else {
      if callResult.systemCode == ELOOP || callResult.systemCode == ENOTDIR {
        throw .invalidEntryType(operation: .openDirectory)
      }
      throw .classifying(
        operation: .openDirectory,
        systemCode: callResult.systemCode
      )
    }
    return Int32(callResult.result)
  }

  private func openTarget(
    relativeTo directoryDescriptor: Int32
  ) throws(DurableControlFileIOError) -> Int32 {
    let callResult = targetName.withCString { path in
      retryingInt32AfterInterruption {
        Darwin.openat(
          directoryDescriptor,
          path,
          O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW
        )
      }
    }
    guard callResult.result >= 0 else {
      if callResult.systemCode == ELOOP || callResult.systemCode == EISDIR
        || callResult.systemCode == ENOTDIR
      {
        throw .invalidEntryType(operation: .openTarget)
      }
      throw .classifying(
        operation: .openTarget,
        systemCode: callResult.systemCode
      )
    }
    return Int32(callResult.result)
  }

  private func createTemporaryFile(
    named temporaryName: String,
    relativeTo directoryDescriptor: Int32
  ) throws(DurableControlFileIOError) -> Int32 {
    let callResult = temporaryName.withCString { path in
      retryingInt32AfterInterruption {
        Darwin.openat(
          directoryDescriptor,
          path,
          O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW,
          mode_t(S_IRUSR | S_IWUSR)
        )
      }
    }
    guard callResult.result >= 0 else {
      throw .classifying(
        operation: .createTemporaryFile,
        systemCode: callResult.systemCode
      )
    }
    return Int32(callResult.result)
  }

  private func inspectTargetIfPresent(
    relativeTo directoryDescriptor: Int32
  ) throws(DurableControlFileIOError) {
    do {
      try inspectTarget(relativeTo: directoryDescriptor)
    } catch .missing {
      return
    }
  }

  private func inspectTarget(
    relativeTo directoryDescriptor: Int32
  ) throws(DurableControlFileIOError) {
    var metadata = stat()
    let callResult = targetName.withCString { path in
      capturedInt32SystemCall {
        Darwin.fstatat(
          directoryDescriptor,
          path,
          &metadata,
          AT_SYMLINK_NOFOLLOW
        )
      }
    }
    guard callResult.result == 0 else {
      throw .classifying(
        operation: .inspectTarget,
        systemCode: callResult.systemCode
      )
    }
    guard isRegularFile(metadata.st_mode) else {
      throw .invalidEntryType(operation: .inspectTarget)
    }
  }

  private func requireRegularFile(
    descriptor: Int32,
    operation: DurableControlFileOperation
  ) throws(DurableControlFileIOError) {
    var metadata = stat()
    let callResult = capturedInt32SystemCall {
      Darwin.fstat(descriptor, &metadata)
    }
    guard callResult.result == 0 else {
      throw .classifying(
        operation: operation,
        systemCode: callResult.systemCode
      )
    }
    guard isRegularFile(metadata.st_mode) else {
      throw .invalidEntryType(operation: operation)
    }
  }

  private func isRegularFile(_ mode: mode_t) -> Bool {
    mode & S_IFMT == S_IFREG
  }
}

private struct DurableControlFileSystemCallResult: Sendable {
  let result: Int
  let systemCode: Int32

  init(result: Int, systemCode: Int32) {
    self.result = result
    self.systemCode = systemCode
  }

  init(result: Int32, systemCode: Int32) {
    self.init(result: Int(result), systemCode: systemCode)
  }
}

private func capturedInt32SystemCall(
  _ operation: () -> Int32
) -> DurableControlFileSystemCallResult {
  let result = operation()
  return DurableControlFileSystemCallResult(
    result: result,
    systemCode: result < 0 ? errno : 0
  )
}

private func capturedIntSystemCall(
  _ operation: () -> Int
) -> DurableControlFileSystemCallResult {
  let result = operation()
  return DurableControlFileSystemCallResult(
    result: result,
    systemCode: result < 0 ? errno : 0
  )
}

private func retryingInt32AfterInterruption(
  _ operation: () -> Int32
) -> DurableControlFileSystemCallResult {
  while true {
    let result = capturedInt32SystemCall(operation)
    guard result.result < 0, result.systemCode == EINTR else { return result }
  }
}

private func retryingIntAfterInterruption(
  _ operation: () -> Int
) -> DurableControlFileSystemCallResult {
  while true {
    let result = capturedIntSystemCall(operation)
    guard result.result < 0, result.systemCode == EINTR else { return result }
  }
}
