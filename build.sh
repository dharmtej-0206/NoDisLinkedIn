#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
IPA_IN="$ROOT_DIR/com.linkedin.LinkedIn-9.1.594-Decrypted.ipa"
IPA_OUT="$ROOT_DIR/NoDisLinkedIn_9.1.594.ipa"

# Locate Theos (uses existing THEOS env or fallback paths)
if [ -z "$THEOS" ]; then
  for candidate in "$HOME/theos" "$HOME/.gemini/tasks/c_155a73a1dbd72eaf/workspace/theos"; do
    if [ -d "$candidate" ]; then
      export THEOS="$candidate"
      break
    fi
  done
fi
if [ -z "$THEOS" ] || [ ! -d "$THEOS" ]; then
  echo "Error: THEOS not found. Export THEOS=/path/to/theos and re-run."
  exit 1
fi

echo "==> Compiling NoDisLinkedIn.dylib using THEOS=$THEOS"
cd "$SCRIPT_DIR"
make clean || true
make ARCHS=arm64 TARGET=iphone:clang:16.2:15.0 TARGET_CODESIGN=codesign TARGET_CODESIGN_FLAGS="-f -s -" FINALPACKAGE=1

DYLIB="$SCRIPT_DIR/.theos/obj/NoDisLinkedIn.dylib"
if [ ! -f "$DYLIB" ]; then
  DYLIB="$SCRIPT_DIR/.theos/obj/debug/NoDisLinkedIn.dylib"
fi
ls -lh "$DYLIB"

WORK="/tmp/linkedin_repack_$$"
rm -rf "$WORK"
mkdir -p "$WORK"
echo "==> Unpacking $IPA_IN"
unzip -q "$IPA_IN" -d "$WORK"

APP=$(find "$WORK/Payload" -maxdepth 1 -name "*.app" | head -n 1)
EXEC_NAME=$(plutil -extract CFBundleExecutable raw "$APP/Info.plist")
EXEC_PATH="$APP/$EXEC_NAME"

rm -rf "$APP/PlugIns" "$APP/Watch"
mkdir -p "$APP/Frameworks"

cp "$DYLIB" "$APP/Frameworks/NoDisLinkedIn.dylib"
install_name_tool -id "@rpath/NoDisLinkedIn.dylib" "$APP/Frameworks/NoDisLinkedIn.dylib"
codesign -f -s - "$APP/Frameworks/NoDisLinkedIn.dylib"

echo "==> Injecting @rpath/NoDisLinkedIn.dylib into $EXEC_NAME"
python3 - "$EXEC_PATH" "@rpath/NoDisLinkedIn.dylib" <<'PY'
import struct, sys

path, dylib = sys.argv[1], sys.argv[2]
with open(path, 'rb') as f:
    data = bytearray(f.read())

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from('<IIIIIIII', data, 0)
assert magic == 0xFEEDFACF, f"Unexpected magic: {hex(magic)}"

LC_LOAD_DYLIB = 0xC
dylib_bytes = dylib.encode('utf-8') + b'\x00'
cmdsize = 24 + len(dylib_bytes)
if cmdsize % 8 != 0:
    cmdsize += 8 - (cmdsize % 8)

cmd = struct.pack('<IIIIII', LC_LOAD_DYLIB, cmdsize, 24, 2, 0x00010000, 0x00010000) + dylib_bytes
cmd += b'\x00' * (cmdsize - len(cmd))

insert_offset = 32 + sizeofcmds
assert all(b == 0 for b in data[insert_offset:insert_offset + cmdsize]), "Not enough zero padding in Mach-O header"
data[insert_offset:insert_offset + cmdsize] = cmd
struct.pack_into('<II', data, 16, ncmds + 1, sizeofcmds + cmdsize)

with open(path, 'wb') as f:
    f.write(data)
print("Injected", dylib, "into", path)
PY

codesign -f -s - "$EXEC_PATH"

# Patch VoyagerLibs.framework at 0x4621ac (cbz w0, 0x4622b4 -> nop) so LinkedIn always
# takes its built-in voy.sharedWebCredentialsSignInDisabled path instead of calling
# SecRequestSharedWebCredential (which crashes on wildcard associated-domains="*").
VL_BIN="$APP/Frameworks/VoyagerLibs.framework/VoyagerLibs"
if [ -f "$VL_BIN" ]; then
  python3 - "$VL_BIN" <<'PY'
import struct, sys
p = sys.argv[1]
with open(p, 'r+b') as f:
    f.seek(0x4621ac)
    insn = struct.unpack('<I', f.read(4))[0]
    assert insn == 0x34000840, f"Unexpected insn at 0x4621ac: {hex(insn)}"
    f.seek(0x4621ac)
    f.write(struct.pack('<I', 0xd503201f)) # nop
print("Patched VoyagerLibs 0x4621ac (cbz -> nop) to bypass SecRequestSharedWebCredential")
PY
  codesign -f -s - "$VL_BIN"
fi

echo "==> Repacking $IPA_OUT"
rm -f "$IPA_OUT"
(cd "$WORK" && zip -qr "$IPA_OUT" Payload)
rm -rf "$WORK"

if command -v ipapatch >/dev/null 2>&1; then
  echo "==> Patching with ipapatch for sideloading compatibility"
  ipapatch --input "$IPA_OUT" --inplace --noconfirm
fi

ls -lh "$IPA_OUT"
echo "Done! Install $IPA_OUT with FlareStore."
