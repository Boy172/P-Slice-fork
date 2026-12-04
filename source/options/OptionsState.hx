package options;

import mikolka.vslice.components.FunkinBackButton;
import mobile.objects.TouchZone;
import mobile.objects.ScrollableObject;
import mikolka.vslice.components.TouchPadHider;
import mikolka.vslice.scripting.StateScripts;
import mikolka.vslice.components.crash.UserErrorSubstate;
import mikolka.vslice.ui.menulist.MenuTypedList;
import mikolka.vslice.ui.menulist.TextMenuItem;
import backend.StageData;
import flixel.FlxObject;
import shaders.HSVShader;

class OptionsState extends MusicBeatState
{
	var options:Array<String> = [
		'Note Colors',
		'Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Visuals',
		'Gameplay',
		'P-Slice Options',
		'V-Slice Options',
		#if MODS_ALLOWED 'Open mods menu', #end
		'Editors',
		#if TRANSLATIONS_ALLOWED  'Language', #end
		#if (TOUCH_CONTROLS_ALLOWED || mobile)'Mobile Options' #end
	];
	private var items:MenuTypedList<TextMenuItem>;
	private static var rememberedSelectedIndex:Int = 0;
	private var curSelectedPartial:Float = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;
	var exiting:Bool = false;
	public var scripts:StateScripts;
	var replaced:Bool = false;
	var customSections:Map<String, String> = new Map<String, String>();
	private var mainCam:FlxCamera;
	public static var funnyCam:FlxCamera;
	private var camFocus:FlxObject;
	private var backButton:FunkinBackButton;
	#if TOUCH_CONTROLS_ALLOWED
	private var tapZone:TouchZone;
	#end
	static inline var CAMERA_MARGIN:Int = 150;
	static inline var FOLLOW_LERP:Float = 0.085;
	static inline var ITEM_SPACING:Float = 100;
	static inline var ITEM_START_Y:Float = 100;
	static inline var TAP_WIDTH:Int = 720;
	static inline var TAP_HEIGHT:Int = 90;

	public static function createBackground():FlxSprite
	{
		var sprite:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuBG'));
		if (ClientPrefs.data.shaders)
		{
			var hsv:HSVShader = new HSVShader();
			hsv.hue = -0.6;
			hsv.saturation = 0.9;
			hsv.value = 3.6;
			sprite.shader = hsv;
		}
		sprite.antialiasing = ClientPrefs.data.antialiasing;
		sprite.setGraphicSize(Std.int(FlxG.width * 1.1));
		sprite.updateHitbox();
		sprite.screenCenter();
		sprite.scrollFactor.set(0, 0);
		return sprite;
	}

	function itemLabel(option:String):String
	{
		return Language.getPhrase('options_$option', option);
	}

	function setMenuVisible(value:Bool):Void
	{
		if (!replaced && funnyCam != null)
			funnyCam.visible = value;
		persistentUpdate = value;
	}

	public function openSelectedSubstate(label:String)
	{
		if (scripts != null && scripts.call('onSelectOption', [label]))
			return;

		if (items != null)
			rememberedSelectedIndex = items.selectedIndex;

		if (label == 'Editors')
		{
			if (onPlayState)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				return;
			}
			ClientPrefs.saveSettings();
			MusicBeatState.switchState(new states.editors.MasterEditorMenu());
			return;
		}

