package backend;

import flixel.FlxG;
import flixel.FlxState;
import openfl.Lib;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;

class StateTrace
{
	static var field:TextField;
	static var lines:Array<String> = [];
	static var lastEvent:Float = 0;
	static var startTime:Float = 0;
	static var ready:Bool = false;

	public static function init():Void
	{
		if (ready)
			return;
		ready = true;
		startTime = haxe.Timer.stamp();
		FlxG.signals.preStateSwitch.add(function() log('preStateSwitch'));
		FlxG.signals.postStateSwitch.add(function() log('postStateSwitch ' + stateName(FlxG.state) + ' cams=' + FlxG.cameras.list.length));
		FlxG.signals.postUpdate.add(refresh);
	}

	public static function stateName(state:FlxState):String
	{
		if (state == null)
			return 'null';
		return Type.getClassName(Type.getClass(state));
	}

	public static function log(message:String):Void
	{
		var stamp:Float = Math.round((haxe.Timer.stamp() - startTime) * 100) / 100;
		var first:Bool = true;
		for (part in message.split('\n'))
		{
			if (part.length == 0)
				continue;
			lines.push(first ? (stamp + ' ' + part) : ('    ' + part));
			first = false;
		}
		while (lines.length > 26)
			lines.shift();
		lastEvent = haxe.Timer.stamp();
		trace(message);
		show();
	}

	static function show():Void
	{
		var stage = Lib.current.stage;
		if (stage == null)
			return;

		if (field == null)
		{
			field = new TextField();
			field.defaultTextFormat = new TextFormat('_sans', 13, 0xFFFFFFFF);
			field.background = true;
			field.backgroundColor = 0xCC000000;
			field.multiline = true;
			field.wordWrap = true;
			field.selectable = false;
			field.mouseEnabled = false;
			field.autoSize = TextFieldAutoSize.LEFT;
			field.x = 0;
			field.y = 0;
		}

		field.width = stage.stageWidth * 0.8;
		field.text = lines.join('\n');
		field.visible = true;
		stage.addChild(field);
	}

	static function refresh():Void
	{
		if (field != null && field.visible && haxe.Timer.stamp() - lastEvent > 15)
			field.visible = false;
	}
}
