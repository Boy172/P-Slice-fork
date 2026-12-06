package mikolka.vslice.ui;

import flixel.FlxObject;
import flixel.addons.transition.FlxTransitionableState;
import flixel.effects.FlxFlicker;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import mikolka.compatibility.ModsHelper;
import mikolka.compatibility.VsliceOptions;
import mikolka.compatibility.ui.MainMenuHooks;
import mikolka.funkin.custom.mobile.MobileScaleMode;
import mikolka.vslice.components.FunkinBackButton;
import mikolka.vslice.components.FunkinOptionsButton;
import mikolka.vslice.freeplay.FreeplayState;
import mikolka.vslice.scripting.StateScripts;
import mikolka.vslice.ui.UIStateMachine;
import mikolka.vslice.ui.menulist.AtlasMenuItem;
import mikolka.vslice.ui.menulist.MenuTypedList;
import mikolka.vslice.ui.title.TitleState;
import options.OptionsState;
#if !LEGACY_PSYCH
import states.CreditsState;
import states.editors.MasterEditorMenu;
#else
import editors.MasterEditorMenu;
#end

class MainMenuState extends MusicBeatState
{
	#if !LEGACY_PSYCH
	public static var psychEngineVersion:String = '1.0.4';
	#else
	public static var psychEngineVersion:String = '0.6.3';
	#end
	public static var pSliceVersion:String = '3.9.0';
	public static var funkinVersion:String = '0.8.7';

	static var rememberedSelectedIndex:Int = 0;

	var bg:FlxSprite;
	var magenta:FlxSprite;
	var camFollow:FlxObject;
	var menuItems:MenuTypedList<AtlasMenuItem>;
	var gyroPan:FlxPoint;
	var uiStateMachine:UIStateMachine = new UIStateMachine();
	var canInteract(get, never):Bool;
	var touchMode:Bool = false;
	var backButton:FunkinBackButton;
	var optionsButton:FunkinOptionsButton;

	var stickerSubState:Bool;
	public var scripts:StateScripts;
	public var freeplayCarrier:Bool = false;

	function get_canInteract():Bool
	{
		return uiStateMachine.canInteract();
	}

	public function new(?stickers:Bool = false)
	{
		super();
		stickerSubState = stickers;
		uiStateMachine.transition(EnteringMainMenu);
	}

	override function create()
	{
		if(stickerSubState) ModsHelper.clearStoredWithoutStickers();
		else CacheSystem.clearStoredMemory();
		CacheSystem.clearUnusedMemory();
		#if (debug && !LEGACY_PSYCH)
		FlxG.console.registerFunction("dumpCache",CacheSystem.cacheStatus);
		FlxG.console.registerFunction("dumpSystem",backend.Native.buildSystemInfo);
		#end

		ModsHelper.resetActiveMods();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("In the Menus", null);
		#end

		persistentUpdate = !stickerSubState;
		persistentDraw = true;

		scripts = new StateScripts(this, 'MainMenuState');
		if (scripts.create())
		{
			super.create();
			scripts.call('onCreatePost');
			return;
		}

		#if TOUCH_CONTROLS_ALLOWED
		touchMode = controls.mobileC;
		#end

		bg = new FlxSprite().loadGraphic(Paths.image('menuBG'));
		bg.antialiasing = VsliceOptions.ANTIALIASING;
		bg.scrollFactor.x = touchMode ? 0.17 : 0;
		bg.scrollFactor.y = 0.17;
		bg.setGraphicSize(Std.int(FlxG.width * 1.2));
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		camFollow = new FlxObject(0, 0, 1, 1);
		add(camFollow);

		magenta = new FlxSprite().loadGraphic(Paths.image('menuBGMagenta'));
		magenta.antialiasing = VsliceOptions.ANTIALIASING;
		magenta.scrollFactor.copyFrom(bg.scrollFactor);
		magenta.setGraphicSize(Std.int(bg.width));
		magenta.updateHitbox();
		magenta.x = bg.x;
		magenta.y = bg.y;
		magenta.visible = false;
		add(magenta);

		menuItems = new MenuTypedList<AtlasMenuItem>();
		menuItems.touchEnabled = touchMode;
		add(menuItems);

		menuItems.onChange.add(onMenuItemChange);
		menuItems.onAcceptPress.add(_ ->
		{
			if (VsliceOptions.FLASHBANG)
				FlxFlicker.flicker(magenta, 1.1, 0.15, false, true);
			uiStateMachine.transition(Interacting);
		});

		var names:Array<String> = ['story_mode', 'freeplay'];
		if (!touchMode)
			names.push('options');
		names.push('credits');
		scripts.call('onMenuOptions', [names]);

		for (name in names)
			createMenuItem(name);

		final spacing:Float = 160;
		final top:Float = (FlxG.height - (spacing * (menuItems.length - 1))) / 2;

		for (index in 0...menuItems.length)
		{
			var menuItem:AtlasMenuItem = menuItems.members[index];
			menuItem.x = FlxG.width / 2;
			menuItem.y = top + spacing * index;
			menuItem.scrollFactor.x = touchMode ? 0.4 : 0.0;
			menuItem.scrollFactor.y = 0.4;

			if (index == 1)
				camFollow.setPosition(menuItem.getGraphicMidpoint().x, menuItem.getGraphicMidpoint().y);

			scripts.call('onCreateMenuItem', [menuItem, menuItem.itemName, index]);
		}

		menuItems.selectItem(rememberedSelectedIndex);

		resetCamStuff();

		var psychVer:FlxText = new FlxText(0, FlxG.height - 18, FlxG.width, "Psych Engine " + psychEngineVersion, 12);
		var fnfVer:FlxText = new FlxText(0, FlxG.height - 18, FlxG.width, 'v${funkinVersion} (P-slice ${pSliceVersion})', 12);

		psychVer.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		fnfVer.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);

