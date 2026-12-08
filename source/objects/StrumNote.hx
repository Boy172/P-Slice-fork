package objects;

import backend.animation.PsychAnimationController;
import flixel.graphics.frames.FlxAtlasFrames;

import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;

class StrumNote extends FlxSprite
{
	public var rgbShader:RGBShaderReference;
	public var resetAnim:Float = 0;
	public var isHeld:Void->Bool = null;
	var confirmHoldTimer:Float = -1;
	var vsliceStrum:Bool = false;
	var baseWidth:Float = 0;
	var baseHeight:Float = 0;
	static inline var CONFIRM_HOLD_TIME:Float = 0.15;
	private var noteData:Int = 0;
	public var direction:Float = 90;
	public var downScroll:Bool = false;
	public var sustainReduce:Bool = true;
	private var player:Int;
	
	public var texture(default, set):String = null;
	private function set_texture(value:String):String {
		if(texture != value) {
			texture = value;
			reloadNote();
		}
		return value;
	}

	public var useRGBShader:Bool = true;
	public function new(x:Float, y:Float, leData:Int, player:Int) {
		animation = new PsychAnimationController(this);

		rgbShader = new RGBShaderReference(this, Note.initializeGlobalRGBShader(leData));
		rgbShader.enabled = false;
		if(PlayState.SONG != null && PlayState.SONG.disableNoteRGB) useRGBShader = false;
		
		var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[leData];
		if(PlayState.isPixelStage) arr = ClientPrefs.data.arrowRGBPixel[leData];
		
		if(leData <= arr.length)
		{
			@:bypassAccessor
			{
				rgbShader.r = arr[0];
				rgbShader.g = arr[1];
				rgbShader.b = arr[2];
			}
		}

		noteData = leData;
		this.player = player;
		this.noteData = leData;
		this.ID = noteData;
		super(x, y);

		var skin:String = null;
		if(PlayState.SONG != null && PlayState.SONG.arrowSkin != null && PlayState.SONG.arrowSkin.length > 1) skin = PlayState.SONG.arrowSkin;
		else skin = Note.defaultNoteSkin;

		var customSkin:String = skin + Note.getNoteSkinPostfix();
		if(Paths.fileExists('images/$customSkin.png', IMAGE)) skin = customSkin;

		texture = skin;
		animation.finishCallback = onVSliceAnimFinished;
		scrollFactor.set();
		playAnim('static');
	}

	public function reloadNote()
	{
		var lastAnim:String = null;
		if(animation.curAnim != null) lastAnim = animation.curAnim.name;
		animation.remove('confirm-hold');

		if(PlayState.isPixelStage)
		{
			loadGraphic(Paths.image('pixelUI/' + texture));
			width = width / 4;
			height = height / 5;
			loadGraphic(Paths.image('pixelUI/' + texture), true, Math.floor(width), Math.floor(height));

			antialiasing = false;
			setGraphicSize(Std.int(width * PlayState.daPixelZoom));

			animation.add('green', [6]);
			animation.add('red', [7]);
			animation.add('blue', [5]);
			animation.add('purple', [4]);
			switch (Math.abs(noteData) % 4)
			{
				case 0:
					animation.add('static', [0]);
					animation.add('pressed', [4, 8], 12, false);
					animation.add('confirm', [12, 16], 24, false);
				case 1:
					animation.add('static', [1]);
					animation.add('pressed', [5, 9], 12, false);
					animation.add('confirm', [13, 17], 24, false);
				case 2:
					animation.add('static', [2]);
					animation.add('pressed', [6, 10], 12, false);
					animation.add('confirm', [14, 18], 12, false);
				case 3:
					animation.add('static', [3]);
					animation.add('pressed', [7, 11], 12, false);
					animation.add('confirm', [15, 19], 24, false);
			}
		}
		else
		{
			frames = Paths.getSparrowAtlas(texture);
			vsliceStrum = false;
			if(texture == Note.defaultNoteSkin)
			{
				var vsliceFrames:FlxAtlasFrames = Paths.getSparrowAtlas('noteStrumline');
				if(vsliceFrames != null)
				{
					var merged:FlxAtlasFrames = new FlxAtlasFrames(frames.parent);
					merged.addAtlas(cast frames, true);
					merged.addAtlas(vsliceFrames, true);
					frames = merged;
					vsliceStrum = true;
				}
			}
			animation.addByPrefix('green', 'arrowUP');
			animation.addByPrefix('blue', 'arrowDOWN');
			animation.addByPrefix('purple', 'arrowLEFT');
			animation.addByPrefix('red', 'arrowRIGHT');

			antialiasing = ClientPrefs.data.antialiasing;
			setGraphicSize(Std.int(width * 0.7));

			if(vsliceStrum)
			{
				var dir:String = ['Left', 'Down', 'Up', 'Right'][Std.int(Math.abs(noteData) % 4)];
				animation.addByPrefix('static', 'static' + dir, 24, false);
				animation.addByPrefix('pressed', 'press' + dir, 24, false);
				animation.addByPrefix('confirm', 'confirm' + dir, 24, false);
				animation.addByPrefix('confirm-hold', 'confirmHold' + dir, 24, true);
				scale.set(0.7, 0.7);
			}
			else
			{
				switch (Math.abs(noteData) % 4)
				{
					case 0:
						animation.addByPrefix('static', 'arrowLEFT');
						animation.addByPrefix('pressed', 'left press', 24, false);
						animation.addByPrefix('confirm', 'left confirm', 24, false);
						addHoldAnim('left');
					case 1:
						animation.addByPrefix('static', 'arrowDOWN');
						animation.addByPrefix('pressed', 'down press', 24, false);
						animation.addByPrefix('confirm', 'down confirm', 24, false);
						addHoldAnim('down');
					case 2:
						animation.addByPrefix('static', 'arrowUP');
						animation.addByPrefix('pressed', 'up press', 24, false);
						animation.addByPrefix('confirm', 'up confirm', 24, false);
						addHoldAnim('up');
					case 3:
						animation.addByPrefix('static', 'arrowRIGHT');
						animation.addByPrefix('pressed', 'right press', 24, false);
						animation.addByPrefix('confirm', 'right confirm', 24, false);
						addHoldAnim('right');
				}
			}
		}
		var confirmAnim = animation.getByName('confirm');
		if(animation.getByName('confirm-hold') == null && confirmAnim != null && confirmAnim.frames.length > 0)
			animation.add('confirm-hold', [confirmAnim.frames[confirmAnim.frames.length - 1]], 24, true);
		updateHitbox();
		if(vsliceStrum)
		{
			var staticAnim = animation.getByName('static');
			if(staticAnim != null && staticAnim.frames.length > 0)
			{
				var staticFrame = frames.getByIndex(staticAnim.frames[0]);
				baseWidth = staticFrame.frame.width * scale.x;
				baseHeight = staticFrame.frame.height * scale.y;
				width = baseWidth;
				height = baseHeight;
			}
		}

		if(lastAnim != null)
		{
			playAnim(lastAnim, true);
		}
	}

