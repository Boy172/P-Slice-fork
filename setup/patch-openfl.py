import os
import subprocess
import sys


def locate():
    if len(sys.argv) > 1:
        return sys.argv[1]
    out = subprocess.run(["haxelib", "libpath", "openfl"], capture_output=True, text=True).stdout.strip().splitlines()
    for line in reversed(out):
        line = line.strip()
        if line and os.path.isdir(line):
            return line
    sys.exit("openfl no encontrado")


def patch(path, olds, new, count):
    with open(path, "r", encoding="utf-8", newline="") as f:
        text = f.read()
    if text.count(new) == count and all(text.count(old) == 0 for old in olds):
        print("ya aplicado: " + os.path.basename(path))
        return
    for old in olds:
        if text.count(old) == count:
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write(text.replace(old, new))
            print("parcheado: " + os.path.basename(path))
            return
    sys.exit("parche fallido en " + path)


root = locate()
src = os.path.join(root, "src", "openfl")

patch(
    os.path.join(src, "display3D", "Context3D.hx"),
    ["if (OpenGLRenderer.__coherentBlendsSupported)"],
    "if (OpenGLRenderer.__coherentBlendsSupported && __usingComplexBlend)",
    4,
)

patch(
    os.path.join(src, "display", "OpenGLRenderer.hx"),
    [
        "if (__blendMode == value && !__complexBlendsSupported) return;",
        "if (__blendMode == value) return;",
    ],
    "if (__blendMode == value && !(__complexBlendsSupported && __context3D.__usingComplexBlend)) return;",
    1,
)
