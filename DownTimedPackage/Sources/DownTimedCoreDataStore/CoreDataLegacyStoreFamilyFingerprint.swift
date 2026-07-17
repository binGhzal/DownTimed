import CryptoKit
import Darwin
import Foundation

struct CoreDataLegacyStoreFamilyFingerprint: Sendable {
  struct Member: Equatable, Sendable {
    let name: String
    let deviceID: UInt64
    let inode: UInt64
    let byteCount: UInt64
    let linkCount: UInt64
    let modifiedSeconds: Int64
    let modifiedNanoseconds: Int64
    let changedSeconds: Int64
    let changedNanoseconds: Int64
    let digest: Data
  }

  enum Failure: Error, Equatable, Sendable {
    case unavailable
    case invalidMember
    case identityMismatch
  }

  private static let readBufferByteCount = 1_048_576
  private static let knownMemberNames = Set([
    "DownTimedLocal.store",
    "DownTimedLocal.store-wal",
    "DownTimedLocal.store-shm",
    "DownTimedLocal.store-journal",
  ])

  let members: [Member]

  static func capture(
    directory: URL,
    memberNames: [String]
  ) throws(Failure) -> Self {
    guard !memberNames.isEmpty,
      Set(memberNames).count == memberNames.count,
      Set(memberNames).isSubset(of: knownMemberNames)
    else {
      throw .invalidMember
    }

    let directoryDescriptor = try openDirectory(directory)
    defer { _ = Darwin.close(directoryDescriptor) }
    var members: [Member] = []
    for name in memberNames {
      members.append(
        try captureMember(named: name, relativeTo: directoryDescriptor)
      )
    }
    try validateFamily(
      members,
      relativeTo: directoryDescriptor
    )
    return Self(members: members)
  }

  func delete(
    directory: URL,
    synchronizer: DurableControlFileSynchronizer = .live
  ) throws(Failure) {
    guard !members.isEmpty else { throw .invalidMember }
    let directoryDescriptor = try Self.openDirectory(directory)
    defer { _ = Darwin.close(directoryDescriptor) }

    try Self.validateFamily(
      members,
      relativeTo: directoryDescriptor
    )
    for member in members {
      let result = member.name.withCString { pointer in
        Self.retryingInt32 {
          Darwin.unlinkat(directoryDescriptor, pointer, 0)
        }
      }
      guard result == 0 else {
        throw errno == ENOENT ? .identityMismatch : .unavailable
      }
    }

    do {
      try synchronizer.synchronize(fileDescriptor: directoryDescriptor)
    } catch {
      throw .unavailable
    }
  }

  private static func captureMember(
    named name: String,
    relativeTo directoryDescriptor: Int32
  ) throws(Failure) -> Member {
    let descriptor = name.withCString { pointer in
      retryingInt32 {
        Darwin.openat(
          directoryDescriptor,
          pointer,
          O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW
        )
      }
    }
    guard descriptor >= 0 else {
      throw errno == ELOOP ? .invalidMember : .unavailable
    }
    defer { _ = Darwin.close(descriptor) }

    guard let initialStatus = status(of: descriptor),
      initialStatus.st_mode & S_IFMT == S_IFREG,
      initialStatus.st_size >= 0
    else {
      throw .invalidMember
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
      throw .unavailable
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
      statusesAreStable(finalStatus, pathStatus)
    else {
      throw .unavailable
    }

    return Member(
      name: name,
      deviceID: UInt64(finalStatus.st_dev),
      inode: UInt64(finalStatus.st_ino),
      byteCount: UInt64(finalStatus.st_size),
      linkCount: UInt64(finalStatus.st_nlink),
      modifiedSeconds: Int64(finalStatus.st_mtimespec.tv_sec),
      modifiedNanoseconds: Int64(finalStatus.st_mtimespec.tv_nsec),
      changedSeconds: Int64(finalStatus.st_ctimespec.tv_sec),
      changedNanoseconds: Int64(finalStatus.st_ctimespec.tv_nsec),
      digest: Data(hasher.finalize())
    )
  }

  private static func validateFamily(
    _ expectedMembers: [Member],
    relativeTo directoryDescriptor: Int32
  ) throws(Failure) {
    let expectedByName = Dictionary(
      uniqueKeysWithValues: expectedMembers.map { ($0.name, $0) }
    )
    guard expectedByName.count == expectedMembers.count,
      Set(expectedByName.keys).isSubset(of: knownMemberNames)
    else {
      throw .invalidMember
    }

    for knownName in knownMemberNames {
      guard let expected = expectedByName[knownName] else {
        guard try !entryExists(named: knownName, relativeTo: directoryDescriptor) else {
          throw .identityMismatch
        }
        continue
      }
      let actual = try captureMember(
        named: knownName,
        relativeTo: directoryDescriptor
      )
      guard actual == expected else { throw .identityMismatch }
    }
  }

  private static func entryExists(
    named name: String,
    relativeTo directoryDescriptor: Int32
  ) throws(Failure) -> Bool {
    var value = stat()
    let result = name.withCString { pointer in
      retryingInt32 {
        Darwin.fstatat(
          directoryDescriptor,
          pointer,
          &value,
          AT_SYMLINK_NOFOLLOW
        )
      }
    }
    if result == 0 { return true }
    if errno == ENOENT { return false }
    throw .unavailable
  }

  private static func openDirectory(
    _ directory: URL
  ) throws(Failure) -> Int32 {
    let descriptor = directory.path.withCString { pointer in
      retryingInt32 {
        Darwin.open(pointer, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
      }
    }
    guard descriptor >= 0 else { throw .unavailable }
    return descriptor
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
