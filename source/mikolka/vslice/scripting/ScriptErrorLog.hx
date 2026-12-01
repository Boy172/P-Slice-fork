package mikolka.vslice.scripting;

import openfl.Lib;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFieldAutoSize;

class ScriptErrorLog
{
	public static var counter(default, null):Int = 0;

	static inline var MAX_LINES:Int = 6;
	static inline var MAX_LENGTH:Int = 260;

	static var entries:Array<{kind:String, text:String}> = [];
	static var field:TextField;
	static var hideAt:Float = 0;

	public static function error(message:String):Void
	{
		counter++;
		trace('[menu script] ERROR $message');
		push('ERROR', message, 25000);
	}

	public static function warn(message:String):Void
	{
		trace('[menu script] WARN $message');
		push('WARN', message, 15000);
	}

	public static function info(message:String, ?milliseconds:Int = 2500):Void
	{
		push('INFO', message, milliseconds);
	}

	public static function fromIris(kind:String, message:Dynamic, pos:haxe.PosInfos):Void
	{
		if (pos == null || pos.fileName == null)
			return;

		final file:String = pos.fileName.split('\\').join('/');
		final marker:Int = file.indexOf('scripts/states/');
		if (marker == -1)
			return;

		final text:String = file.substr(marker + 15) + ':' + pos.lineNumber + ' ' + Std.string(message);
		if (kind == 'ERROR')
			error(text);
		else
			warn(text);
	}

	static function push(kind:String, message:String, milliseconds:Int):Void
	{
		if (message.length > MAX_LENGTH)
			message = message.substr(0, MAX_LENGTH) + '...';

		var exists:Bool = false;
		for (entry in entries)
			if (entry.kind == kind && entry.text == message)
				exists = true;

		if (!exists)
		{
			entries.push({kind: kind, text: message});
			while (entries.length > MAX_LINES)
				entries.shift();
		}

		final until:Float = Lib.getTimer() + milliseconds;
		if (until > hideAt)
			hideAt = until;

		render();
	}

	static function escape(text:String):String
	{
		return text.split('&').join('&amp;').split('<').join('&lt;').split('>').join('&gt;');
	}

	static function render():Void
	{
		final stage = Lib.current.stage;
		if (stage == null)
			return;

		if (field == null)
		{
			field = new TextField();
			field.mouseEnabled = false;
			field.selectable = false;
			field.multiline = true;
			field.wordWrap = true;
			field.background = true;
			field.backgroundColor = 0x000000;
			field.autoSize = TextFieldAutoSize.LEFT;
			field.addEventListener(Event.ENTER_FRAME, tick);
		}

		final size:Int = Std.int(Math.max(14, Math.round(stage.stageHeight / 38)));
		field.defaultTextFormat = new TextFormat('_sans', size, 0xFFFFFF);
		field.width = stage.stageWidth * 0.92;
		field.x = stage.stageWidth * 0.04;
		field.y = stage.stageHeight * 0.02;

		var html:String = '';
		for (entry in entries)
		{
			final color:String = switch (entry.kind)
			{
				case 'ERROR': '#FF6666';
				case 'WARN': '#FFDD55';
				default: '#77FF99';
			};
			html += '<font color="$color">' + escape(entry.kind + ' ' + entry.text) + '</font><br/>';
		}
		field.htmlText = html;

		if (field.parent == null)
			stage.addChild(field);
	}

	static function tick(_:Event):Void
	{
		if (field == null || field.parent == null)
			return;

		if (Lib.getTimer() >= hideAt)
		{
			field.parent.removeChild(field);
			entries = [];
		}
		else
			field.parent.setChildIndex(field, field.parent.numChildren - 1);
	}
}
