import CryptoKit
import Darwin
import Foundation

struct CoreDataSQLiteStoreQuarantineSystemCallResult: Sendable {
  let result: Int32
  let systemCode: Int32
}

struct CoreDataSQLiteStoreQuarantineFileSystem: Sendable {
  static let live = Self(
    renameExclusive: { directoryDescriptor, sourceName, destinationName in
      let result = sourceName.withCString { sourcePointer in
        destinationName.withCString { destinationPointer in
          Darwin.renameatx_np(
            directoryDescriptor,
            sourcePointer,
            directoryDescriptor,
            destinationPointer,
            UInt32(RENAME_EXCL)
          )
        }
      }
      return CoreDataSQLiteStoreQuarantineSystemCallResult(
        result: result,
        systemCode: result == 0 ? 0 : errno
      )
    },
    unlink: { directoryDescriptor, name in
      let result = name.withCString { pointer in
        Darwin.unlinkat(directoryDescriptor, pointer, 0)
      }
      return CoreDataSQLiteStoreQuarantineSystemCallResult(
        result: result,
        systemCode: result == 0 ? 0 : errno
      )
    }
  )

  let renameExclusive:
    @Sendable (Int32, String, String) -> CoreDataSQLiteStoreQuarantineSystemCallResult
  let unlink: @Sendable (Int32, String) -> CoreDataSQLiteStoreQuarantineSystemCallResult
}

enum CoreDataSQLiteStoreQuarantine {
  private static let knownSuffixes = ["", "-wal", "-shm", "-journal"]
  private static let readBufferByteCount = 1_048_576

  static func storeURL(
    for attempt: CoreDataMigrationAttempt,
    directory: URL
  ) -> URL {
    let canonicalURL = attempt.destinationGeneration.storeURL(in: directory)
    return canonicalURL.deletingLastPathComponent().appending(
      path: ".discarding-\(attempt.attemptID.uuidString)-\(canonicalURL.lastPathComponent)"
    )
  }

