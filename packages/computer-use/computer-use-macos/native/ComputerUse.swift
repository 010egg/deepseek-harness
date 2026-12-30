import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

struct HelperFailure: Error {
  let code: String
  let message: String
}

func failure(_ code: String, _ message: String) -> HelperFailure {
  HelperFailure(code: code, message: message)
}

let keyCodes: [String: CGKeyCode] = [
  "return": 36, "enter": 36, "tab": 48, "escape": 53, "space": 49, "delete": 51,
  "forwarddelete": 117, "up": 126, "down": 125, "left": 123, "right": 124,
  "home": 115, "end": 119, "pageup": 116, "pagedown": 121,
  "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
  "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
  "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28,
  "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
]

func modifierMask(_ names: [String]) -> CGEventFlags {
  var flags: CGEventFlags = []
  for name in names {
    switch name.lowercased() {
    case "command", "cmd": flags.insert(.maskCommand)
    case "shift": flags.insert(.maskShift)
    case "option", "alt": flags.insert(.maskAlternate)
    case "control", "ctrl": flags.insert(.maskControl)
    default: break
    }
  }
  return flags
}

func emit(_ value: [String: Any]) {
  let data = try! JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
  FileHandle.standardOutput.write(data)
  FileHandle.standardOutput.write("\n".data(using: .utf8)!)
}

func appsSnapshot() -> [[String: Any]] {
  NSWorkspace.shared.runningApplications.compactMap { app in
    guard let bundleId = app.bundleIdentifier else { return nil }
    return [
      "bundleId": bundleId,
      "name": app.localizedName ?? bundleId,
      "pid": Int(app.processIdentifier),
      "active": app.isActive,
      "hidden": app.isHidden,
    ]
  }.sorted { ($0["bundleId"] as? String ?? "") < ($1["bundleId"] as? String ?? "") }
}

func windowsSnapshot(pidLimit: pid_t?) -> [[String: Any]] {
  guard let raw = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
  var out: [[String: Any]] = []
  for entry in raw {
    guard let pid = entry[kCGWindowOwnerPID as String] as? pid_t else { continue }
    if let limit = pidLimit, pid != limit { continue }
    guard let windowId = entry[kCGWindowNumber as String] as? Int else { continue }
    guard let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
          let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
          bounds.width > 1, bounds.height > 1 else { continue }
    let layer: Int = (entry[kCGWindowLayer as String] as? Int) ?? 0
    let title: String = (entry[kCGWindowName as String] as? String) ?? ""
    let geometry: [String: Double] = [
      "x": Double(bounds.origin.x),
      "y": Double(bounds.origin.y),
      "width": Double(bounds.width),
      "height": Double(bounds.height),
    ]
    var row: [String: Any] = [:]
    row["windowId"] = windowId
    row["pid"] = Int(pid)
    row["layer"] = layer
    row["title"] = title
    row["bounds"] = geometry
    out.append(row)
  }
  return out.sorted { ($0["windowId"] as? Int ?? 0) < ($1["windowId"] as? Int ?? 0) }
}

func windowBounds(windowId: CGWindowID) throws -> CGRect {
  guard let raw = CGWindowListCopyWindowInfo([.optionIncludingWindow], windowId) as? [[String: Any]] else {
    throw failure("WINDOW_NOT_FOUND", "window \(windowId) is not available")
  }
  for entry in raw where (entry[kCGWindowNumber as String] as? Int) == Int(windowId) {
    if let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
       let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) {
      return bounds
    }
  }
  throw failure("WINDOW_NOT_FOUND", "window \(windowId) has no geometry")
}

func windowArea(_ row: [String: Any]) -> Double {
  guard let bounds = row["bounds"] as? [String: Double] else { return 0 }
  let width: Double = bounds["width"] ?? 0
  let height: Double = bounds["height"] ?? 0
  return width * height
}

