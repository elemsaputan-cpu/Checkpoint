#!/usr/bin/env python3
"""Lets the exported APK see the phone's speech engine (needed on Android 11 and newer).

Godot's prebuilt template has no <queries> entry for text-to-speech, and a non-Gradle export cannot
add one. This adds it to the compiled AndroidManifest.xml, then re-aligns and re-signs the APK.

    add_tts_query.py app.apk build_tools_dir

The signing key is read from the same GODOT_ANDROID_KEYSTORE_RELEASE_* variables as the export.
"""
import os
import struct
import subprocess
import sys
import zipfile

ACTION = "android.intent.action.TTS_SERVICE"
ANDROID_NS = "http://schemas.android.com/apk/res/android"
STRING_POOL, START, END, XML = 0x0001, 0x0102, 0x0103, 0x0003
UTF8_FLAG = 0x100


def read_pool(chunk):
    count, styles, flags, start, _ = struct.unpack_from("<IIIII", chunk, 8)
    assert styles == 0, "styled strings are not expected in a manifest"
    offsets = struct.unpack_from("<%dI" % count, chunk, 28)
    strings = []
    for off in offsets:
        p = start + off
        if flags & UTF8_FLAG:
            p += 2 if chunk[p] & 0x80 else 1            # length in characters
            n = chunk[p]
            p += 1
            if n & 0x80:
                n = (n & 0x7F) << 8 | chunk[p]
                p += 1
            strings.append(chunk[p:p + n].decode("utf-8"))
        else:
            n = struct.unpack_from("<H", chunk, p)[0]
            p += 2
            if n & 0x8000:
                n = (n & 0x7FFF) << 16 | struct.unpack_from("<H", chunk, p)[0]
                p += 2
            strings.append(chunk[p:p + n * 2].decode("utf-16-le"))
    return strings, flags


def write_pool(strings, flags):
    def length(n, wide):
        if wide:
            return struct.pack("<H", n)
        return bytes([n]) if n < 0x80 else bytes([0x80 | n >> 8, n & 0xFF])

    data, offsets = b"", []
    for s in strings:
        offsets.append(len(data))
        if flags & UTF8_FLAG:
            raw = s.encode("utf-8")
            data += length(len(s), False) + length(len(raw), False) + raw + b"\0"
        else:
            raw = s.encode("utf-16-le")
            data += length(len(raw) // 2, True) + raw + b"\0\0"
    data += b"\0" * (-len(data) % 4)
    start = 28 + 4 * len(strings)
    head = struct.pack("<HHIIIIII", STRING_POOL, 28, start + len(data), len(strings), 0, flags, start, 0)
    return head + struct.pack("<%dI" % len(offsets), *offsets) + data


def patch(manifest):
    kind, header, total = struct.unpack_from("<HHI", manifest, 0)
    assert kind == XML and total == len(manifest), "not a compiled manifest"
    chunks, p = [], header
    while p < total:
        size = struct.unpack_from("<I", manifest, p + 4)[0]
        chunks.append(manifest[p:p + size])
        p += size
    strings, flags = read_pool(chunks[0])
    if ACTION in strings:
        return manifest

    def index(s):
        if s not in strings:
            strings.append(s)
        return strings.index(s)

    queries, intent, action = index("queries"), index("intent"), index("action")
    name, ns, value = strings.index("name"), index(ANDROID_NS), index(ACTION)
    none = 0xFFFFFFFF

    def start(tag, attrs=()):
        body = struct.pack("<IIIIHHHHHH", 0, none, none, tag, 20, 20, len(attrs), 0, 0, 0)
        for a in attrs:
            body += struct.pack("<IIIHBBI", ns, a[0], a[1], 8, 0, 3, a[1])
        return struct.pack("<HHI", START, 16, 8 + len(body)) + body

    def end(tag):
        return struct.pack("<HHIIIII", END, 16, 24, 0, none, none, tag)

    block = [start(queries), start(intent), start(action, [(name, value)]), end(action), end(intent), end(queries)]
    app = strings.index("application")
    at = next(i for i, c in enumerate(chunks)
              if struct.unpack_from("<H", c)[0] == START and struct.unpack_from("<I", c, 20)[0] == app)
    chunks[at:at] = block
    chunks[0] = write_pool(strings, flags)
    body = b"".join(chunks)
    return struct.pack("<HHI", XML, header, header + len(body)) + body


def main():
    apk, tools = sys.argv[1], sys.argv[2]
    unsigned, aligned = apk + ".patched", apk + ".aligned"
    with zipfile.ZipFile(apk) as src, zipfile.ZipFile(unsigned, "w") as out:
        for info in src.infolist():
            if info.filename.startswith("META-INF/") and info.filename.endswith((".SF", ".RSA", ".MF")):
                continue
            data = src.read(info)
            if info.filename == "AndroidManifest.xml":
                data = patch(data)
            out.writestr(info, data, compress_type=info.compress_type)
    subprocess.run([os.path.join(tools, "zipalign"), "-f", "4", unsigned, aligned], check=True)
    env = os.environ
    subprocess.run([os.path.join(tools, "apksigner"), "sign",
                    "--ks", env["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"],
                    "--ks-key-alias", env["GODOT_ANDROID_KEYSTORE_RELEASE_USER"],
                    "--ks-pass", "env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD",
                    "--out", apk, aligned], check=True)
    os.remove(unsigned)
    os.remove(aligned)
    if os.path.exists(apk + ".idsig"):
        os.remove(apk + ".idsig")
    print("Text-to-speech query added to", os.path.basename(apk))


if __name__ == "__main__":
    main()