	function addHoldAnim(lower:String):Void
	{
		animation.addByPrefix('confirm-hold', lower + ' confirm hold', 24, true);
	}

	function onVSliceAnimFinished(name:String):Void
	{
		if(player == 1 && name == 'confirm') confirmHoldTimer = 0;
	}

	function currentAnimName():String
	{
		return animation.curAnim != null ? animation.curAnim.name : '';
	}

	public function vPlayStatic():Void
	{
		playAnim('static', true);
	}

	public function vPlayPress():Void
	{
		playAnim('pressed', true);
	}

	public function vPlayConfirm():Void
	{
		playAnim('confirm', true);
		confirmHoldTimer = player == 1 ? -1 : 0;
	}

	public function vHoldConfirm():Void
	{
		var current:String = currentAnimName();
		if(current == 'confirm-hold') return;

		if(current == 'confirm')
		{
			if(animation.curAnim.finished)
			{
				confirmHoldTimer = -1;
				playAnim('confirm-hold');
			}
		}
		else playAnim('confirm');
	}

	public function vNoteHit(sustain:Bool, time:Float):Void
	{
		if(sustain)
		{
			vHoldConfirm();
			resetAnim = time;
		}
		else
		{
			vPlayConfirm();
			resetAnim = 0;
		}
	}

	public function playerPosition()
	{
		x += Note.swagWidth * noteData;
		x += 50;
		x += ((FlxG.width / 2) * player);
	}

	override function update(elapsed:Float) {
		updateVSlice(elapsed);
		super.update(elapsed);
	}

	function updateVSlice(elapsed:Float):Void
	{
		if(resetAnim > 0) {
			resetAnim -= elapsed;
			if(resetAnim <= 0) {
				resetAnim = 0;
				if(isHeld != null && isHeld()) vPlayPress();
				else vPlayStatic();
			}
		}

		if(confirmHoldTimer >= 0) {
			confirmHoldTimer += elapsed;
			if(confirmHoldTimer >= CONFIRM_HOLD_TIME) {
				confirmHoldTimer = -1;
				vPlayStatic();
			}
		}

		if(isHeld != null && currentAnimName() == 'static' && isHeld()) vPlayPress();
	}

	public function playAnim(anim:String, ?force:Bool = false) {
		animation.play(anim, force);
		if(animation.curAnim != null)
		{
			centerOffsets();
			centerOrigin();
		}
		if(useRGBShader)
		{
			var name:String = animation.curAnim != null ? animation.curAnim.name : 'static';
			rgbShader.enabled = !vsliceStrum && name != 'static';
		}
	}
}
