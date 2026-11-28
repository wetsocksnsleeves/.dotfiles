#!/bin/bash

# @vicinae.schemaVersion 1
# @vicinae.title Full RGB on External Displays
# @vicinae.mode compact
# @vicinae.packageName Display
# @vicinae.icon 🌈
# @vicinae.keywords ["color", "rgb", "ycbcr", "range", "monitor"]
# @vicinae.argument1 { "type": "text", "placeholder": "full | limited", "optional": true }
# @vicinae.description Switch external displays to RGB full range (macOS often picks YCbCr limited), or RGB limited to compare

# Talks to the Apple Silicon display controller through private IOMobileFramebuffer calls,
# compiled once and cached by source hash
src=$(cat <<'SWIFT'
import Foundation
import IOKit

typealias OpenFn = @convention(c) (io_service_t, mach_port_t, UInt32, UnsafeMutablePointer<UnsafeMutableRawPointer?>) -> Int32
typealias GetModesFn = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<Unmanaged<CFArray>?>, UnsafeMutablePointer<Unmanaged<CFArray>?>) -> Int32
typealias GetModeFn = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32
typealias SetModeFn = @convention(c) (UnsafeMutableRawPointer, Int32, Int32) -> Int32

guard let lib = dlopen("/System/Library/PrivateFrameworks/IOMobileFramebuffer.framework/IOMobileFramebuffer", RTLD_NOW),
      let openSym = dlsym(lib, "IOMobileFramebufferOpen"),
      let getModesSym = dlsym(lib, "IOMobileFramebufferGetSupportedDigitalOutModes"),
      let getModeSym = dlsym(lib, "IOMobileFramebufferGetDigitalOutMode"),
      let setModeSym = dlsym(lib, "IOMobileFramebufferSetDigitalOutMode") else {
  print("IOMobileFramebuffer API not available (Apple Silicon only)")
  exit(1)
}
let fbOpen = unsafeBitCast(openSym, to: OpenFn.self)
let getModes = unsafeBitCast(getModesSym, to: GetModesFn.self)
let getMode = unsafeBitCast(getModeSym, to: GetModeFn.self)
let setMode = unsafeBitCast(setModeSym, to: SetModeFn.self)

let rgbEncoding = 0
let fullRange = 0
let limitedRange = 1
let wantedRange = CommandLine.arguments.dropFirst().first == "limited" ? limitedRange : fullRange
let sdrEotf = 0
let defaultRgbColorimetry = 10 // HDR RGB modes use 9 (BT.2020), SDR RGB uses 10

func int(_ mode: NSDictionary, _ key: String) -> Int { (mode[key] as? NSNumber)?.intValue ?? -1 }

func describe(_ mode: NSDictionary?) -> String {
  guard let mode else { return "unknown" }
  let encoding = int(mode, "PixelEncoding") == rgbEncoding ? "RGB" : "YCbCr"
  let range = int(mode, "DynamicRange") == fullRange ? "full" : "limited"
  return "\(encoding) \(range) \(int(mode, "Depth"))-bit"
}

func bestRgb(_ modes: [NSDictionary]) -> NSDictionary? {
  modes
    .filter {
      int($0, "PixelEncoding") == rgbEncoding && int($0, "DynamicRange") == wantedRange &&
        int($0, "EOTF") == sdrEotf && int($0, "IsVirtual") != 1
    }
    .max {
      ($0.colorimetryRank, int($0, "Depth"), int($0, "Score")) < ($1.colorimetryRank, int($1, "Depth"), int($1, "Score"))
    }
}

extension NSDictionary {
  var colorimetryRank: Int { int(self, "Colorimetry") == defaultRgbColorimetry ? 1 : 0 }
}

var iterator: io_iterator_t = 0
IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOMobileFramebuffer"), &iterator)

var found = 0
var failed = false
while case let service = IOIteratorNext(iterator), service != 0 {
  defer { IOObjectRelease(service) }
  guard (IORegistryEntryCreateCFProperty(service, "external" as CFString, nil, 0)?.takeRetainedValue() as? Bool) == true else { continue }
  found += 1

  let attributes = IORegistryEntryCreateCFProperty(service, "DisplayAttributes" as CFString, nil, 0)?.takeRetainedValue() as? NSDictionary
  let name = (attributes?["ProductAttributes"] as? NSDictionary)?["ProductName"] as? String ?? "External display \(found)"

  var fb: UnsafeMutableRawPointer?
  guard fbOpen(service, mach_task_self_, 0, &fb) == 0, let fb else { print("\(name): could not open framebuffer"); failed = true; continue }

  var colorId: Int32 = -1, timingId: Int32 = -1
  var colorModes: Unmanaged<CFArray>?, timingModes: Unmanaged<CFArray>?
  guard getMode(fb, &colorId, &timingId) == 0, getModes(fb, &colorModes, &timingModes) == 0,
        let modes = colorModes?.takeUnretainedValue() as? [NSDictionary] else {
    print("\(name): could not read color modes"); failed = true; continue
  }
  let current = modes.first { int($0, "ID") == Int(colorId) }

  guard let target = bestRgb(modes) else { print("\(name): no RGB \(wantedRange == fullRange ? "full" : "limited") range mode offered"); failed = true; continue }
  let targetId = Int32(int(target, "ID"))
  if targetId == colorId { print("\(name): already \(describe(current))"); continue }

  let result = setMode(fb, targetId, timingId)
  if result == 0 {
    print("\(name): \(describe(current)) → \(describe(target))")
  } else {
    print("\(name): switch failed (\(String(format: "0x%x", result)))"); failed = true
  }
}

if found == 0 { print("No external displays connected"); exit(1) }
exit(failed ? 1 : 0)
SWIFT
)

cache="$HOME/Library/Caches/full-rgb-external-displays"
hash=$(printf '%s' "$src" | shasum | cut -c1-12)
bin="$cache/full-rgb-$hash"

if [ ! -x "$bin" ]; then
  mkdir -p "$cache"
  rm -f "$cache"/full-rgb-*
  printf '%s\n' "$src" > "$cache/main.swift"
  if ! swiftc -O "$cache/main.swift" -o "$bin" 2>"$cache/build.log"; then
    echo "Build failed, see $cache/build.log"
    exit 1
  fi
fi

range=$(printf '%s' "${1:-full}" | tr '[:upper:]' '[:lower:]')
case "$range" in
  full|limited) ;;
  *) echo "Range must be full or limited"; exit 1 ;;
esac

exec "$bin" "$range"