  static func destroy(
    storeURL: URL,
    fingerprint: CoreDataSQLiteStoreFingerprint,
    attemptID: UUID,
    fileSystem: CoreDataSQLiteStoreQuarantineFileSystem = .live,
    synchronizer: DurableControlFileSynchronizer = .live,
    onBoundary: @Sendable (CoreDataGenerationDiscardBoundary) -> Bool
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let directoryDescriptor = try openDirectory(containing: storeURL)
    defer { _ = Darwin.close(directoryDescriptor) }

    let canonicalBaseName = storeURL.lastPathComponent
    let quarantineBaseName =
      ".discarding-\(attemptID.uuidString)-\(canonicalBaseName)"
    let expectedMembers = try validatedMembers(from: fingerprint)
    let expectedQuarantineNames = Set(
      expectedMembers.keys.map { quarantineBaseName + $0 }
    )

    try rejectUnexpectedQuarantineEntries(
      withPrefix: quarantineBaseName,
      expectedNames: expectedQuarantineNames,
      relativeTo: directoryDescriptor
    )

    try preflightLocations(
      canonicalBaseName: canonicalBaseName,
      quarantineBaseName: quarantineBaseName,
      expectedMembers: expectedMembers,
      relativeTo: directoryDescriptor
    )

    for suffix in knownSuffixes {
      guard let expectedMember = expectedMembers[suffix] else { continue }
      let canonicalName = canonicalBaseName + suffix
      let quarantineName = quarantineBaseName + suffix
      let canonicalExists = try entryExists(
        named: canonicalName,
        relativeTo: directoryDescriptor
      )
      let quarantineExists = try entryExists(
        named: quarantineName,
        relativeTo: directoryDescriptor
      )

      if canonicalExists {
        guard
          try member(
            named: canonicalName,
            relativeTo: directoryDescriptor,
            matches: expectedMember
          )
        else {
          throw .identityMismatch
        }
        try interruptIfRequested(
          .destinationMemberValidated(suffix: suffix),
          using: onBoundary
        )
        try renameExclusive(
          from: canonicalName,
          to: quarantineName,
          relativeTo: directoryDescriptor,
          fileSystem: fileSystem
        )
        guard
          try member(
            named: quarantineName,
            relativeTo: directoryDescriptor,
            matches: expectedMember
          )
        else {
          try restoreIfPossible(
            from: quarantineName,
            to: canonicalName,
            relativeTo: directoryDescriptor,
            fileSystem: fileSystem,
            synchronizer: synchronizer
          )
          throw .identityMismatch
        }
        try interruptIfRequested(
          .destinationMemberQuarantined(suffix: suffix),
          using: onBoundary
        )
      } else if quarantineExists {
        guard
          try member(
            named: quarantineName,
            relativeTo: directoryDescriptor,
            matches: expectedMember
          )
        else {
          try restoreIfPossible(
            from: quarantineName,
            to: canonicalName,
            relativeTo: directoryDescriptor,
            fileSystem: fileSystem,
            synchronizer: synchronizer
          )
          throw .identityMismatch
        }
        try interruptIfRequested(
          .destinationMemberValidated(suffix: suffix),
          using: onBoundary
        )
        try interruptIfRequested(
          .destinationMemberQuarantined(suffix: suffix),
          using: onBoundary
        )
      }
    }

    try synchronize(directoryDescriptor, using: synchronizer)
    try interruptIfRequested(.destinationQuarantined, using: onBoundary)

    for suffix in knownSuffixes {
      let canonicalName = canonicalBaseName + suffix
      guard
        try !entryExists(
          named: canonicalName,
          relativeTo: directoryDescriptor
        )
      else {
        throw .identityMismatch
      }
    }

    for suffix in knownSuffixes {
      let quarantineName = quarantineBaseName + suffix
      let quarantineExists = try entryExists(
        named: quarantineName,
        relativeTo: directoryDescriptor
      )
      guard let expectedMember = expectedMembers[suffix] else {
        guard !quarantineExists else { throw .identityMismatch }
        continue
      }
      guard quarantineExists else { continue }
      guard
        try member(
          named: quarantineName,
          relativeTo: directoryDescriptor,
          matches: expectedMember
        )
      else {
        try restoreIfPossible(
          from: quarantineName,
          to: canonicalBaseName + suffix,
          relativeTo: directoryDescriptor,
          fileSystem: fileSystem,
          synchronizer: synchronizer
        )
        throw .identityMismatch
      }
      try unlink(
        named: quarantineName,
        relativeTo: directoryDescriptor,
        fileSystem: fileSystem
      )
    }

    try synchronize(directoryDescriptor, using: synchronizer)
    try rejectUnexpectedQuarantineEntries(
      withPrefix: quarantineBaseName,
      expectedNames: expectedQuarantineNames,
      relativeTo: directoryDescriptor
    )
    for suffix in knownSuffixes {
      guard
        try !entryExists(
          named: canonicalBaseName + suffix,
          relativeTo: directoryDescriptor
        )
      else {
        throw .identityMismatch
      }
      guard
        try !entryExists(
          named: quarantineBaseName + suffix,
          relativeTo: directoryDescriptor
        )
      else {
        throw .unavailable
      }
    }
  }

  private static func validatedMembers(
    from fingerprint: CoreDataSQLiteStoreFingerprint
  ) throws(CoreDataMigrationOwnedDestinationError)
    -> [String: CoreDataSQLiteStoreFingerprint.Member]
  {
    guard !fingerprint.storeUUID.isEmpty else { throw .identityMismatch }
    var members: [String: CoreDataSQLiteStoreFingerprint.Member] = [:]
    for member in fingerprint.members {
      guard knownSuffixes.contains(member.suffix),
        members.updateValue(member, forKey: member.suffix) == nil
      else {
        throw .identityMismatch
      }
    }
    guard members[""] != nil else { throw .identityMismatch }
    return members
  }

