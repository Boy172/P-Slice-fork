package backend;

import haxe.Json;

typedef NMVAnim =
{
	var anim:String;
	var xmlName:String;
	var offsetX:Float;
	var offsetY:Float;
	var looping:Bool;
	var fps:Int;
}

class NMVNoteSkin
{
	public static var player:NMVNoteSkin = null;
	public static var opponent:NMVNoteSkin = null;

	static final cache:Map<String, NMVNoteSkin> = new Map();
	static final colorNames:Array<String> = ['purple', 'blue', 'green', 'red'];
	static final dirNames:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];

	public var name:String;
	public var noteTexture:String = 'noteSkins/NOTE_assets';
	public var splashTexture:String = null;
	public var antialiasing:Bool = true;
	public var splashesEnabled:Bool = true;
	public var receptorScale:Float = 0.7;
	public var noteScale:Float = 0.7;
	public var inGameColoring:Bool = true;
	public var colors:Array<Array<FlxColor>> = null;
	public var noteAnims:Array<Map<String, NMVAnim>> = [];
	public var receptorAnims:Array<Map<String, NMVAnim>> = [];

	public static function exists(name:String):Bool
	{
		return pathOf(name) != null;
	}

	static function pathOf(name:String):String
	{
		var first:String = Paths.json('noteskins/$name');
		if (NativeFileSystem.exists(first)) return first;
		var second:String = Paths.getPath('noteskins/$name.json', TEXT, null, true);
		if (NativeFileSystem.exists(second)) return second;
		return null;
	}

	public static function get(name:String):NMVNoteSkin
	{
		if (name == null || name.length < 1 || name == 'default') return null;
		if (cache.exists(name)) return cache.get(name);

		var path:String = pathOf(name);
		if (path == null)
		{
			trace('NMV noteskin "$name" no encontrado');
			cache.set(name, null);
			return null;
		}

		var skin:NMVNoteSkin = null;
		try
		{
			skin = new NMVNoteSkin(name, Json.parse(NativeFileSystem.getContent(path)));
		}
		catch (e:Dynamic)
		{
			trace('NMV noteskin "$name" invalido: $e');
		}
		cache.set(name, skin);
		return skin;
	}

	public static function setup(skins:Array<String>):Void
	{
		player = null;
		opponent = null;
		if (skins == null) return;
		if (skins.length > 0) player = get(skins[0]);
		if (skins.length > 1) opponent = get(skins[1]);
	}

	public static function clear():Void
	{
		player = null;
		opponent = null;
		cache.clear();
	}

	public static inline function forSide(isPlayer:Bool):NMVNoteSkin
	{
		return isPlayer ? player : opponent;
	}

	public function new(name:String, data:Dynamic)
	{
		this.name = name;

		var tex:Dynamic = Reflect.field(data, 'noteTexture');
		if (tex != null) noteTexture = Std.string(tex);

		var splash:Dynamic = Reflect.field(data, 'splashTexture');
		if (splash != null) splashTexture = Std.string(splash);

		var aa:Dynamic = Reflect.field(data, 'antialiasing');
		if (aa != null) antialiasing = aa == true;

		var splashes:Dynamic = Reflect.field(data, 'splashesEnabled');
		if (splashes != null) splashesEnabled = splashes == true;

		var rs:Dynamic = Reflect.field(data, 'receptorScale');
		if (rs != null) receptorScale = rs;

		var ns:Dynamic = Reflect.field(data, 'noteScale');
		if (ns != null) noteScale = ns;

		var coloring:Dynamic = Reflect.field(data, 'inGameColoring');
		if (coloring != null) inGameColoring = coloring == true;

		var rgb:Dynamic = Reflect.field(data, 'arrowRGB');
		if (rgb != null && Std.isOfType(rgb, Array))
		{
			colors = [];
			for (entry in (rgb : Array<Dynamic>))
			{
				colors.push([toColor(Reflect.field(entry, 'r'), 0xFFFF0000), toColor(Reflect.field(entry, 'g'), 0xFF00FF00), toColor(Reflect.field(entry, 'b'), 0xFF0000FF)]);
			}
		}

		noteAnims = parseAnimations(Reflect.field(data, 'noteAnimations'), defaultNoteAnims());
		receptorAnims = parseAnimations(Reflect.field(data, 'receptorAnimations'), defaultReceptorAnims());
	}

	public function noteColors(noteData:Int):Array<FlxColor>
	{
		if (colors == null || noteData < 0 || noteData >= colors.length) return null;
		return colors[noteData];
	}

	function toColor(value:Dynamic, fallback:Int):FlxColor
	{
		if (value == null) return fallback;
		if (Std.isOfType(value, String))
		{
			var parsed:Null<FlxColor> = FlxColor.fromString(value);
			return parsed != null ? parsed : fallback;
		}
		return Std.int(value);
	}

	function parseAnimations(raw:Dynamic, fallback:Array<Map<String, NMVAnim>>):Array<Map<String, NMVAnim>>
	{
		if (raw == null || !Std.isOfType(raw, Array)) return fallback;

		var result:Array<Map<String, NMVAnim>> = [];
		var lanes:Array<Dynamic> = raw;
		for (i in 0...lanes.length)
		{
			var map:Map<String, NMVAnim> = new Map();
			var list:Array<Dynamic> = lanes[i];
			for (item in list)
			{
				var anim:String = Reflect.field(item, 'anim');
				var xml:String = Reflect.field(item, 'xmlName');
				if (anim == null || xml == null) continue;

				var offsets:Array<Dynamic> = Reflect.field(item, 'offsets');
				var looping:Dynamic = Reflect.field(item, 'looping');
				var fps:Dynamic = Reflect.field(item, 'fps');
				map.set(anim, {
					anim: anim,
					xmlName: xml,
					offsetX: (offsets != null && offsets.length > 0) ? offsets[0] : 0,
					offsetY: (offsets != null && offsets.length > 1) ? offsets[1] : 0,
					looping: looping == true,
					fps: fps != null ? Std.int(fps) : 24
				});
			}

			var base:Map<String, NMVAnim> = i < fallback.length ? fallback[i] : null;
			if (base != null)
				for (key in base.keys())
					if (!map.exists(key)) map.set(key, base.get(key));

			result.push(map);
		}

		for (i in result.length...fallback.length) result.push(fallback[i]);
		return result;
	}

	static function mk(anim:String, xml:String, looping:Bool):NMVAnim
	{
		return {anim: anim, xmlName: xml, offsetX: 0, offsetY: 0, looping: looping, fps: 24};
	}

	static function defaultNoteAnims():Array<Map<String, NMVAnim>>
	{
		var result:Array<Map<String, NMVAnim>> = [];
		for (c in colorNames)
		{
			var map:Map<String, NMVAnim> = new Map();
			map.set('scroll', mk('scroll', c, true));
			map.set('hold', mk('hold', '$c hold piece', true));
			map.set('holdend', mk('holdend', '$c hold end', true));
			result.push(map);
		}
		return result;
	}

	static function defaultReceptorAnims():Array<Map<String, NMVAnim>>
	{
		var result:Array<Map<String, NMVAnim>> = [];
		for (d in dirNames)
		{
			var map:Map<String, NMVAnim> = new Map();
			map.set('static', mk('static', 'arrow$d', false));
			map.set('pressed', mk('pressed', d.toLowerCase() + ' press', false));
			map.set('confirm', mk('confirm', d.toLowerCase() + ' confirm', false));
			result.push(map);
		}
		return result;
	}
}
