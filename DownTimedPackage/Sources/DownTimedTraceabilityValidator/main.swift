import CryptoKit
import Darwin
import DownTimedReleaseValidation
import Foundation

private enum CLIError: Error, CustomStringConvertible {
  case usage(String)
  case input(String)

  var description: String {
    switch self {
    case .usage(let message), .input(let message): message
    }
  }

  var exitCode: Int32 {
    switch self {
    case .usage: 64
    case .input: 66
    }
  }
}

private struct Options {
  let repositoryRoot: URL
  let manifestPath: String
  let mode: TraceabilityValidationMode

  static func parse(_ arguments: [String]) throws -> Self {
    var values: [String: String] = [:]
    var index = 0
    while index < arguments.count {
      let option = arguments[index]
      guard option.hasPrefix("--") else {
        throw CLIError.usage("unexpected argument: \(option)")
      }
      guard index + 1 < arguments.count else {
        throw CLIError.usage("missing value for \(option)")
      }
      guard values[option] == nil else {
        throw CLIError.usage("duplicate option: \(option)")
      }
      values[option] = arguments[index + 1]
      index += 2
    }

    let supported = Set([
      "--repository-root",
      "--manifest",
      "--mode",
    ])
    if let unknown = values.keys.first(where: { !supported.contains($0) }) {
      throw CLIError.usage("unknown option: \(unknown)")
    }
    guard let rootPath = values["--repository-root"], rootPath.hasPrefix("/") else {
      throw CLIError.usage("--repository-root must be an absolute path")
    }
    guard let manifestPath = values["--manifest"], !manifestPath.isEmpty,
      !manifestPath.hasPrefix("/"),
      !NSString(string: manifestPath).pathComponents.contains("..")
    else {
      throw CLIError.usage("--manifest must be a nonescaping repository-relative path")
    }
    guard let rawMode = values["--mode"],
      let mode = TraceabilityValidationMode(rawValue: rawMode)
    else {
      throw CLIError.usage("--mode must be development or release")
    }
    return Self(
      repositoryRoot: URL(fileURLWithPath: rootPath, isDirectory: true)
        .standardizedFileURL,
      manifestPath: manifestPath,
      mode: mode
    )
  }
}

private func sourceFingerprint(repositoryRoot: URL) throws -> String {
  let standardOutput = Pipe()
  let standardError = Pipe()
  let process = Process()
  process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
  process.arguments = [
    "-C", repositoryRoot.path,
    "ls-files", "-z", "--cached", "--others", "--exclude-standard",
  ]
  process.standardOutput = standardOutput
  process.standardError = standardError
  try process.run()
  let output = standardOutput.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  guard process.terminationStatus == 0 else {
    let message = String(
      decoding: standardError.fileHandleForReading.readDataToEndOfFile(),
      as: UTF8.self
    )
    throw CLIError.input("cannot enumerate repository source: \(message)")
  }

  let paths = output.split(separator: 0).map { String(decoding: $0, as: UTF8.self) }
    .filter { !$0.hasPrefix("Documentation/Release/") }
    .sorted()
  var fingerprintBytes = Data()
  for path in paths {
    appendFingerprintField(path, to: &fingerprintBytes)
    let url = repositoryRoot.appending(path: path)
    let values = try? url.resourceValues(forKeys: [
      .isRegularFileKey,
      .isSymbolicLinkKey,
    ])
    if values?.isSymbolicLink == true {
      appendFingerprintField("symlink", to: &fingerprintBytes)
      let destination = try FileManager.default.destinationOfSymbolicLink(atPath: url.path)
      appendFingerprintField(destination, to: &fingerprintBytes)
    } else if values?.isRegularFile == true {
      appendFingerprintField("file", to: &fingerprintBytes)
      let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
      let permissions = attributes[.posixPermissions] as? NSNumber
      appendFingerprintField(String(permissions?.uint16Value ?? 0), to: &fingerprintBytes)
      appendFingerprintField(
        try Data(contentsOf: url, options: [.mappedIfSafe]), to: &fingerprintBytes)
    } else {
      appendFingerprintField("deleted", to: &fingerprintBytes)
    }
  }
  let digest = SHA256.hash(data: fingerprintBytes)
    .map { String(format: "%02x", $0) }
    .joined()
  return "sha256:\(digest)"
}

private func appendFingerprintField(_ value: String, to data: inout Data) {
  appendFingerprintField(Data(value.utf8), to: &data)
}

private func appendFingerprintField(_ value: Data, to data: inout Data) {
  var length = UInt64(value.count).bigEndian
  withUnsafeBytes(of: &length) { data.append(contentsOf: $0) }
  data.append(value)
}

private func run() throws -> Int32 {
  let options = try Options.parse(Array(CommandLine.arguments.dropFirst()))
  let manifestURL = options.repositoryRoot.appending(path: options.manifestPath)
  guard FileManager.default.fileExists(atPath: manifestURL.path) else {
    throw CLIError.input("manifest not found: \(manifestURL.path)")
  }

  let data: Data
  do {
    data = try Data(contentsOf: manifestURL)
  } catch {
    throw CLIError.input("manifest cannot be read: \(error)")
  }

  let decoder = JSONDecoder()
  decoder.dateDecodingStrategy = .iso8601
  let manifest: TraceabilityManifest
  do {
    manifest = try decoder.decode(TraceabilityManifest.self, from: data)
  } catch {
    throw CLIError.input("manifest cannot be decoded: \(error)")
  }

  let sourceRevision: String?
  if options.mode == .release {
    let fingerprint = try sourceFingerprint(repositoryRoot: options.repositoryRoot)
    sourceRevision = fingerprint
    print("source provenance: \(fingerprint)")
  } else {
    sourceRevision = nil
  }
  let report = TraceabilityValidator().validate(
    manifest,
    repositoryRoot: options.repositoryRoot,
    mode: options.mode,
    now: Date(),
    sourceRevision: sourceRevision
  )
  for diagnostic in report.diagnostics {
    print("\(diagnostic.severity.rawValue): \(diagnostic.code): \(diagnostic.message)")
  }
  if report.hasErrors { return 1 }
  print(
    "traceability valid for \(options.mode.rawValue) mode "
      + "(\(manifest.cases.count) child cases, \(manifest.artifacts.count) artifacts)"
  )
  return 0
}

do {
  exit(try run())
} catch let error as CLIError {
  fputs("error: \(error.description)\n", stderr)
  fputs(
    "usage: DownTimedTraceabilityValidator --repository-root <absolute path> "
      + "--manifest <repository-relative path> --mode development|release\n",
    stderr
  )
  exit(error.exitCode)
} catch {
  fputs("error: \(error)\n", stderr)
  exit(70)
}