  private static func preflightLocations(
    canonicalBaseName: String,
    quarantineBaseName: String,
    expectedMembers: [String: CoreDataSQLiteStoreFingerprint.Member],
    relativeTo directoryDescriptor: Int32
  ) throws(CoreDataMigrationOwnedDestinationError) {
    for suffix in knownSuffixes {
      let canonicalExists = try entryExists(
        named: canonicalBaseName + suffix,
        relativeTo: directoryDescriptor
      )
      let quarantineExists = try entryExists(
        named: quarantineBaseName + suffix,
        relativeTo: directoryDescriptor
      )
      guard !(canonicalExists && quarantineExists) else {
        throw .identityMismatch
      }
      guard expectedMembers[suffix] != nil || (!canonicalExists && !quarantineExists) else {
        throw .identityMismatch
      }
    }
  }

  private static func rejectUnexpectedQuarantineEntries(
    withPrefix prefix: String,
    expectedNames: Set<String>,
    relativeTo directoryDescriptor: Int32
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let enumerationDescriptor = retryingInt32 {
      Darwin.openat(
        directoryDescriptor,
        ".",
        O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
      )
    }
    guard enumerationDescriptor >= 0 else { throw .unavailable }
    guard let directory = Darwin.fdopendir(enumerationDescriptor) else {
      _ = Darwin.close(enumerationDescriptor)
      throw .unavailable
    }
    defer { Darwin.closedir(directory) }

    while true {
      errno = 0
      guard let entry = Darwin.readdir(directory) else {
        guard errno == 0 else { throw CoreDataMigrationOwnedDestinationError.unavailable }
        return
      }
      let name = withUnsafePointer(to: entry.pointee.d_name) { pointer in
        pointer.withMemoryRebound(
          to: CChar.self,
          capacity: MemoryLayout.size(ofValue: entry.pointee.d_name)
        ) {
          String(cString: $0)
        }
      }
      guard !name.hasPrefix(prefix) || expectedNames.contains(name) else {
        throw .identityMismatch
      }
    }
  }