func largestWindowId(forPid pid: pid_t) throws -> Int {
  var bestId = 0
  var bestArea: Double = 0
  for row in windowsSnapshot(pidLimit: pid) {
    let layer: Int = (row["layer"] as? Int) ?? 0
    if layer != 0 { continue }
    let area = windowArea(row)
    guard let id = row["windowId"] as? Int else { continue }
    if area > bestArea {
      bestArea = area
      bestId = id
    }
  }
  guard bestId != 0 else {
    throw failure("WINDOW_NOT_FOUND", "pid \(pid) has no ordinary on-screen window; it may be hidden, minimized, or closed")
  }
  return bestId
}

func writePNG(_ image: CGImage, to path: String) throws {
  let url = URL(fileURLWithPath: path)
  guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    throw failure("CAPTURE_WRITE_FAILED", "cannot write PNG to \(path)")
  }
  CGImageDestinationAddImage(destination, image, nil)
  guard CGImageDestinationFinalize(destination) else {
    throw failure("CAPTURE_WRITE_FAILED", "cannot finalize PNG at \(path)")
  }
}

func captureWindow(windowId: CGWindowID, outPath: String) async throws -> [String: Any] {
  guard CGPreflightScreenCaptureAccess() else {
    throw failure("SCREEN_RECORDING_DENIED", "macOS Screen Recording permission is not granted for this helper; grant it in System Settings > Privacy & Security > Screen Recording")
  }
  let bounds = try windowBounds(windowId: windowId)
  let content: SCShareableContent
  do {
    content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
  } catch {
    throw failure("SCREEN_RECORDING_DENIED", "ScreenCaptureKit could not enumerate shareable content; grant Screen Recording permission: \(error)")
  }
  guard let window = content.windows.first(where: { $0.windowID == windowId }) else {
    throw failure("WINDOW_NOT_FOUND", "window \(windowId) is not shareable; it may be minimized, on another Space, or protected")
  }
  let filter = SCContentFilter(desktopIndependentWindow: window)
  let config = SCStreamConfiguration()
  let scale = max(1.0, Double(filter.pointPixelScale))
  config.width = Int((Double(bounds.width) * scale).rounded())
  config.height = Int((Double(bounds.height) * scale).rounded())
  config.showsCursor = false
  config.ignoreShadowsSingleWindow = true
  let image: CGImage
  do {
    image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
  } catch {
    throw failure("CAPTURE_FAILED", "macOS returned no image for window \(windowId): \(error)")
  }
  try writePNG(image, to: outPath)
  return [
    "target": [
      "kind": "window",
      "bundleId": window.owningApplication?.bundleIdentifier ?? "",
      "pid": Int(window.owningApplication?.processID ?? 0),
      "title": window.title ?? "",
      "windowId": Int(windowId),
    ],
    "image": [
      "path": outPath,
      "width": image.width,
      "height": image.height,
      "scale": scale,
      "originX": Double(bounds.origin.x),
      "originY": Double(bounds.origin.y),
    ],
  ]
}

func captureDisplay(displayId: CGDirectDisplayID?, outPath: String) async throws -> [String: Any] {
  guard CGPreflightScreenCaptureAccess() else {
    throw failure("SCREEN_RECORDING_DENIED", "macOS Screen Recording permission is not granted for this helper")
  }
  let content: SCShareableContent
  do {
    content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
  } catch {
    throw failure("SCREEN_RECORDING_DENIED", "ScreenCaptureKit could not enumerate shareable content: \(error)")
  }
  let target: SCDisplay
  if let wanted = displayId {
    guard let match = content.displays.first(where: { $0.displayID == wanted }) else {
      throw failure("DISPLAY_NOT_FOUND", "display \(wanted) is not shareable")
    }
    target = match
  } else {
    guard let main = content.displays.first else {
      throw failure("DISPLAY_NOT_FOUND", "no shareable display is available")
    }
    target = main
  }
  let filter = SCContentFilter(display: target, excludingWindows: [])
  let config = SCStreamConfiguration()
  let scale = max(1.0, Double(filter.pointPixelScale))
  config.width = Int((Double(target.width) * scale).rounded())
  config.height = Int((Double(target.height) * scale).rounded())
  config.showsCursor = false
  let image: CGImage
  do {
    image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
  } catch {
    throw failure("CAPTURE_FAILED", "macOS returned no display image: \(error)")
  }
  try writePNG(image, to: outPath)
  let global = CGDisplayBounds(target.displayID)
  return [
    "target": ["kind": "display", "bundleId": "", "pid": 0, "title": "display \(target.displayID)", "windowId": 0],
    "display": ["displayId": Int(target.displayID), "globalOriginX": Double(global.origin.x), "globalOriginY": Double(global.origin.y)],
    "image": [
      "path": outPath,
      "width": image.width,
      "height": image.height,
      "scale": scale,
      "originX": Double(global.origin.x),
      "originY": Double(global.origin.y),
    ],
  ]
}

func axAttribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
  return value
}

func axString(_ element: AXUIElement, _ name: String) -> String {
  guard let raw = axAttribute(element, name) else { return "" }
  if let text = raw as? String { return text }
  if let number = raw as? NSNumber { return number.stringValue }
  return ""
}

func axFrame(_ element: AXUIElement) -> [String: Double]? {
  guard let positionRaw = axAttribute(element, kAXPositionAttribute),
        let sizeRaw = axAttribute(element, kAXSizeAttribute) else { return nil }
  var point = CGPoint.zero
  var size = CGSize.zero
  guard AXValueGetValue(positionRaw as! AXValue, .cgPoint, &point),
        AXValueGetValue(sizeRaw as! AXValue, .cgSize, &size) else { return nil }
  return ["x": Double(point.x), "y": Double(point.y), "width": Double(size.width), "height": Double(size.height)]
}

func axDump(pid: pid_t, maxDepth: Int, maxNodes: Int) throws -> [[String: Any]] {
  try requireAccessibility()
  let app = AXUIElementCreateApplication(pid)
  var out: [[String: Any]] = []
  func walk(_ element: AXUIElement, _ depth: Int) {
    if out.count >= maxNodes || depth > maxDepth { return }
    let role = axString(element, kAXRoleAttribute)
    if role.isEmpty { return }
    var row: [String: Any] = [:]
    row["role"] = role
    row["depth"] = depth
    let subrole = axString(element, kAXSubroleAttribute)
    if !subrole.isEmpty { row["subrole"] = subrole }
    let title = axString(element, kAXTitleAttribute)
    if !title.isEmpty { row["title"] = title }
    let description = axString(element, kAXDescriptionAttribute)
    if !description.isEmpty { row["description"] = description }
    let value = axString(element, kAXValueAttribute)
    if !value.isEmpty { row["value"] = String(value.prefix(400)) }
    let placeholder = axString(element, "AXPlaceholderValue")
    if !placeholder.isEmpty { row["placeholder"] = placeholder }
    if let frame = axFrame(element) { row["frame"] = frame }
    out.append(row)
    if let children = axAttribute(element, kAXChildrenAttribute) as? [AXUIElement] {
      for child in children { walk(child, depth + 1) }
    }
  }
  if let windows = axAttribute(app, kAXWindowsAttribute) as? [AXUIElement] {
    for window in windows { walk(window, 0) }
  }
  return out
}

func requireAccessibility() throws {
  guard AXIsProcessTrusted() else {
    throw failure("ACCESSIBILITY_DENIED", "macOS Accessibility permission is not granted for this helper; grant it in System Settings > Privacy & Security > Accessibility")
  }
}

func pidForBundle(_ bundleId: String) throws -> pid_t {
  guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleId }) else {
    throw failure("APP_NOT_RUNNING", "no running application has bundle id \(bundleId)")
  }
  return app.processIdentifier
}

func requireFrontmost(bundleId: String?, pid: pid_t?) throws {
  guard let front = NSWorkspace.shared.frontmostApplication else {
    throw failure("FOCUS_UNKNOWN", "cannot determine the frontmost application")
  }
  if let expected = pid, front.processIdentifier != expected {
    throw failure("FOCUS_LOST", "target pid \(expected) is not frontmost (\(front.localizedName ?? "another app") pid \(front.processIdentifier) is); observe again before acting")
  }
  if let expectedBundle = bundleId, front.bundleIdentifier != expectedBundle {
    throw failure("FOCUS_LOST", "target \(expectedBundle) is not frontmost (\(front.bundleIdentifier ?? "unknown") is); observe again before acting")
  }
}

