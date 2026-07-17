import CryptoKit
import Darwin
import Foundation
import SQLite3

enum CoreDataSQLiteStoreFingerprintError: Error {
  case unavailable
  case invalidStoreUUID
  case invalidMember
}

enum CoreDataSQLiteStoreFingerprintBoundary: Equatable, Sendable {
  case membersOpened
  case memberHashProgress(suffix: String, byteCount: UInt64)
  case beforeFinalValidation
  case storeUUIDRead
}

struct CoreDataSQLiteStoreFingerprint: Codable, Equatable, Sendable {
  struct Member: Codable, Equatable, Sendable {
    let suffix: String
    let byteCount: UInt64
    let digest: Data

    init?(
      suffix: String,
      byteCount: UInt64,
      digest: Data
    ) {
      guard digest.count == SHA256.byteCount else { return nil }
      self.suffix = suffix
      self.byteCount = byteCount
      self.digest = digest
    }

    init?(
      suffix: String,
      deviceID _: UInt64,
      inode _: UInt64,
      byteCount: UInt64,
      digest: Data
    ) {
      self.init(
        suffix: suffix,
        byteCount: byteCount,
        digest: digest
      )
    }

    private enum CodingKeys: String, CodingKey {
      case suffix
      case byteCount
      case digest
    }

