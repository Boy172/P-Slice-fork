import os
import subprocess
import sys


def locate():
    if len(sys.argv) > 1:
        return sys.argv[1]
    out = subprocess.run(["haxelib", "libpath", "linc_luajit"], capture_output=True, text=True).stdout.strip().splitlines()
    for line in reversed(out):
        line = line.strip()
        if line and os.path.isdir(line):
            return line
    sys.exit("linc_luajit no encontrado")


OLD = """	public static inline function callback_handler(l:State, fname:String):Int {
		try{
"""

NEW = """	public static var cbSum:Map<String, Float> = new Map();
	public static var cbCount:Map<String, Int> = new Map();

	public static function callback_handler(l:State, fname:String):Int {
		var t:Float = haxe.Timer.stamp();
		var r:Int = callback_inner(l, fname);
		var dt:Float = (haxe.Timer.stamp() - t) * 1000;
		cbSum.set(fname, (cbSum.exists(fname) ? cbSum.get(fname) : 0) + dt);
		cbCount.set(fname, (cbCount.exists(fname) ? cbCount.get(fname) : 0) + 1);
		return r;
	}

	static function callback_inner(l:State, fname:String):Int {
		try{
"""

root = locate()
path = os.path.join(root, "llua", "Lua.hx")
with open(path, "r", encoding="utf-8", newline="") as f:
    text = f.read()
crlf = "\r\n" in text
if crlf:
    text = text.replace("\r\n", "\n")
if "callback_inner" in text:
    print("ya aplicado: Lua.hx")
    sys.exit(0)
if text.count(OLD) != 1:
    sys.exit("parche fallido en " + path)
text = text.replace(OLD, NEW)
if crlf:
    text = text.replace("\n", "\r\n")
with open(path, "w", encoding="utf-8", newline="") as f:
    f.write(text)
print("parcheado: Lua.hx")
