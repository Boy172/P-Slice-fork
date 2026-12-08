package mikolka.vslice.freeplay;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;

enum DotType
{
	NORMAL;
	ERECT;
	INACTIVE;
}

enum DotState
{
	DESELECTING;
	DESELECTED;
	SELECTED;
}

class DifficultyDot extends FlxSpriteGroup
{
	public var difficultyId:String;

	public var type:DotType = NORMAL;
	public var state:DotState = DESELECTED;

	var normalColors:Array<FlxColor> = [0xFF484848, 0xFFFAFAFA, 0xFF919191, 0xFFC9C9C9];
	var nightColors:Array<FlxColor> = [0xFF34296A, 0xFFC28AFF, 0xFF8A58D0, 0xFFFFB1DC];

	public var dot:FlxSprite;

	var shown:Bool = false;
	var colorTween:FlxTween;
	var fadeTween:FlxTween;

	public function new(id:String, num:Int)
	{
		super(0, 0);

		difficultyId = id;

		dot = new FlxSprite().loadGraphic(Paths.image('freeplay/seperator'));
		dot.alpha = 0;
		add(dot);
	}

	public function updateState(_type:DotType, _state:DotState):Void
	{
		type = _type;
		state = _state;

		if (colorTween != null)
			colorTween.cancel();
		if (fadeTween != null)
			fadeTween.cancel();

		dot.x = x;
		dot.y = y;

		var palette:Array<FlxColor> = type == ERECT ? nightColors : normalColors;

		switch (type)
		{
			case INACTIVE:
				color = 0xFF121212;
				dot.alpha = shown ? 0.33 : 0;
			default:
				dot.alpha = shown ? 1 : 0;
				switch (state)
				{
					case SELECTED:
						color = palette[1];
					case DESELECTING:
						colorTween = FlxTween.color(this, 0.5, palette[1], palette[0], {ease: FlxEase.quartOut});
					case DESELECTED:
						color = palette[0];
				}
		}
	}

	public function fadeIn():Void
	{
		shown = true;
		dot.alpha = 0;
		dot.visible = true;

		if (fadeTween != null)
			fadeTween.cancel();

		fadeTween = FlxTween.tween(dot, {alpha: type == INACTIVE ? 0.33 : 1}, 0.5, {ease: FlxEase.quartOut});
	}

	public function fadeOut():Void
	{
		shown = false;
		if (fadeTween != null)
			fadeTween.cancel();

		fadeTween = FlxTween.tween(dot, {alpha: 0}, 0.25, {ease: FlxEase.quartOut});
	}
}
