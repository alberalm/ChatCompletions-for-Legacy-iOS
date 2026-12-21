#!/usr/bin/env bash
set -euo pipefail

# Build script for ChatCompletions for Legacy iOS (32-bit armv7 + armv7s).
# Intended to be run on Linux (e.g., GitHub Actions ubuntu-latest) with Theos
# toolchain + iPhoneOS10.3.sdk + ldid, optionally consuming precompiled
# Interface Builder / Asset Catalog outputs produced on macOS.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
THEOS_DIR="${THEOS:-$HOME/theos}"
SDK_PATH="${SDK_PATH:-$THEOS_DIR/sdks/iPhoneOS10.3.sdk}"
TOOLCHAIN_BIN="${TOOLCHAIN_BIN:-$THEOS_DIR/toolchain/linux/iphone/bin}"
LDID_BIN="${LDID_BIN:-}"
if [ -z "$LDID_BIN" ]; then
  if [ -x "$THEOS_DIR/bin/ldid" ]; then
    LDID_BIN="$THEOS_DIR/bin/ldid"
  elif [ -x "$TOOLCHAIN_BIN/ldid" ]; then
    LDID_BIN="$TOOLCHAIN_BIN/ldid"
  else
    LDID_BIN="$(command -v ldid)"
  fi
fi

MIN_IOS="${MIN_IOS:-9.0}"
ARCHS="${ARCHS:-armv7 armv7s}"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/build}"
IB_OUTPUT_DIR="${IB_OUTPUT_DIR:-}"
PATCH_SDK_IN_PLACE="${PATCH_SDK_IN_PLACE:-0}"
PRODUCT_NAME="ChatGPT"
IPA_FILENAME="ChatCompletions.ipa"

CLANG="$TOOLCHAIN_BIN/clang"
LIPO="$TOOLCHAIN_BIN/lipo"

echo "=== Build configuration ==="
echo "REPO_ROOT:     $REPO_ROOT"
echo "SDK_PATH:      $SDK_PATH"
echo "TOOLCHAIN_BIN: $TOOLCHAIN_BIN"
echo "LDID_BIN:      $LDID_BIN"
echo "MIN_IOS:       $MIN_IOS"
echo "ARCHS:         $ARCHS"
echo "OUT_DIR:       $OUT_DIR"
echo "IB_OUTPUT_DIR: ${IB_OUTPUT_DIR:-<none>}"

if [ ! -x "$CLANG" ]; then
  echo "ERROR: clang not found at $CLANG" >&2
  exit 1
fi
if [ ! -d "$SDK_PATH" ]; then
  echo "ERROR: SDK not found at $SDK_PATH" >&2
  exit 1
fi
if [ ! -x "$LDID_BIN" ]; then
  echo "ERROR: ldid not found at $LDID_BIN" >&2
  exit 1
fi

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR/obj" "$OUT_DIR/bin" "$OUT_DIR/Payload/$PRODUCT_NAME.app"

patch_tbd_symbols() {
  local sdk_dir="$1"
  python3 - "$sdk_dir" <<'PY'
import os, sys

sdk = sys.argv[1]

def ensure_arm32_symbols(tbd_path, needed):
    with open(tbd_path, "r") as f:
        text = f.read()
    # Find symbols already listed in any armv7/armv7s block
    missing = [s for s in needed if f" {s}," not in text and f" {s} ]" not in text and f" {s}\n" not in text]
    if not missing:
        print(f"TBD OK (no patch needed): {os.path.basename(tbd_path)}")
        return
    block = (
        "exports:\n"
        "  - archs: [ armv7, armv7s ]\n"
        f"    symbols: [ {', '.join(missing)} ]\n"
    )
    if "exports:\n" not in text:
        raise RuntimeError(f"Could not find 'exports:' in {tbd_path}")
    text = text.replace("exports:\n", block, 1)
    with open(tbd_path, "w") as f:
        f.write(text)
    print(f"TBD patched {os.path.basename(tbd_path)} with: {', '.join(missing)}")

ensure_arm32_symbols(
    os.path.join(sdk, "usr/lib/system/libsystem_platform.tbd"),
    ["_memset", "_memchr", "_memcmp", "_memcpy", "_memmove", "_strchr", "_strcmp", "_strncmp"],
)
ensure_arm32_symbols(
    os.path.join(sdk, "usr/lib/libc++abi.tbd"),
    ["___cxa_guard_acquire", "___cxa_guard_release"],
)
PY
}

ACTIVE_SDK="$SDK_PATH"
if [ "$PATCH_SDK_IN_PLACE" = "1" ]; then
  patch_tbd_symbols "$ACTIVE_SDK"
else
  # Work on a copy inside OUT_DIR so the user's installed SDK stays untouched
  ACTIVE_SDK="$OUT_DIR/sdk_copy"
  cp -a "$SDK_PATH" "$ACTIVE_SDK"
  patch_tbd_symbols "$ACTIVE_SDK"