		#if MODS_ALLOWED
		if (label == 'Open mods menu')
		{
			if (onPlayState)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				return;
			}
			ClientPrefs.saveSettings();
			MusicBeatState.switchState(new mikolka.vslice.ui.mods.ModSelectState());
			return;
		}
		#end

		if (label != "Adjust Delay and Combo")
			setMenuVisible(false);

		switch (label)
		{
			case 'Note Colors':
				openSubState(new options.NotesColorSubState());
			case 'Controls':
				if (controls.mobileC)
				{
					setMenuVisible(true);
					UserErrorSubstate.makeMessage("Unsupported controls",
					"You don't need to go there on mobile!\n\nIf you wish to go there anyway\nSet 'Mobile Controls Opacity' to 0%");
				}
				else
					openSubState(new options.ControlsSubState());
			case 'Graphics':
				openSubState(new options.GraphicsSettingsSubState());
			case 'Visuals':
				openSubState(new options.VisualsSettingsSubState());
			case 'Gameplay':
				openSubState(new options.GameplaySettingsSubState());
			case 'Adjust Delay and Combo':
				MusicBeatState.switchState(new options.NoteOffsetState());
			case 'P-Slice Options':
				openSubState(new PSliceSubState());
			case 'V-Slice Options':
				openSubState(new VSliceSubState());
			#if (TOUCH_CONTROLS_ALLOWED || mobile)
			case 'Mobile Options':
				openSubState(new mobile.options.MobileOptionsSubState());
			#end
			#if TRANSLATIONS_ALLOWED
			case 'Language':
				openSubState(new options.LanguageSubState());
			#end
			default:
				if (customSections.exists(label))
					openSubState(new options.CustomSettingsSubState(customSections.get(label), label));
				else
					setMenuVisible(true);
		}
	}

	override function create()
	{
		TouchPadHider.initialize();
		CustomSettings.load();

		scripts = new StateScripts(this, 'OptionsState');
		if (scripts.create())
		{
			replaced = true;
			super.create();
			scripts.call('onCreatePost');
			return;
		}

		var insertAt:Int = options.indexOf('Open mods menu');
		if (insertAt < 0) insertAt = options.indexOf('Editors');
		if (insertAt < 0) insertAt = options.length;
		for (section in CustomSettings.visibleSections())
		{
			customSections.set(section.title, section.id);
			options.insert(insertAt, section.title);
			insertAt++;
		}
		scripts.call('onMenuOptions', [options]);
		mainCam = initPsychCamera();
		funnyCam = new FlxCamera();
		funnyCam.bgColor.alpha = 0;
		FlxG.cameras.add(funnyCam, false);

		camFocus = new FlxObject(0, 0, 140, 70);
		add(camFocus);
		funnyCam.follow(camFocus, null, FOLLOW_LERP);
		funnyCam.deadzone.set(0, CAMERA_MARGIN / 2, funnyCam.width, funnyCam.height - CAMERA_MARGIN + 40);
		funnyCam.minScrollY = -CAMERA_MARGIN / 2;

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end

		menuBG = createBackground();
		add(menuBG);

		items = new MenuTypedList<TextMenuItem>();
		items.cameras = [funnyCam];
		items.onChange.add(onMenuChange);
		add(items);

		for (option in options)
			createItem(option);

		items.selectItem(rememberedSelectedIndex);
		curSelectedPartial = items.selectedIndex;
		funnyCam.snapToTarget();
		ClientPrefs.saveSettings();

		#if TOUCH_CONTROLS_ALLOWED
		tapZone = new TouchZone(0, 0, TAP_WIDTH, TAP_HEIGHT, FlxColor.PURPLE);

		var scroll = new ScrollableObject(-0.014, 100, 0, FlxG.width - 200, FlxG.height, tapZone);
		scroll.onPartialScroll.add(delta -> scrollSelection(delta));
		scroll.onFullScrollSnap.add(() -> curSelectedPartial = items.selectedIndex);
		scroll.onTap.add(() -> items.accept());
		add(scroll);
		add(tapZone);

		backButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, () -> goBack(false), 1.0);
		backButton.cameras = [funnyCam];
		add(backButton);
		#end

		super.create();
		scripts.call('onCreatePost');
	}

	function createItem(option:String):Void
	{
		var item:TextMenuItem = new TextMenuItem(0, ITEM_START_Y + items.length * ITEM_SPACING, itemLabel(option).toUpperCase(), () -> openSelectedSubstate(option));
		item.screenCenter(X);
		item.cameras = [funnyCam];
		items.addItem(option, item);
	}

	function onMenuChange(selected:TextMenuItem):Void
	{
		camFocus.y = selected.y;
	}

	function scrollSelection(delta:Float):Void
	{
		curSelectedPartial = FlxMath.bound(curSelectedPartial + delta, 0, items.length - 1);
		var index:Int = Math.round(curSelectedPartial);
		if (index != items.selectedIndex)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			items.selectItem(index);
		}
	}

	override function closeSubState()
	{
		super.closeSubState();
		ClientPrefs.saveSettings();
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end
		controls.isInSubstate = false;
		setMenuVisible(true);
		if (items != null)
			items.busy = false;
		scripts.call('onCloseSubState');

		if (backButton != null) backButton.resetState();
	}

	override function update(elapsed:Float)
	{
		scripts.call('onUpdate', [elapsed]);
		if (replaced)
			super.update(elapsed);
		else
			updateMenu(elapsed);
		scripts.call('onUpdatePost', [elapsed]);
	}

	function updateMenu(elapsed:Float)
	{
		super.update(elapsed);
		if (exiting) return;

		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.8)
			FlxG.sound.music.volume += 0.5 * elapsed;

		#if TOUCH_CONTROLS_ALLOWED
		if (tapZone != null)
		{
			var item:TextMenuItem = items.members[items.selectedIndex];
			tapZone.x = (FlxG.width - tapZone.width) / 2;
			tapZone.y = item.y - funnyCam.scroll.y + (item.height - tapZone.height) / 2;
		}
		#end

		if (controls.BACK && !items.busy) goBack();
	}

	function goBack(playSound:Bool = true)
	{
		if (exiting) return;
		if (scripts.call('onBack')) return;
		exiting = true;
		if (items != null) items.enabled = false;
		if (playSound) FlxG.sound.play(Paths.sound('cancelMenu'));
		if (onPlayState)
		{
			StageData.loadDirectory(PlayState.SONG);
			LoadingState.loadAndSwitchState(new PlayState());
			FlxG.sound.music.volume = 0;
		}
		else MusicBeatState.switchState(new MainMenuState());
	}

	override function destroy()
	{
		if (scripts != null)
		{
			scripts.call('onDestroy');
			scripts.destroy();
		}
		ClientPrefs.loadPrefs();
		super.destroy();
	}
}
