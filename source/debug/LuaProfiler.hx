package debug;

class LuaProfiler
{
	static var sums:Map<String, Float> = new Map();
	static var counts:Map<String, Int> = new Map();
	static var windowStart:Float = 0;
	static var cached:String = '';
	static var frames:Int = 0;

	public static function tickFrame():Void
	{
		frames++;
	}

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

		final cbRows:Array<{key:String, ms:Float, calls:Float}> = [];
		final cbSum:Map<String, Float> = llua.Lua.Lua_helper.cbSum;
		final cbCount:Map<String, Int> = llua.Lua.Lua_helper.cbCount;
		final f:Float = frames > 0 ? frames : 1;
		for (key in cbSum.keys())
			cbRows.push({key: key, ms: cbSum.get(key) / f, calls: cbCount.get(key) / f});
		cbRows.sort((a, b) -> a.ms < b.ms ? 1 : (a.ms > b.ms ? -1 : 0));
		for (i in 0...(cbRows.length < 4 ? cbRows.length : 4))
			lines.push('cb ' + Std.string(Math.round(cbRows[i].ms * 100) / 100) + ' ms  ' + cbRows[i].key + ' x' + Std.string(Math.round(cbRows[i].calls * 10) / 10));

		cbSum.clear();
		cbCount.clear();
		frames = 0;
		sums.clear();
		counts.clear();
		cached = lines.join('\n');
		return cached;
	}
}