fi

INCLUDES=(
  "-I$REPO_ROOT/ChatGPT/Libraries/SSL/curl"
  "-I$REPO_ROOT/ChatGPT/Classes/API"
  "-I$REPO_ROOT/ChatGPT/Classes/Cells"
  "-I$REPO_ROOT/ChatGPT/Classes/Delegate"
  "-I$REPO_ROOT/ChatGPT/Classes/View Controllers/Chat View"
  "-I$REPO_ROOT/ChatGPT/Classes/View Controllers/Image View Controller"
  "-I$REPO_ROOT/ChatGPT/Classes/View Controllers/Settings"
  "-I$REPO_ROOT/ChatGPT/Classes/View Controllers/Sidebar"
  "-I$REPO_ROOT/ChatGPT/Classes/View Controllers/Welcome View"
  "-I$REPO_ROOT/ChatGPT/Libraries/Base64"
  "-I$REPO_ROOT/ChatGPT/Libraries/APLSlideMenu"
  "-I$REPO_ROOT/ChatGPT/Libraries/SVProgressHUD"
  "-I$REPO_ROOT/ChatGPT/Libraries/TRMalleableFrameView"
  "-I$REPO_ROOT/ChatGPT/Libraries/TSMarkdownParser"
  "-I$REPO_ROOT/ChatGPT/Libraries/NSURLConnection-Curl"
)

# Exact source list from ChatGPT.xcodeproj/project.pbxproj
SRCS=(
  "ChatGPT/Classes/Cells/CGImageAttachment.m"
  "ChatGPT/Classes/Cells/CGAuthorTableCell.m"
  "ChatGPT/Classes/Cells/CGChatTableCell.m"
  "ChatGPT/Classes/View Controllers/Chat View/CGChatViewController.m"
  "ChatGPT/Libraries/APLSlideMenu/APLSlideMenuSegue.m"
  "ChatGPT/Classes/View Controllers/Sidebar/CGSidebarController.m"
  "ChatGPT/Classes/API/CGAPIHelper.m"
  "ChatGPT/Classes/API/CGMessage.m"
  "ChatGPT/Classes/API/CGConversation.m"
  "ChatGPT/Libraries/TRMalleableFrameView/TRMalleableFrameView.m"
  "ChatGPT/Libraries/APLSlideMenu/APLSlideMenuViewController.m"
  "ChatGPT/Classes/View Controllers/Welcome View/CGWelcomeController.m"
  "ChatGPT/Classes/Cells/CGAImageAttachment.m"
  "ChatGPT/Libraries/Base64/Base64.m"
  "ChatGPT/Classes/API/CGAPICommunicator.m"
  "ChatGPT/Classes/Cells/CGConversationElementCell.m"
  "ChatGPT/Libraries/SVProgressHUD/SVProgressHUD.m"
  "ChatGPT/Classes/Delegate/CGAppDelegate.m"
  "ChatGPT/Classes/View Controllers/Image View Controller/CGImageViewController.m"
  "ChatGPT/Classes/Delegate/main.m"
  "ChatGPT/Libraries/TSMarkdownParser/TSMarkdownParser.m"
  "ChatGPT/Classes/View Controllers/Settings/CGSettingsViewController.m"
  "ChatGPT/Classes/View Controllers/Settings/CGModelListViewController.m"
)

SLICE_BINS=()
for arch in $ARCHS; do
  echo "=== Compiling for $arch (min iOS $MIN_IOS) ==="
  mkdir -p "$OUT_DIR/obj/$arch"
  OBJS=()
  for rel in "${SRCS[@]}"; do
    src="$REPO_ROOT/$rel"
    obj="$OUT_DIR/obj/$arch/$(basename "$rel").o"
    "$CLANG" \
      -target "${arch}-apple-ios${MIN_IOS}" \
      -isysroot "$ACTIVE_SDK" \
      -fobjc-arc \
      -std=gnu99 \
      -O2 \
      -marm \
      -include "$REPO_ROOT/ChatGPT/SupportingFiles/ChatGPT-Prefix.pch" \
      "${INCLUDES[@]}" \
      -c "$src" \
      -o "$obj"
    OBJS+=("$obj")
  done

  slice="$OUT_DIR/bin/${PRODUCT_NAME}_${arch}"
  echo "=== Linking $arch (using native iOS Foundation/CFNetwork TLS) ==="
  "$CLANG" \
    -target "${arch}-apple-ios${MIN_IOS}" \
    -isysroot "$ACTIVE_SDK" \
    -fobjc-arc \
    -framework Foundation \
    -framework UIKit \
    -framework CoreGraphics \
    -framework QuartzCore \
    -framework CFNetwork \
    -lc++abi \
    "${OBJS[@]}" \
    -o "$slice" 2>&1 | grep -v "built for iOS Simulator" || true
  if [ ! -f "$slice" ]; then
    echo "ERROR: Linking failed for $arch" >&2
    exit 1
  fi
  SLICE_BINS+=("$slice")