  private static func openDirectory(
    containing storeURL: URL
  ) throws(CoreDataMigrationOwnedDestinationError) -> Int32 {
    let path = storeURL.deletingLastPathComponent().path
    let descriptor = path.withCString { pointer in
      retryingInt32 {
        Darwin.open(pointer, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
      }
    }
    guard descriptor >= 0 else { throw .unavailable }
    return descriptor
  }

  private static func entryExists(
    named name: String,
    relativeTo directoryDescriptor: Int32
  ) throws(CoreDataMigrationOwnedDestinationError) -> Bool {
    var status = stat()
    let result = name.withCString { pointer in
      retryingInt32 {
        Darwin.fstatat(
          directoryDescriptor,
          pointer,
          &status,
          AT_SYMLINK_NOFOLLOW
        )
      }
    }
    if result == 0 { return true }
    if errno == ENOENT { return false }
    throw .unavailable
  }

  private static func member(
    named name: String,
    relativeTo directoryDescriptor: Int32,
    matches expected: CoreDataSQLiteStoreFingerprint.Member
  ) throws(CoreDataMigrationOwnedDestinationError) -> Bool {
    let descriptor = name.withCString { pointer in
      retryingInt32 {
        Darwin.openat(
          directoryDescriptor,
          pointer,
          O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW
        )
      }
    }
    if descriptor < 0 {
      if errno == ENOENT || errno == ELOOP { return false }
      throw .unavailable
    }
    defer { _ = Darwin.close(descriptor) }

    guard let initialStatus = status(of: descriptor),
      initialStatus.st_mode & S_IFMT == S_IFREG,
      initialStatus.st_size >= 0,
      UInt64(initialStatus.st_size) == expected.byteCount
    else {
      return false
    }

    var hasher = SHA256()
    var buffer = [UInt8](repeating: 0, count: readBufferByteCount)
    var offset: off_t = 0
    while true {
      let readCount = buffer.withUnsafeMutableBytes { bytes in
        retryingRead {
          Darwin.pread(
            descriptor,
            bytes.baseAddress,
            bytes.count,
            offset
          )
        }
      }
      guard readCount >= 0 else { throw .unavailable }
      guard readCount > 0 else { break }
      hasher.update(data: Data(buffer.prefix(readCount)))
      offset += off_t(readCount)
    }

    guard offset == initialStatus.st_size,
      let finalStatus = status(of: descriptor),
      statusesAreStable(initialStatus, finalStatus)
    else {
      return false
    }

    var pathStatus = stat()
    let pathResult = name.withCString { pointer in
      retryingInt32 {
        Darwin.fstatat(
          directoryDescriptor,
          pointer,
          &pathStatus,
          AT_SYMLINK_NOFOLLOW
        )
      }
    }
    guard pathResult == 0,
      statusesAreStable(finalStatus, pathStatus),
      Data(hasher.finalize()) == expected.digest
    else {
      return false
    }
    return true
  }

  private static func status(of descriptor: Int32) -> stat? {
    var value = stat()
    let result = retryingInt32 {
      Darwin.fstat(descriptor, &value)
    }
    guard result == 0 else { return nil }
    return value
  }

  private static func statusesAreStable(_ lhs: stat, _ rhs: stat) -> Bool {
    lhs.st_dev == rhs.st_dev
      && lhs.st_ino == rhs.st_ino
      && lhs.st_mode & S_IFMT == rhs.st_mode & S_IFMT
      && lhs.st_size == rhs.st_size
      && lhs.st_nlink == rhs.st_nlink
      && lhs.st_mtimespec.tv_sec == rhs.st_mtimespec.tv_sec
      && lhs.st_mtimespec.tv_nsec == rhs.st_mtimespec.tv_nsec
      && lhs.st_ctimespec.tv_sec == rhs.st_ctimespec.tv_sec
      && lhs.st_ctimespec.tv_nsec == rhs.st_ctimespec.tv_nsec
  }

  private static func renameExclusive(
    from sourceName: String,
    to destinationName: String,
    relativeTo directoryDescriptor: Int32,
    fileSystem: CoreDataSQLiteStoreQuarantineFileSystem
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let call = fileSystem.renameExclusive(
      directoryDescriptor,
      sourceName,
      destinationName
    )
    guard call.result == 0 else {
      if call.systemCode == EEXIST || call.systemCode == ENOENT {
        throw CoreDataMigrationOwnedDestinationError.identityMismatch
      }
      throw .unavailable
    }
  }

  private static func restoreIfPossible(
    from sourceName: String,
    to destinationName: String,
    relativeTo directoryDescriptor: Int32,
    fileSystem: CoreDataSQLiteStoreQuarantineFileSystem,
    synchronizer: DurableControlFileSynchronizer
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let call = fileSystem.renameExclusive(
      directoryDescriptor,
      sourceName,
      destinationName
    )
    if call.result == 0 {
      try synchronize(directoryDescriptor, using: synchronizer)
      return
    }
    guard call.systemCode == EEXIST || call.systemCode == ENOENT else {
      throw .unavailable
    }
  }

  private static func unlink(
    named name: String,
    relativeTo directoryDescriptor: Int32,
    fileSystem: CoreDataSQLiteStoreQuarantineFileSystem
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let call = fileSystem.unlink(directoryDescriptor, name)
    guard call.result == 0 else { throw .unavailable }
  }

  private static func synchronize(
    _ directoryDescriptor: Int32,
    using synchronizer: DurableControlFileSynchronizer
  ) throws(CoreDataMigrationOwnedDestinationError) {
    do {
      try synchronizer.synchronize(
        fileDescriptor: directoryDescriptor
      )
    } catch {
      throw .unavailable
    }
  }

  private static func interruptIfRequested(
    _ boundary: CoreDataGenerationDiscardBoundary,
    using interruption: @Sendable (CoreDataGenerationDiscardBoundary) -> Bool
  ) throws(CoreDataMigrationOwnedDestinationError) {
    if interruption(boundary) {
      throw .unavailable
    }
  }

  private static func retryingInt32(_ operation: () -> Int32) -> Int32 {
    var result: Int32
    repeat {
      result = operation()
    } while result < 0 && errno == EINTR
    return result
  }

  private static func retryingRead(_ operation: () -> Int) -> Int {
    var result: Int
    repeat {
      result = operation()
    } while result < 0 && errno == EINTR
    return result
  }
}
