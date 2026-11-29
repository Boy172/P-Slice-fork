package debug;

class LuaProfiler
{
	static var sums:Map<String, Float> = new Map();
	static var counts:Map<String, Int> = new Map();
	static var windowStart:Float = 0;
	static var cached:String = '';

	public static inline function now():Float
	{
		return haxe.Timer.stamp();
	}

	public static function record(key:String, start:Float):Void
	{
		final dt:Float = (haxe.Timer.stamp() - start) * 1000;
		sums.set(key, (sums.exists(key) ? sums.get(key) : 0) + dt);
		counts.set(key, (counts.exists(key) ? counts.get(key) : 0) + 1);
	}

	public static function report():String
	{
		final t:Float = haxe.Timer.stamp();
		if (t - windowStart < 1)
			return cached;

		windowStart = t;
		final rows:Array<{key:String, ms:Float}> = [];
		for (key in sums.keys())
		{
			final c:Int = counts.get(key);
			if (c > 0)
				rows.push({key: key, ms: sums.get(key) / c});
		}
		rows.sort((a, b) -> a.ms < b.ms ? 1 : (a.ms > b.ms ? -1 : 0));

		final lines:Array<String> = [];
		for (i in 0...(rows.length < 4 ? rows.length : 4))
			lines.push(Std.string(Math.round(rows[i].ms * 100) / 100) + ' ms  ' + rows[i].key);

		sums.clear();
		counts.clear();
		cached = lines.join('\n');
		return cached;
	}
}
