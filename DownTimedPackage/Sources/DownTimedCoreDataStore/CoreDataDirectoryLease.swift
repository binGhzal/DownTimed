import Darwin
import Foundation

enum CoreDataDirectoryLeaseError: Error {
  case unavailable
}

final class CoreDataDirectoryLease: @unchecked Sendable {
  static let defaultLockFileName = ".downtimed-store.lock"

  enum Mode {
    case shared
    case exclusive
  }

  private let registryKey: String
  private let mode: Mode
  private let releaseLock = NSLock()
  private var released = false

  private init(registryKey: String, mode: Mode) {
    self.registryKey = registryKey
    self.mode = mode
  }

  static func acquire(
    directory: URL,
    mode: Mode,
    lockFileName: String = defaultLockFileName
  ) throws(CoreDataDirectoryLeaseError) -> CoreDataDirectoryLease {
    guard
      !lockFileName.isEmpty,
      lockFileName != ".",
      lockFileName != "..",
      !lockFileName.contains("/"),
      lockFileName.utf8.count <= 255
    else {
      throw .unavailable
    }
    let directoryPath = directory.standardizedFileURL
      .resolvingSymlinksInPath().path
    let registryKey = "\(directoryPath)\0\(lockFileName)"
    do {
      try CoreDataFileProtection.applyAndVerify(
        to: URL(filePath: directoryPath)
      )
    } catch {
      throw .unavailable
    }
    guard
      CoreDataDirectoryLeaseRegistry.shared.acquire(
        key: registryKey,
        directoryPath: directoryPath,
        lockFileName: lockFileName,
        mode: mode
      )
    else {
      throw .unavailable
    }
    return CoreDataDirectoryLease(registryKey: registryKey, mode: mode)
  }

  func release() {
    releaseLock.lock()
    guard !released else {
      releaseLock.unlock()
      return
    }
    released = true
    releaseLock.unlock()

    CoreDataDirectoryLeaseRegistry.shared.release(key: registryKey, mode: mode)
  }

  deinit {
    release()
  }
}

private final class CoreDataDirectoryLeaseRegistry: @unchecked Sendable {
  static let shared = CoreDataDirectoryLeaseRegistry()

  private struct State {
    let descriptor: Int32
    let mode: CoreDataDirectoryLease.Mode
    var holderCount: Int
  }

  private let lock = NSLock()
  private var states: [String: State] = [:]

  func acquire(
    key: String,
    directoryPath: String,
    lockFileName: String,
    mode: CoreDataDirectoryLease.Mode
  ) -> Bool {
    lock.lock()
    defer { lock.unlock() }

    if var state = states[key] {
      guard state.mode == .shared, mode == .shared else { return false }
      state.holderCount += 1
      states[key] = state
      return true
    }

    let lockURL = URL(filePath: directoryPath).appending(
      path: lockFileName
    )
    let descriptor = Darwin.open(
      lockURL.path,
      O_CREAT | O_RDWR | O_CLOEXEC,
      S_IRUSR | S_IWUSR
    )
    guard descriptor >= 0 else { return false }
    do {
      try CoreDataFileProtection.applyAndVerify(to: lockURL)
    } catch {
      Darwin.close(descriptor)
      return false
    }

    var fileLock = flock()
    fileLock.l_start = 0
    fileLock.l_len = 0
    fileLock.l_pid = 0
    fileLock.l_type = Int16(mode == .shared ? F_RDLCK : F_WRLCK)
    fileLock.l_whence = Int16(SEEK_SET)
    guard Darwin.fcntl(descriptor, F_SETLK, &fileLock) != -1 else {
      Darwin.close(descriptor)
      return false
    }
    states[key] = State(descriptor: descriptor, mode: mode, holderCount: 1)
    return true
  }

  func release(key: String, mode: CoreDataDirectoryLease.Mode) {
    lock.lock()
    defer { lock.unlock() }
    guard var state = states[key], state.mode == mode else { return }

    state.holderCount -= 1
    guard state.holderCount == 0 else {
      states[key] = state
      return
    }

    var fileLock = flock()
    fileLock.l_start = 0
    fileLock.l_len = 0
    fileLock.l_pid = 0
    fileLock.l_type = Int16(F_UNLCK)
    fileLock.l_whence = Int16(SEEK_SET)
    _ = Darwin.fcntl(state.descriptor, F_SETLK, &fileLock)
    Darwin.close(state.descriptor)
    states.removeValue(forKey: key)
  }
}