func activate(pid: pid_t) throws -> [String: Any] {
  guard let app = NSRunningApplication(processIdentifier: pid) else {
    throw failure("APP_NOT_RUNNING", "pid \(pid) is not a running application")
  }
  _ = app.activate(options: [])
  let deadline = Date().addingTimeInterval(2.0)
  while Date() < deadline {
    if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid { break }
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
  }
  guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
    throw failure("ACTIVATION_FAILED", "pid \(pid) did not become frontmost; the app may be minimized, on another Space, or refusing activation")
  }
  return ["pid": Int(pid), "bundleId": app.bundleIdentifier ?? "", "name": app.localizedName ?? ""]
}

func mousePoint(_ raw: Any?) throws -> CGPoint {
  guard let dict = raw as? [String: Any] else {
    throw failure("INVALID_POINT", "a {x,y} point in global screen coordinates is required")
  }
  let x = (dict["x"] as? Double) ?? (dict["x"] as? Int).map(Double.init)
  let y = (dict["y"] as? Double) ?? (dict["y"] as? Int).map(Double.init)
  guard let px = x, let py = y else {
    throw failure("INVALID_POINT", "a {x,y} point in global screen coordinates is required")
  }
  return CGPoint(x: px, y: py)
}

func postMouse(_ type: CGEventType, _ point: CGPoint, button: CGMouseButton, clickCount: Int) throws {
  guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button) else {
    throw failure("INPUT_FAILED", "cannot create a mouse event")
  }
  event.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
  event.post(tap: .cghidEventTap)
}

func pressKey(_ keyCode: CGKeyCode, flags: CGEventFlags) throws {
  try requireAccessibility()
  guard let down = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
        let up = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
    throw failure("INPUT_FAILED", "cannot create a keyboard event")
  }
  down.flags = flags
  up.flags = flags
  down.post(tap: .cghidEventTap)
  up.post(tap: .cghidEventTap)
}

func typeText(_ text: String) throws {
  guard !text.isEmpty else { throw failure("INVALID_TEXT", "text must not be empty") }
  try requireAccessibility()
  let characters = Array(text)
  var index = 0
  while index < characters.count {
    let chunk = String(characters[index..<min(index + 16, characters.count)])
    index += 16
    guard let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
          let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) else {
      throw failure("INPUT_FAILED", "cannot create a keyboard event")
    }
    let units = Array(chunk.utf16)
    down.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
    up.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
    down.post(tap: .cghidEventTap)
    up.post(tap: .cghidEventTap)
    usleep(12_000)
  }
}

func readRequest() throws -> [String: Any] {
  let data = FileHandle.standardInput.readDataToEndOfFile()
  guard !data.isEmpty, let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
    throw failure("INVALID_REQUEST", "stdin must carry one JSON object")
  }
  return parsed
}

