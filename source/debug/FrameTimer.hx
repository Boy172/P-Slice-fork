package debug;

import flixel.FlxG;

class FrameTimer
{
	public static var updateMs(default, null):Float = 0;
	public static var drawMs(default, null):Float = 0;
	public static var scriptMs(default, null):Float = 0;
	public static var baseMs(default, null):Float = 0;

	static var started:Bool = false;
	static var phaseStart:Float = 0;

	public static function init():Void
	{
		if (started)
			return;
		started = true;

		FlxG.signals.preUpdate.add(markStart);
		FlxG.signals.postUpdate.add(markUpdate);
		FlxG.signals.preDraw.add(markStart);
		FlxG.signals.postDraw.add(markDraw);
	}

	static function markStart():Void
	{
		phaseStart = haxe.Timer.stamp();
	}

	static function markUpdate():Void
	{
		final sample:Float = (haxe.Timer.stamp() - phaseStart) * 1000;
		updateMs += (sample - updateMs) * 0.05;
		LuaProfiler.tickFrame();
	}

	static function markDraw():Void
	{
		final sample:Float = (haxe.Timer.stamp() - phaseStart) * 1000;
		drawMs += (sample - drawMs) * 0.05;
	}

	public static function recordPlay(scripts:Float, base:Float):Void
	{
		scriptMs += (scripts * 1000 - scriptMs) * 0.05;
		baseMs += (base * 1000 - baseMs) * 0.05;
	}

	public static function formatPlay():String
	{
		return 'Lua ${Math.round(scriptMs * 10) / 10} Base ${Math.round(baseMs * 10) / 10}';
	}

	public static function format():String
	{
		return 'U ${Math.round(updateMs * 10) / 10} D ${Math.round(drawMs * 10) / 10} ms';
	}
}