		psychVer.scrollFactor.set();
		fnfVer.scrollFactor.set();
		add(psychVer);
		add(fnfVer);

		#if ACHIEVEMENTS_ALLOWED
		var leDate = Date.now();
		if (leDate.getDay() == 5 && leDate.getHours() >= 18)
			MainMenuHooks.unlockFriday();

		#if MODS_ALLOWED
		MainMenuHooks.reloadAchievements();
		#end
		#end

		if (touchMode)
		{
			gyroPan = new FlxPoint();
			camFollow.y = bg.getGraphicMidpoint().y;

			#if TOUCH_CONTROLS_ALLOWED
			backButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, goBack, 1.0);
			backButton.onConfirmStart.add(() -> uiStateMachine.transition(Interacting));
			add(backButton);

			optionsButton = new FunkinOptionsButton((MobileScaleMode.gameCutoutSize.x / 4) + 35, FlxG.height - 210, () -> activateItem('options'), 1.0);
			optionsButton.onConfirmStart.add(() -> uiStateMachine.transition(Interacting));
			add(optionsButton);
			#end
		}

		super.create();

		scripts.call('onCreatePost');
	}

	function createMenuItem(name:String):Void
	{
		var item:AtlasMenuItem = new AtlasMenuItem(name, Paths.getSparrowAtlas('mainmenu/menu_' + name), name + ' basic', name + ' white', () -> activateItem(name));
		item.ID = menuItems.length;
		item.centered = true;
		item.changeAnim('idle');
		menuItems.addItem(name, item);
	}

	function activateItem(name:String):Void
	{
		FlxTransitionableState.skipNextTransIn = false;
		FlxTransitionableState.skipNextTransOut = false;

		if (scripts.call('onSelectItem', [name]))
		{
			restoreItems();
			return;
		}

		switch (name)
		{
			case 'story_mode':
				startExitState(() -> MusicBeatState.switchState(new StoryMenuState()));
			case 'freeplay':
				openFreeplay();
			case 'credits':
				startExitState(() -> MusicBeatState.switchState(new CreditsState()));
			case 'options':
				startExitState(goToOptions);
		}
	}

	function openFreeplay():Void
	{
		persistentDraw = true;
		persistentUpdate = false;
		rememberedSelectedIndex = menuItems.selectedIndex;

		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;

		FreeplayState.openFrom(this);
	}

	function restoreItems():Void
	{
		for (item in menuItems.members)
		{
			item.revive();
			item.alpha = 1;
			item.visible = true;
		}
		menuItems.cancelAccept();
		uiStateMachine.transition(Idle);
		#if TOUCH_CONTROLS_ALLOWED
		if (backButton != null)
			backButton.resetState();
		if (optionsButton != null)
			optionsButton.resetState();
		#end
	}

	function resetCamStuff(snap:Bool = true):Void
	{
		FlxG.camera.follow(camFollow, null, 0.06);

		if (snap)
			FlxG.camera.snapToTarget();
	}

	function onMenuItemChange(selected:AtlasMenuItem):Void
	{
		if (!touchMode)
			camFollow.setPosition(selected.getGraphicMidpoint().x, selected.getGraphicMidpoint().y);

		scripts.call('onChangeItemPost', [menuItems.selectedIndex]);
	}

	override function closeSubState():Void
	{
		if (magenta != null)
			magenta.visible = false;
		uiStateMachine.transition(Idle);

		#if TOUCH_CONTROLS_ALLOWED
		if (backButton != null)
			backButton.resetState();
		if (optionsButton != null)
			optionsButton.resetState();
		#end

		super.closeSubState();
	}

	function startExitState(next:Void->Void):Void
	{
		if (menuItems == null)
			return;

		uiStateMachine.transition(Exiting);
		rememberedSelectedIndex = menuItems.selectedIndex;

		var fadeOutDuration:Float = 0.4;
		for (item in menuItems.members)
		{
			if (rememberedSelectedIndex != item.ID)
				FlxTween.tween(item, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
			else
				item.visible = false;
		}

		#if TOUCH_CONTROLS_ALLOWED
		if (optionsButton != null)
			FlxTween.tween(optionsButton, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
		if (backButton != null)
			FlxTween.tween(backButton, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
		#end

		new FlxTimer().start(fadeOutDuration, _ -> next());
	}

	function goBack():Void
	{
		if (scripts.call('onBack'))
		{
			restoreItems();
			return;
		}

		uiStateMachine.transition(Exiting);
		rememberedSelectedIndex = menuItems.selectedIndex;
		FlxG.sound.play(Paths.sound('cancelMenu'));
		MusicBeatState.switchState(new TitleState());
	}

	function goToOptions()
	{
		MusicBeatState.switchState(new OptionsState());
		#if !LEGACY_PSYCH OptionsState.onPlayState = false; #end
		if (PlayState.SONG != null)
		{
			PlayState.SONG.arrowSkin = null;
			PlayState.SONG.splashSkin = null;
			#if !LEGACY_PSYCH PlayState.stageUI = 'normal'; #end
		}
	}

	override function update(elapsed:Float)
	{
		scripts.call('onUpdate', [elapsed]);
		super.update(elapsed);
		if (menuItems != null)
			updateMenu(elapsed);
		scripts.call('onUpdatePost', [elapsed]);
	}

	function updateMenu(elapsed:Float):Void
	{
		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.8)
			FlxG.sound.music.volume += 0.5 * elapsed;

		if (gyroPan != null && bg != null)
		{
			gyroPan.add(FlxG.gyroscope.pitch * -1.25, FlxG.gyroscope.roll * -1.25);

			var damping:Float = Math.pow(0.01, elapsed / 2.5);
			gyroPan.x *= damping;
			gyroPan.y *= damping;

			camFollow.x = bg.getGraphicMidpoint().x - gyroPan.x;
			camFollow.y = bg.getGraphicMidpoint().y - gyroPan.y;
		}

		menuItems.busy = !canInteract;

		#if TOUCH_CONTROLS_ALLOWED
		if (optionsButton != null)
		{
			optionsButton.active = canInteract || optionsButton.confirming;
			optionsButton.enabled = optionsButton.active;
		}
		if (backButton != null)
		{
			backButton.active = canInteract || backButton.confirming;
			backButton.enabled = backButton.active;
		}
		#end

		if (!canInteract)
			return;

		if (controls.BACK)
			goBack();

		if (#if LEGACY_PSYCH FlxG.keys.anyJustPressed(ClientPrefs.keyBinds.get('debug_1')
			.filter(s -> s != -1)) #else controls.justPressed('debug_1') #end)
		{
			uiStateMachine.transition(Interacting);
			FlxTransitionableState.skipNextTransIn = false;
			FlxTransitionableState.skipNextTransOut = false;
			MusicBeatState.switchState(new MasterEditorMenu());
		}
	}

	override function destroy()
	{
		if (scripts != null)
		{
			scripts.call('onDestroy');
			scripts.destroy();
		}
		super.destroy();
	}
}
