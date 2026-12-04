package mikolka.vslice.components;

import flixel.FlxSprite;

class PreferenceCheckbox extends FlxSprite
{
	public var currentValue(default, set):Bool;

	public function new(x:Float, y:Float, defaultValue:Bool = false)
	{
		super(x, y);

		frames = Paths.getSparrowAtlas('checkboxThingie');
		animation.addByPrefix('static', 'Check Box unselected', 24, false);
		animation.addByPrefix('checked', 'Check Box selecting animation', 24, false);

		antialiasing = ClientPrefs.data.antialiasing;
		setGraphicSize(Std.int(width * 0.7));
		updateHitbox();

		currentValue = defaultValue;
		if (defaultValue && animation.curAnim != null)
			animation.curAnim.finish();
		offset.set(defaultValue ? 17 : 0, defaultValue ? 70 : 0);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (animation.curAnim == null)
			return;

		switch (animation.curAnim.name)
		{
			case 'static':
				offset.set();
			case 'checked':
				offset.set(17, 70);
		}
	}

	function set_currentValue(value:Bool):Bool
	{
		if (animation.curAnim != null && currentValue == value)
			return value;

		if (value)
			animation.play('checked', true);
		else
			animation.play('static');

		return currentValue = value;
	}
}