    init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      guard
        let value = Self(
          suffix: try container.decode(String.self, forKey: .suffix),
          byteCount: try container.decode(UInt64.self, forKey: .byteCount),
          digest: try container.decode(Data.self, forKey: .digest)
        )
      else {
        throw DecodingError.dataCorruptedError(
          forKey: .digest,
          in: container,
          debugDescription: "A SQLite member fingerprint must contain a SHA-256 digest."
        )
      }
      self = value
    }
  }

  let storeUUID: String
  let members: [Member]

  static func == (lhs: Self, rhs: Self) -> Bool {
    guard lhs.storeUUID == rhs.storeUUID,
      lhs.members.count == rhs.members.count
    else {
      return false
    }

    var unmatchedMembers = rhs.members
    for member in lhs.members {
      guard let index = unmatchedMembers.firstIndex(of: member) else {
        return false
      }
      unmatchedMembers.remove(at: index)
    }
    return unmatchedMembers.isEmpty
  }

  static func capture(
    at storeURL: URL,
    onBoundary: @Sendable (CoreDataSQLiteStoreFingerprintBoundary) throws -> Void = { _ in }
  ) throws(CoreDataSQLiteStoreFingerprintError) -> Self {
    let directoryDescriptor = try openDirectory(containing: storeURL)
    defer { _ = Darwin.close(directoryDescriptor) }

    let openedMembers = try openMembers(
      at: storeURL,
      relativeTo: directoryDescriptor
    )
    defer {
      for member in openedMembers {
        _ = Darwin.close(member.descriptor)
      }
    }
    try notify(.membersOpened, using: onBoundary)

    var members: [Member] = []
    var finalStatuses: [String: stat] = [:]
    for openedMember in openedMembers {
      let hashed = try hash(
        openedMember,
        onBoundary: onBoundary
      )
      guard
        let fingerprint = Member(
          suffix: openedMember.suffix,
          byteCount: UInt64(hashed.status.st_size),
          digest: hashed.digest
        )
      else {
        throw .invalidMember
      }
      finalStatuses[openedMember.suffix] = hashed.status
      members.append(fingerprint)
    }

    guard let mainMember = openedMembers.first else { throw .unavailable }
    let storeUUID = try storeUUID(from: mainMember)
    try notify(.storeUUIDRead, using: onBoundary)
    try notify(.beforeFinalValidation, using: onBoundary)
    try validateFinalFamily(
      at: storeURL,
      relativeTo: directoryDescriptor,
      openedMembers: openedMembers,
      finalStatuses: finalStatuses
    )

    return Self(storeUUID: storeUUID, members: members)
  }

  private struct OpenMember {
    let suffix: String
    let relativeName: String
    let descriptor: Int32
    let initialStatus: stat
  }

  private struct HashedMember {
    let digest: Data
    let status: stat
  }

  private static func openDirectory(
    containing storeURL: URL
  ) throws(CoreDataSQLiteStoreFingerprintError) -> Int32 {
    let path = storeURL.deletingLastPathComponent().path
    let descriptor = path.withCString { pointer in
      retryingDescriptorCall {
        Darwin.open(
          pointer,
          O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
        )
      }
    }
    guard descriptor >= 0 else { throw .unavailable }
    return descriptor
  }

  private static func openMembers(
    at storeURL: URL,
    relativeTo directoryDescriptor: Int32
  ) throws(CoreDataSQLiteStoreFingerprintError) -> [OpenMember] {
    let storeName = storeURL.lastPathComponent
    var openedMembers: [OpenMember] = []
    var ownershipTransferred = false
    defer {
      if !ownershipTransferred {
        for openedMember in openedMembers {
          _ = Darwin.close(openedMember.descriptor)
        }
      }
    }

    for member in CoreDataSQLiteStoreFamily.members(at: storeURL) {
      let relativeName = storeName + member.suffix
      let descriptor = relativeName.withCString { pointer in
        retryingDescriptorCall {
          Darwin.openat(
            directoryDescriptor,
            pointer,
            O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW
          )
        }
      }
      if descriptor < 0 {
        let systemCode = errno
        if systemCode == ENOENT, !member.suffix.isEmpty {
          continue
        }
        if systemCode == ELOOP {
          throw .invalidMember
        }
        throw .unavailable
      }

      guard let status = status(of: descriptor) else {
        _ = Darwin.close(descriptor)
        throw .unavailable
      }
      guard status.st_mode & S_IFMT == S_IFREG, status.st_size >= 0 else {
        _ = Darwin.close(descriptor)
        throw .invalidMember
      }
      openedMembers.append(
        OpenMember(
          suffix: member.suffix,
          relativeName: relativeName,
          descriptor: descriptor,
          initialStatus: status
        ))
    }

    guard openedMembers.first?.suffix == "" else {
      throw .unavailable
    }
    ownershipTransferred = true
    return openedMembers
  }

  private static func hash(
    _ member: OpenMember,
    onBoundary: @Sendable (CoreDataSQLiteStoreFingerprintBoundary) throws -> Void
  ) throws(CoreDataSQLiteStoreFingerprintError) -> HashedMember {
    var hasher = SHA256()
    var buffer = [UInt8](repeating: 0, count: 1_048_576)
    var offset: off_t = 0

    while true {
      let readCount = buffer.withUnsafeMutableBytes { bytes in
        retryingReadCall {
          Darwin.pread(
            member.descriptor,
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
      try notify(
        .memberHashProgress(
          suffix: member.suffix,
          byteCount: UInt64(offset)
        ),
        using: onBoundary
      )
    }

    guard offset == member.initialStatus.st_size else { throw .unavailable }
    guard let finalStatus = status(of: member.descriptor) else {
      throw .unavailable
    }
    guard statusesAreStable(member.initialStatus, finalStatus) else {
      throw .unavailable
    }
    return HashedMember(
      digest: Data(hasher.finalize()),
      status: finalStatus
    )
  }

  private static func validateFinalFamily(
    at storeURL: URL,
    relativeTo directoryDescriptor: Int32,
    openedMembers: [OpenMember],
    finalStatuses: [String: stat]
  ) throws(CoreDataSQLiteStoreFingerprintError) {
    let storeName = storeURL.lastPathComponent
    let openedBySuffix = Dictionary(uniqueKeysWithValues: openedMembers.map { ($0.suffix, $0) })

    for member in CoreDataSQLiteStoreFamily.members(at: storeURL) {
      let relativeName = storeName + member.suffix
      var pathStatus = stat()
      let result = relativeName.withCString { pointer in
        retryingStatusCall {
          Darwin.fstatat(
            directoryDescriptor,
            pointer,
            &pathStatus,
            AT_SYMLINK_NOFOLLOW
          )
        }
      }

      if result != 0 {
        guard errno == ENOENT, openedBySuffix[member.suffix] == nil else {
          throw .unavailable
        }
        continue
      }

      guard let openedMember = openedBySuffix[member.suffix],
        let finalStatus = finalStatuses[member.suffix],
        pathStatus.st_mode & S_IFMT == S_IFREG,
        UInt64(pathStatus.st_dev) == UInt64(openedMember.initialStatus.st_dev),
        UInt64(pathStatus.st_ino) == UInt64(openedMember.initialStatus.st_ino),
        statusesAreStable(finalStatus, pathStatus)
      else {
        throw .unavailable
      }
    }
  }

  private static func storeUUID(
    from mainMember: OpenMember
  ) throws(CoreDataSQLiteStoreFingerprintError) -> String {
    guard mainMember.suffix.isEmpty else { throw .invalidStoreUUID }

    var database: OpaquePointer?
    let uri = "file:/dev/fd/\(mainMember.descriptor)?immutable=1&mode=ro"
    let openResult = sqlite3_open_v2(
      uri,
      &database,
      SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_PRIVATECACHE,
      nil
    )
    guard openResult == SQLITE_OK, let database else {
      if let database {
        sqlite3_close_v2(database)
      }
      throw .invalidStoreUUID
    }
    defer { sqlite3_close_v2(database) }

    var statement: OpaquePointer?
    guard
      sqlite3_prepare_v2(
        database,
        "SELECT Z_UUID FROM Z_METADATA LIMIT 1",
        -1,
        &statement,
        nil
      ) == SQLITE_OK,
      let statement
    else {
      if let statement {
        sqlite3_finalize(statement)
      }
      throw .invalidStoreUUID
    }
    defer { sqlite3_finalize(statement) }

    guard sqlite3_step(statement) == SQLITE_ROW,
      sqlite3_column_type(statement, 0) == SQLITE_TEXT,
      let value = sqlite3_column_text(statement, 0)
    else {
      throw .invalidStoreUUID
    }
    let storeUUID = String(cString: value)
    guard !storeUUID.isEmpty else { throw .invalidStoreUUID }
    return storeUUID
  }

  private static func status(of descriptor: Int32) -> stat? {
    var value = stat()
    let result = retryingStatusCall {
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

  private static func notify(
    _ boundary: CoreDataSQLiteStoreFingerprintBoundary,
    using notifier: @Sendable (CoreDataSQLiteStoreFingerprintBoundary) throws -> Void
  ) throws(CoreDataSQLiteStoreFingerprintError) {
    do {
      try notifier(boundary)
    } catch {
      throw .unavailable
    }
  }

  private static func retryingDescriptorCall(
    _ operation: () -> Int32
  ) -> Int32 {
    var result: Int32
    repeat {
      result = operation()
    } while result < 0 && errno == EINTR
    return result
  }

  private static func retryingReadCall(
    _ operation: () -> Int
  ) -> Int {
    var result: Int
    repeat {
      result = operation()
    } while result < 0 && errno == EINTR
    return result
  }

  private static func retryingStatusCall(
    _ operation: () -> Int32
  ) -> Int32 {
    var result: Int32
    repeat {
      result = operation()
    } while result != 0 && errno == EINTR
    return result
  }
}
