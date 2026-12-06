package mikolka.vslice.components;

import flixel.FlxG;
import flixel.FlxSprite;
import mikolka.funkin.custom.mobile.MobileScaleMode;

class PauseButtonSprites
{
	public static inline var BUTTON_SCALE:Float = 0.8;
	public static inline var CIRCLE_SCALE_X:Float = 0.84;
	public static inline var CIRCLE_SCALE_Y:Float = 0.8;
	public static inline var CIRCLE_ALPHA:Float = 0.1;
	public static inline var MARGIN:Float = 35;

	public static function createButton():FlxSprite
	{
		var button:FlxSprite = new FlxSprite();
		button.frames = Paths.getSparrowAtlas('pauseButton');
		button.animation.addByIndices('idle', 'pause', [0], '', 24, false);
		button.animation.addByIndices('hold', 'pause', [5], '', 24, false);
		button.animation.addByIndices('confirm', 'pause', [for (i in 6...33) i], '', 24, false);
		button.scale.set(BUTTON_SCALE, BUTTON_SCALE);
		button.updateHitbox();
		button.animation.play('idle');
		button.scrollFactor.set();
		button.antialiasing = ClientPrefs.data.antialiasing;
		button.setPosition(FlxG.width - button.width - MARGIN - MobileScaleMode.gameCutoutSize.x / 3, MARGIN);
		return button;
	}

	public static function createCircle(button:FlxSprite):FlxSprite
	{
		var circle:FlxSprite = new FlxSprite().loadGraphic(Paths.image('pauseCircle'));
		circle.scale.set(CIRCLE_SCALE_X, CIRCLE_SCALE_Y);
		circle.updateHitbox();
		circle.scrollFactor.set();
		circle.antialiasing = ClientPrefs.data.antialiasing;
		circle.x = button.x + button.width / 2 - circle.width / 2;
		circle.y = button.y + button.height / 2 - circle.height / 2;
		circle.alpha = CIRCLE_ALPHA;
		return circle;
	}
}