done

APP_DIR="$OUT_DIR/Payload/$PRODUCT_NAME.app"
APP_BIN="$APP_DIR/$PRODUCT_NAME"

if [ "${#SLICE_BINS[@]}" -eq 1 ]; then
  cp "${SLICE_BINS[0]}" "$APP_BIN"
else
  echo "=== Creating fat binary ($ARCHS) ==="
  "$LIPO" -create "${SLICE_BINS[@]}" -output "$APP_BIN"
fi
chmod 755 "$APP_BIN"

echo "=== Copying app resources ==="
# Copy all PNG images flattened into app bundle root (matching Xcode Copy Bundle Resources)
find "$REPO_ROOT/ChatGPT/Assets/Images" -type f -name '*.png' -exec cp {} "$APP_DIR/" \;

# Copy bundles & localization strings
cp -R "$REPO_ROOT/ChatGPT/Assets/Bundles/Settings.bundle" "$APP_DIR/"
cp -R "$REPO_ROOT/ChatGPT/Libraries/SVProgressHUD/SVProgressHUD.bundle" "$APP_DIR/"
mkdir -p "$APP_DIR/en.lproj"
cp "$REPO_ROOT/ChatGPT/en.lproj/InfoPlist.strings" "$APP_DIR/en.lproj/"

# Strip any stray .DS_Store files copied from bundles
find "$APP_DIR" -name '.DS_Store' -delete

PARTIAL_PLIST=""
if [ -n "$IB_OUTPUT_DIR" ]; then
  echo "=== Copying compiled Interface Builder & Asset Catalog outputs ==="
  if [ ! -d "$IB_OUTPUT_DIR" ]; then
    echo "ERROR: IB_OUTPUT_DIR does not exist: $IB_OUTPUT_DIR" >&2
    exit 1
  fi
  cp -R "$IB_OUTPUT_DIR"/. "$APP_DIR/"
  if [ -f "$APP_DIR/assetcatalog_generated_info.plist" ]; then
    PARTIAL_PLIST="$OUT_DIR/assetcatalog_generated_info.plist"
    mv "$APP_DIR/assetcatalog_generated_info.plist" "$PARTIAL_PLIST"
  fi
else
  echo "WARNING: IB_OUTPUT_DIR not set; app bundle will be missing compiled .storyboardc/.nib/Assets.car" >&2
fi

echo "=== Generating Info.plist ==="
python3 - "$REPO_ROOT/ChatGPT/SupportingFiles/ChatGPT-Info.plist" "$APP_DIR/Info.plist" "$PRODUCT_NAME" "$MIN_IOS" "$PARTIAL_PLIST" <<'PY'
import os, plistlib, sys

src_plist, dst_plist, product_name, min_ios, partial_plist = sys.argv[1:6]

with open(src_plist, "rb") as f:
    raw = f.read().decode("utf-8")

raw = (
    raw.replace("${PRODUCT_NAME:rfc1034identifier}", product_name)
       .replace("${PRODUCT_NAME}", product_name)
       .replace("${EXECUTABLE_NAME}", product_name)
)
info = plistlib.loads(raw.encode("utf-8"))

# Ensure Xcode-synthesized metadata is present for iOS 10.3 & Universal iPad UI
info["UIDeviceFamily"] = [1, 2]
info["CFBundleSupportedPlatforms"] = ["iPhoneOS"]
info["MinimumOSVersion"] = min_ios
info["DTPlatformName"] = "iphoneos"
info["DTPlatformVersion"] = "10.3"
info["DTSDKName"] = "iphoneos10.3"
# Allow HTTP connections to self-hosted OpenWebUI servers on iOS 9+/10.3
info.setdefault("NSAppTransportSecurity", {})["NSAllowsArbitraryLoads"] = True

if partial_plist and os.path.isfile(partial_plist):
    with open(partial_plist, "rb") as f:
        extra = plistlib.load(f)
    info.update(extra)
    print(f"Merged asset catalog keys: {sorted(extra.keys())}")

with open(dst_plist, "wb") as f:
    plistlib.dump(info, f, fmt=plistlib.FMT_XML)
PY

echo "=== Fake-signing binary with ldid ==="
"$LDID_BIN" -S "$APP_BIN"

echo "=== Binary architectures ==="
"$LIPO" -info "$APP_BIN"

if [ -n "$IB_OUTPUT_DIR" ]; then
  echo "=== Packaging IPA ==="
  (cd "$OUT_DIR" && zip -qry "$IPA_FILENAME" Payload)
  echo "IPA created: $OUT_DIR/$IPA_FILENAME"
  ls -lh "$OUT_DIR/$IPA_FILENAME"
fi

echo "=== Done ==="
