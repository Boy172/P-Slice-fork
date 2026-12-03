package mikolka.vslice.ui.menulist;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;

class AtlasMenuItem extends FlxSprite implements IMenuListItem
{
	public var itemName:String = '';
	public var callback:Void->Void;
	public var fireInstantly:Bool = false;
	public var centered:Bool = false;
	public var selected(get, set):Bool;

	var isSelected:Bool = false;

	public function new(name:String, atlas:FlxAtlasFrames, idlePrefix:String, selectedPrefix:String, ?callback:Void->Void)
	{
		super();

		itemName = name;
		this.callback = callback;

		frames = atlas;
		animation.addByPrefix('idle', idlePrefix, 24, true);
		animation.addByPrefix('selected', selectedPrefix, 24, true);
		antialiasing = ClientPrefs.data.antialiasing;
		changeAnim('idle');
	}

	public function changeAnim(name:String):Void
	{
		animation.play(name);
		updateHitbox();

		if (centered)
			offset.set(width * 0.5, height * 0.5);
	}

	override public function overlapsPoint(point:FlxPoint, inScreenSpace:Bool = false, ?camera:FlxCamera):Bool
	{
		var baseX:Float = x;
		var baseY:Float = y;
		x -= offset.x;
		y -= offset.y;
		var result:Bool = super.overlapsPoint(point, inScreenSpace, camera);
		x = baseX;
		y = baseY;
		return result;
	}

	function get_selected():Bool
	{
		return isSelected;
	}

	function set_selected(value:Bool):Bool
	{
		isSelected = value;
		changeAnim(value ? 'selected' : 'idle');
		return value;
	}
}
