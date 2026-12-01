import os
import re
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


def read(path):
    with open(path, "r", encoding="utf-8", newline="") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(text)


def patch(path, olds, new, count):
    text = read(path)
    if text.count(new) == count and all(text.count(old) == 0 for old in olds):
        print("ya aplicado: " + os.path.basename(path))
        return
    for old in olds:
        if text.count(old) == count:
            write(path, text.replace(old, new))
            print("parcheado: " + os.path.basename(path))
            return
    sys.exit("parche fallido en " + path)


def patch_workaround(path):
    text = read(path)
    if "wasComplexBlend" in text:
        print("ya aplicado: workaround")
        return

    block = re.compile(
        r"(?P<indent>[ \t]*)if \(!__coherentBlendsSupported\)\r?\n"
        r"[ \t]*\{\r?\n"
        r"(?:[^\n]*\n){1,8}?"
        r"[ \t]*__context3D\.__setGLBlend\(cacheBlendState\);\r?\n"
        r"[ \t]*\}\r?\n"
    )
    found = block.findall(text)
    if len(found) != 1:
        sys.exit("parche fallido en workaround: bloque no encontrado")
    indent = found[0]
    text = block.sub(lambda m: indent + "var wasComplexBlend = __context3D.__usingComplexBlend;\n", text, count=1)

    anchor = re.compile(r"(?P<indent>[ \t]*)if \(__context3D\.__usingComplexBlend\) return;\r?\n")
    anchors = anchor.findall(text)
    if len(anchors) != 1:
        sys.exit("parche fallido en workaround: ancla no encontrada")
    i = anchors[0]
    addition = (
        i + "if (wasComplexBlend && !__coherentBlendsSupported)\n"
        + i + "{\n"
        + i + "\t@:privateAccess\n"
        + i + "\tvar cacheBlendState = __context3D.__contextState.__enableGLBlend;\n"
        + i + "\t__context3D.__setGLBlend(false);\n"
        + i + "\t__context3D.__setGLBlend(cacheBlendState);\n"
        + i + "}\n"
    )
    text = anchor.sub(lambda m: m.group(0) + addition, text, count=1)
    write(path, text)
    print("parcheado: OpenGLRenderer.hx (workaround)")


root = locate()
src = os.path.join(root, "src", "openfl")

patch(
    os.path.join(src, "display3D", "Context3D.hx"),
    ["if (OpenGLRenderer.__coherentBlendsSupported)"],
    "if (OpenGLRenderer.__coherentBlendsSupported && __usingComplexBlend)",
    4,
)

renderer = os.path.join(src, "display", "OpenGLRenderer.hx")

patch(
    renderer,
    [
        "if (__blendMode == value && !__complexBlendsSupported) return;",
        "if (__blendMode == value) return;",
    ],
    "if (__blendMode == value && !(__complexBlendsSupported && __context3D.__usingComplexBlend)) return;",
    1,
)

patch_workaround(renderer)