func perform(_ request: [String: Any]) async throws -> [String: Any] {
  switch request["op"] as? String ?? "" {
  case "status":
    return [
      "accessibility": AXIsProcessTrusted(),
      "screenRecording": CGPreflightScreenCaptureAccess(),
    ]
  case "listApps":
    return ["apps": appsSnapshot()]
  case "ax":
    guard let bundleId = request["bundleId"] as? String else {
      throw failure("INVALID_REQUEST", "ax requires bundleId")
    }
    let maxDepth = (request["maxDepth"] as? Int) ?? 24
    let maxNodes = (request["maxNodes"] as? Int) ?? 1200
    return ["nodes": try axDump(pid: try pidForBundle(bundleId), maxDepth: maxDepth, maxNodes: maxNodes)]
  case "listWindows":
    if let bundleId = request["bundleId"] as? String {
      return ["windows": windowsSnapshot(pidLimit: try pidForBundle(bundleId))]
    }
    return ["windows": windowsSnapshot(pidLimit: nil)]
  case "observe":
    guard let outPath = request["outPath"] as? String, outPath.hasPrefix("/") else {
      throw failure("INVALID_REQUEST", "observe requires an absolute outPath")
    }
    if request["target"] as? String == "display" {
      return try await captureDisplay(displayId: (request["displayId"] as? Int).map { CGDirectDisplayID($0) }, outPath: outPath)
    }
    var windowId: CGWindowID
    if let explicit = request["windowId"] as? Int {
      windowId = CGWindowID(explicit)
    } else if let bundleId = request["bundleId"] as? String {
      windowId = CGWindowID(try largestWindowId(forPid: try pidForBundle(bundleId)))
    } else {
      throw failure("INVALID_REQUEST", "observing an app requires bundleId or windowId")
    }
    var result = try await captureWindow(windowId: windowId, outPath: outPath)
    let front = NSWorkspace.shared.frontmostApplication
    result["frontmost"] = ["bundleId": front?.bundleIdentifier ?? "", "pid": Int(front?.processIdentifier ?? 0)]
    return result
  case "act":
    let action = request["action"] as? String ?? ""
    let bundleId = request["bundleId"] as? String
    let targetPid: pid_t? = try bundleId.map { try pidForBundle($0) }
    switch action {
    case "activate":
      guard let pid = targetPid else { throw failure("INVALID_REQUEST", "activate requires bundleId") }
      return try activate(pid: pid)
    case "move":
      let point = try mousePoint(request["to"])
      try postMouse(.mouseMoved, point, button: .left, clickCount: 0)
      return ["dispatched": "move"]
    case "click":
      let point = try mousePoint(request["to"])
      try requireFrontmost(bundleId: bundleId, pid: targetPid)
      let count = request["clickCount"] as? Int ?? 1
      try postMouse(.mouseMoved, point, button: .left, clickCount: 0)
      for step in 1...max(1, count) {
        try postMouse(.leftMouseDown, point, button: .left, clickCount: step)
        try postMouse(.leftMouseUp, point, button: .left, clickCount: step)
      }
      return ["dispatched": "click", "clickCount": count]
    case "drag":
      let from = try mousePoint(request["from"])
      let to = try mousePoint(request["to"])
      try requireFrontmost(bundleId: bundleId, pid: targetPid)
      try postMouse(.leftMouseDown, from, button: .left, clickCount: 1)
      defer { try? postMouse(.leftMouseUp, to, button: .left, clickCount: 1) }
      let steps = 12
      for step in 1...steps {
        let t = Double(step) / Double(steps)
        try postMouse(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t), button: .left, clickCount: 1)
        usleep(8_000)
      }
      return ["dispatched": "drag"]
    case "scroll":
      let point = try mousePoint(request["to"])
      try requireFrontmost(bundleId: bundleId, pid: targetPid)
      let deltaY = (request["deltaY"] as? Double) ?? Double(request["deltaY"] as? Int ?? 0)
      guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(deltaY), wheel2: 0, wheel3: 0) else {
        throw failure("INPUT_FAILED", "cannot create a scroll event")
      }
      event.location = point
      event.post(tap: .cghidEventTap)
      return ["dispatched": "scroll", "deltaY": deltaY]
    case "type":
      guard let text = request["text"] as? String else { throw failure("INVALID_REQUEST", "type requires text") }
      try requireFrontmost(bundleId: bundleId, pid: targetPid)
      try typeText(text)
      return ["dispatched": "type", "length": text.utf16.count]
    case "key":
      guard let name = request["key"] as? String, let code = keyCodes[name.lowercased()] else {
        throw failure("INVALID_KEY", "unknown key name")
      }
      try requireFrontmost(bundleId: bundleId, pid: targetPid)
      try pressKey(code, flags: modifierMask(request["modifiers"] as? [String] ?? []))
      return ["dispatched": "key", "key": name]
    default:
      throw failure("INVALID_ACTION", "unknown action \(action)")
    }
  default:
    throw failure("INVALID_OP", "unknown op")
  }
}

@main
struct ComputerUseHelper {
  static func main() async {
    do {
      var result = try await perform(try readRequest())
      result["ok"] = true
      emit(result)
    } catch let error as HelperFailure {
      emit(["ok": false, "error": ["code": error.code, "message": error.message]])
      exit(2)
    } catch {
      emit(["ok": false, "error": ["code": "INTERNAL", "message": String(describing: error)]])
      exit(3)
    }
  }
}
