package substates;

import mikolka.funkin.custom.mobile.MobileScaleMode;
#if TOUCH_CONTROLS_ALLOWED
import mikolka.vslice.components.SwipeValueInput;
import mikolka.vslice.components.PauseButtonSprites;
import flixel.input.touch.FlxTouch;
#end
import mikolka.vslice.components.PauseBoldText;
import mikolka.vslice.components.VSliceBoldText;
import mikolka.funkin.utils.HapticUtil;
import mikolka.vslice.freeplay.FreeplayState;
import backend.WeekData;
import backend.Highscore;
import backend.Song;
import flixel.util.FlxStringUtil;
import flixel.util.FlxTimer;
import flixel.addons.transition.FlxTransitionableState;
import mikolka.vslice.StickerSubState;
import options.OptionsState;

class PauseSubState extends MusicBeatSubstate
{
	static inline var MUSIC_FADE_IN_TIME:Float = 5;
	static inline var MUSIC_FINAL_VOLUME:Float = 0.75;
	static inline var ENTRY_START_Y:Float = 150;
	static inline var ENTRY_MIN_START_Y:Float = 40;
	static inline var ENTRY_STEP:Float = 105;
	static inline var ENTRY_FULL_STEP:Float = 80;
	static inline var ENTRY_HEIGHT:Float = 70;
	static inline var ENTRY_TEXT_SCALE:Float = 1;
	static inline var ENTRY_BOTTOM_MARGIN:Float = 30;
	static inline var ENTRY_BASE_X:Float = 110;
	static inline var SHOW_EXTRA_ENTRIES:Bool = true;
	static inline var META_LINE:Float = 32;
	static inline var META_TOP_OFFSET:Float = 155;
	static inline var META_PRACTICE_SHIFT:Float = 30;
	static inline var CHARTER_FADE_DELAY:Float = 15;
	static inline var CHARTER_FADE_DURATION:Float = 0.75;

	var menuGroup:FlxTypedGroup<VSliceBoldText>;

	var menuItems:Array<String> = [];
	var difficultyChoices:Array<String> = [];
	var curSelected:Int = 0;

	#if TOUCH_CONTROLS_ALLOWED
	var skipSwipe:SwipeValueInput = new SwipeValueInput();
	var pauseButton:FlxSprite;
	var pauseCircle:FlxSprite;
	var tapIndex:Int = -1;
	var tapId:Int = -1;
	var tapX:Int = 0;
	var tapY:Int = 0;
	#end

	var pauseMusic:FlxSound;
	var skipTimeText:FlxText;
	var skipTimeTracker:VSliceBoldText;
	var curTime:Float = Math.max(0, Conductor.songPosition);

	var background:FlxSprite;
	var metadata:FlxTypedGroup<FlxText>;
	var metaSong:FlxText;
	var metaArtist:FlxText;
	var artistLine:String = 'Artist: Unknown';
	var charterLine:String = 'Charter: Unknown';
	var metaDifficulty:FlxText;
	var metaDeaths:FlxText;
	var metaPractice:FlxText;
	var metadataShown:Bool = false;

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	var dataFadeTimer:FlxTimer = new FlxTimer();
	var hapticTimer:FlxTimer = new FlxTimer();
	var baseX:Float = 150;
	var inVid:Bool;

	public var cutscene_allowSkipping = true;
	public var cutscene_hardReset = true;
	public var cutscene_type = true;
	public var specialAction:PauseSpecialAction = PauseSpecialAction.NOTHING;

	var cutscene_branding:String = 'lol';
	var cutscene_resetTxt:String = 'lol';
	var cutscene_skipTxt:String = 'lol';

	public static var songName:String = null;

	public function new(inCutscene:Bool = false, type:PauseType = PauseType.CUTSCENE)
	{
		super();
		cutscene_branding = switch (type)
		{
			case VIDEO: Language.getPhrase("pause_branding_video", "Video");
			case CUTSCENE: Language.getPhrase("pause_branding_cutscene", "Cutscene");
			case DIALOGUE: Language.getPhrase("pause_branding_dialogue", "Dialogue");
		};
		cutscene_resetTxt = Language.getPhrase("pause_branding_restart", 'Restart {1}', [cutscene_branding]);
		cutscene_skipTxt = Language.getPhrase("pause_branding_skip", 'Skip {1}', [cutscene_branding]);
		this.inVid = inCutscene;
	}

	override function create()
	{
		controls.isInSubstate = true;
		baseX = Math.max(ENTRY_BASE_X, MobileScaleMode.gameNotchSize.x + 40);
		if (PlayState.instance != null)
			PlayState.instance.preparePauseUI();

		for (i in 0...Difficulty.list.length)
			difficultyChoices.push(Difficulty.getString(i));
		difficultyChoices.push('BACK');

		menuItems = computeMenu();

		pauseMusic = new FlxSound();
		try
		{
			var pauseSong:String = getPauseSong();
			if (pauseSong != null)
				pauseMusic.loadEmbedded(Paths.music(pauseSong), true, true);
		}
		catch (e:Dynamic)
		{
			trace("No pause music!");
		}
		pauseMusic.volume = 0;
		pauseMusic.play(false, FlxG.random.int(0, Std.int(pauseMusic.length / 2)));
		FlxTween.tween(pauseMusic, {volume: MUSIC_FINAL_VOLUME}, MUSIC_FADE_IN_TIME);
		FlxG.sound.list.add(pauseMusic);

		background = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		background.scale.set(FlxG.width, FlxG.height);
		background.updateHitbox();
		background.alpha = 0;
		background.scrollFactor.set();
		add(background);

		#if TOUCH_CONTROLS_ALLOWED
		pauseButton = PauseButtonSprites.createButton();
		pauseCircle = PauseButtonSprites.createCircle(pauseButton);
		add(pauseCircle);
		add(pauseButton);
		#end

		buildMetadata();

		menuGroup = new FlxTypedGroup<VSliceBoldText>();
		add(menuGroup);

		missingTextBG = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		missingTextBG.scale.set(FlxG.width, FlxG.height);
		missingTextBG.updateHitbox();
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		regenMenu();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

		#if TOUCH_CONTROLS_ALLOWED
		skipSwipe.stepPixels = 30;
		#end

		transitionIn();

		super.create();
	}

	function computeMenu():Array<String>
	{
		if (inVid)
		{
			var list:Array<String> = ['Resume', cutscene_resetTxt, cutscene_skipTxt, 'Options', 'Exit to menu'];
			if (!cutscene_allowSkipping)
				list.remove(cutscene_skipTxt);
			return list;
		}

		var list:Array<String> = ['Resume', 'Restart Song'];
		if (PlayState.chartingMode)
		{
			list.push('Leave Charting Mode');
			if (!PlayState.instance.startingSong)
				list.push('Skip Time');
			list.push('End Song');
			list.push('Toggle Practice Mode');
			list.push('Toggle Botplay');
		}
		else if (PlayState.instance.practiceMode && !PlayState.instance.startingSong)
			list.push('Skip Time');

		if (SHOW_EXTRA_ENTRIES || PlayState.chartingMode)
			list.push('Chart Editor');
		if (Difficulty.list.length > 1)
			list.push('Change Difficulty');
		if (!PlayState.chartingMode && !PlayState.instance.practiceMode)
			list.push('Enable Practice Mode');
		if (SHOW_EXTRA_ENTRIES || PlayState.chartingMode)
			list.push('Options');
		list.push('Exit to menu');
		return list;
	}

	function getPauseSong()
	{
		var formattedSongName:String = (songName != null ? Paths.formatToSongPath(songName) : '');
		var formattedPauseMusic:String = Paths.formatToSongPath(ClientPrefs.data.pauseMusic);
		if (formattedSongName == 'none' || (formattedSongName != 'none' && formattedPauseMusic == 'none'))
			return null;

		return (formattedSongName != '') ? formattedSongName : formattedPauseMusic;
	}

	function makeMetaText(value:String, fieldWidth:Float):FlxText
	{
		var text:FlxText = new FlxText(20, 0, fieldWidth, value, 32);
		text.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, RIGHT);
		text.scrollFactor.set();
		text.alpha = 0;
		metadata.add(text);
		return text;
	}

	function buildMetadata():Void
	{
		metadata = new FlxTypedGroup<FlxText>();
		add(metadata);

		var fieldWidth:Float = FlxG.width - Math.max(40, MobileScaleMode.gameNotchSize.x);

		var songMeta = FreeplayMeta.getMeta(PlayState.SONG.song);
		var artist:String = (songMeta.artist == null || songMeta.artist == '') ? 'Unknown' : songMeta.artist;
		var charter:String = (songMeta.charter == null || songMeta.charter == '') ? 'Unknown' : songMeta.charter;
		artistLine = 'Artist: ' + artist;
		charterLine = 'Charter: ' + charter;

		metaSong = makeMetaText(PlayState.SONG.song, fieldWidth);
		while (metaSong.textField.textWidth > fieldWidth - 24 && metaSong.size > 16)
			metaSong.size--;

		metaArtist = makeMetaText(artistLine, fieldWidth);
		metaDifficulty = makeMetaText(Language.getPhrase("pause_difficulty", "Difficulty: {1}", [CoolUtil.FUL(Difficulty.getString())]), fieldWidth);
		metaDeaths = makeMetaText('', fieldWidth);
		metaPractice = makeMetaText(Language.getPhrase("Practice Mode").toUpperCase(), fieldWidth);

		updateMetadataText();
		layoutMetadata(false);
		startArtistFade(true);
	}

	function startArtistFade(toCharter:Bool):Void
	{
		FlxTween.tween(metaArtist, {alpha: 0}, CHARTER_FADE_DURATION, {
			startDelay: CHARTER_FADE_DELAY,
			ease: FlxEase.quartOut,
			onComplete: function(_)
			{
				metaArtist.text = toCharter ? charterLine : artistLine;
				FlxTween.tween(metaArtist, {alpha: 1}, CHARTER_FADE_DURATION, {
					ease: FlxEase.quartOut,
					onComplete: function(_) startArtistFade(!toCharter)
				});
			}
		});
	}

	function updateMetadataText():Void
	{
		metaPractice.visible = PlayState.instance.practiceMode;
		metaDeaths.text = inVid ? Language.getPhrase("pause_branding", '{1} Paused', [cutscene_branding]) : (PlayState.chartingMode ? Language.getPhrase("pause_charting_preview",
			"Chart Editor Preview") : Language.getPhrase("blueballed", "{1} Blue Balls", [PlayState.deathCounter]));
	}

	function layoutMetadata(animated:Bool):Void
	{
		var y:Float = FlxG.height - META_TOP_OFFSET - (metaPractice.visible ? META_PRACTICE_SHIFT : 0);
		for (text in metadata.members)
		{
			FlxTween.cancelTweensOf(text, ['y']);
			text.y = animated ? y - 5 : y;
			if (animated && text != metaArtist)
				text.alpha = 1;
			y += META_LINE;
		}
	}

	function transitionIn():Void
	{
		FlxTween.tween(background, {alpha: 0.6}, 0.8, {ease: FlxEase.quartOut});

		#if TOUCH_CONTROLS_ALLOWED
		HapticUtil.vibrate(0, 0.05, 0.5);
		pauseButton.animation.play('confirm');
		pauseCircle.scale.set(PauseButtonSprites.CIRCLE_SCALE_X * 1.4, PauseButtonSprites.CIRCLE_SCALE_Y * 1.4);
		pauseCircle.alpha = 0.4;
		FlxTween.tween(pauseCircle.scale, {x: PauseButtonSprites.CIRCLE_SCALE_X * 0.8, y: PauseButtonSprites.CIRCLE_SCALE_Y * 0.8}, 0.4,
			{ease: FlxEase.backInOut});
		FlxTween.tween(pauseCircle, {alpha: 0}, 0.6, {ease: FlxEase.quartOut});

		hapticTimer.start(0.2, function(_)
		{
			HapticUtil.vibrate(0, 0.01, 0.5);
		});

		dataFadeTimer.start(0.3, function(_)
		{
			transitionMetadataIn();
			FlxTween.tween(pauseButton, {alpha: 0}, 0.6, {ease: FlxEase.quartOut});
		});
		#else
		transitionMetadataIn();
		#end
	}

	function transitionMetadataIn():Void
	{
		metadataShown = true;
		var delay:Float = 0.1;
		for (text in metadata.members)
		{
			if (!text.visible) continue;
			FlxTween.tween(text, {alpha: 1, y: text.y - 5}, 1.8, {ease: FlxEase.quartOut, startDelay: delay});
			delay += 0.1;
		}
	}

	var holdTime:Float = 0;
	var cantUnpause:Float = 0.1;

	override function update(elapsed:Float)
	{
		cantUnpause -= elapsed;

		super.update(elapsed);

		if (controls.BACK)
		{
			specialAction = RESUME;
			close();
			return;
		}

		if (FlxG.keys.justPressed.F5)
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			PlayState.nextReloadAll = true;
			MusicBeatState.resetState();
		}

		updateSkipTextStuff();

		#if TOUCH_CONTROLS_ALLOWED
		skipSwipe.enabled = menuItems[curSelected] == 'Skip Time';
		skipSwipe.update(elapsed);
		var swipeLeftP:Bool = skipSwipe.leftP;
		var swipeRightP:Bool = skipSwipe.rightP;
		var swipeHeld:Bool = skipSwipe.left || skipSwipe.right;
		handleTouchInputs();
		#else
		var swipeLeftP:Bool = false;
		var swipeRightP:Bool = false;
		var swipeHeld:Bool = false;
		#end

		if (controls.UI_UP_P)
			moveSelection(-1);
		if (controls.UI_DOWN_P)
			moveSelection(1);

		var daSelected:String = menuItems[curSelected];

		if (daSelected == 'Skip Time')
		{
			if (controls.UI_LEFT_P || swipeLeftP)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
				curTime -= 1000;
				holdTime = 0;
			}
			if (controls.UI_RIGHT_P || swipeRightP)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
				curTime += 1000;
				holdTime = 0;
			}

			if (controls.UI_LEFT || controls.UI_RIGHT || swipeHeld)
			{
				holdTime += elapsed;
				if (holdTime > 0.5 && (controls.UI_LEFT || controls.UI_RIGHT))
				{
					curTime += 45000 * elapsed * (controls.UI_LEFT ? -1 : 1);
				}

				if (curTime >= FlxG.sound.music.length)
					curTime -= FlxG.sound.music.length;
				else if (curTime < 0)
					curTime += FlxG.sound.music.length;
				updateSkipTimeText();
			}
		}

		if (controls.ACCEPT)
			onAccept(daSelected);
	}

	#if TOUCH_CONTROLS_ALLOWED
	function entryAt(touch:FlxTouch):Int
	{
		var point:FlxPoint = touch.getWorldPosition(cameras[0]);
		var found:Int = -1;
		for (i in 0...menuGroup.members.length)
		{
			var item:VSliceBoldText = menuGroup.members[i];
			if (point.x >= item.x - 30
				&& point.x <= item.x + Math.max(item.width, 340)
				&& point.y >= item.y - 8
				&& point.y <= item.y + item.height + 8)
			{
				found = i;
				break;
			}
		}
		point.put();
		return found;
	}

	function handleTouchInputs():Void
	{
		if (cantUnpause > 0 || menuGroup.members.length == 0)
			return;

		for (touch in FlxG.touches.list)
		{
			if (touch.justPressed)
			{
				var hit:Int = entryAt(touch);
				if (hit < 0)
					continue;

				if (hit != curSelected)
				{
					setSelection(hit);
					HapticUtil.vibrate(0, 0.01, 0.5);
					tapIndex = -1;
				}
				else
				{
					tapIndex = hit;
					tapId = touch.touchPointID;
					tapX = touch.screenX;
					tapY = touch.screenY;
				}
			}
			else if (touch.justReleased && tapIndex >= 0 && touch.touchPointID == tapId)
			{
				var moved:Float = Math.abs(touch.screenX - tapX) + Math.abs(touch.screenY - tapY);
				var hit:Int = entryAt(touch);
				var confirmed:Int = tapIndex;
				tapIndex = -1;
				if (moved < 30 && hit == confirmed && confirmed == curSelected)
				{
					HapticUtil.vibrate(0, 0.05, 1);
					onAccept(menuItems[curSelected]);
					return;
				}
			}
		}
	}
	#end

	function onAccept(selectedOption:String)
	{
		if (cantUnpause <= 0)
		{
			if (menuItems == difficultyChoices)
			{
				var songLowercase:String = Paths.formatToSongPath(PlayState.SONG.song);
				var useErect = FreeplayMeta.getMeta(songLowercase).allowErectVariants;
				if (useErect)
				{
					var curDiffText = selectedOption;
					if (songLowercase.endsWith("-erect") && curDiffText != "Erect" && curDiffText != "Nightmare")
					{
						songLowercase = songLowercase.substring(0, songLowercase.length - "-erect".length);
					}
					else if (!songLowercase.endsWith("-erect") && (curDiffText == "Erect" || curDiffText == "Nightmare"))
					{
						songLowercase = songLowercase + "-erect";
					}
				}
				var poop:String = Highscore.formatSong(songLowercase, curSelected);
				try
				{
					if (menuItems.length - 1 != curSelected && difficultyChoices.contains(selectedOption))
					{
						Song.loadFromJson(poop, songLowercase);
						PlayState.storyDifficulty = curSelected;
						MusicBeatState.resetState();
						FlxG.sound.music.volume = 0;
						PlayState.changedDifficulty = true;
						PlayState.chartingMode = false;
						return;
					}
				}
				catch (e:haxe.Exception)
				{
					trace('ERROR! ${e.message}');

					var errorStr:String = e.message;
					if (errorStr.startsWith('[lime.utils.Assets] ERROR:'))
						errorStr = 'Missing file: ' + errorStr.substring(errorStr.indexOf(songLowercase), errorStr.length - 1);
					else
						errorStr += '\n\n' + e.stack;

					missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
					missingText.screenCenter(Y);
					missingText.visible = true;
					missingTextBG.visible = true;
					FlxG.sound.play(Paths.sound('cancelMenu'));

					return;
				}

				menuItems = computeMenu();
				regenMenu();
			}

			switch (selectedOption)
			{
				case "Resume":
					CacheSystem.clearUnusedMemory();
					specialAction = RESUME;
					close();
				case 'Change Difficulty':
					menuItems = difficultyChoices;
					regenMenu();
				case 'Enable Practice Mode':
					PlayState.instance.practiceMode = true;
					PlayState.changedDifficulty = true;
					refreshAfterModeChange();
				case 'Toggle Practice Mode':
					PlayState.instance.practiceMode = !PlayState.instance.practiceMode;
					PlayState.changedDifficulty = true;
					refreshAfterModeChange();
				case "Restart Song":
					restartSong();
				case 'Chart Editor':
					PlayState.instance.openChartEditor();
				case "Leave Charting Mode":
					restartSong();
					PlayState.chartingMode = false;
				case 'Skip Time':
					if (curTime < Conductor.songPosition)
					{
						PlayState.startOnTime = curTime;
						restartSong(true);
					}
					else
					{
						if (curTime != Conductor.songPosition)
						{
							PlayState.instance.clearNotesBefore(curTime);
							PlayState.instance.setSongTime(curTime);
						}
						close();
					}
				case 'End Song':
					close();
					PlayState.instance.notes.clear();
					PlayState.instance.unspawnNotes = [];
					PlayState.instance.finishSong(true);
				case 'Toggle Botplay':
					PlayState.instance.cpuControlled = !PlayState.instance.cpuControlled;
					PlayState.changedDifficulty = true;
					PlayState.instance.botplayTxt.visible = PlayState.instance.cpuControlled;
					PlayState.instance.botplayTxt.alpha = 1;
					PlayState.instance.botplaySine = 0;
				case 'Options':
					PlayState.instance.paused = true;
					PlayState.instance.vocals.volume = 0;
					PlayState.instance.canResync = false;
					MusicBeatState.switchState(new OptionsState());
					if (ClientPrefs.data.pauseMusic != 'None')
					{
						FlxG.sound.playMusic(Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic)), pauseMusic.volume);
						FlxTween.tween(FlxG.sound.music, {volume: 1}, 0.8);
						FlxG.sound.music.time = pauseMusic.time;
					}
					OptionsState.onPlayState = true;
				case "Exit to menu":
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
					PlayState.deathCounter = 0;
					PlayState.seenCutscene = false;

					PlayState.instance.canResync = false;
					if (PlayState.isStoryMode)
					{
						PlayState.storyPlaylist = [];
						openSubState(new StickerSubState(null, (sticker) -> new StoryMenuState(sticker)));
					}
					else
					{
						openSubState(new StickerSubState(null, (sticker) -> FreeplayState.build(null, sticker)));
					}
					PlayState.changedDifficulty = false;
					PlayState.chartingMode = false;
					FlxG.camera.followLerp = 0;
				default:
					if (selectedOption == cutscene_skipTxt)
					{
						specialAction = SKIP;
						close();
					}
					else if (selectedOption == cutscene_resetTxt)
					{
						if (cutscene_hardReset)
							restartSong();
						else
						{
							specialAction = RESTART;
							close();
						}
					}
			}
		}
	}

	function refreshAfterModeChange():Void
	{
		updateMetadataText();
		layoutMetadata(metadataShown);
		menuItems = computeMenu();
		regenMenu();
	}

	public static function restartSong(noTrans:Bool = false)
	{
		PlayState.instance.paused = true;
		FlxG.sound.music.volume = 0;
		PlayState.instance.vocals.volume = 0;

		if (noTrans)
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
		}
		MusicBeatState.resetState();
	}

	override function destroy()
	{
		controls.isInSubstate = false;
		dataFadeTimer.cancel();
		dataFadeTimer.destroy();
		hapticTimer.cancel();
		hapticTimer.destroy();
		FlxTween.cancelTweensOf(pauseMusic);
		FlxTween.cancelTweensOf(background);
		#if TOUCH_CONTROLS_ALLOWED
		FlxTween.cancelTweensOf(pauseButton);
		FlxTween.cancelTweensOf(pauseCircle);
		FlxTween.cancelTweensOf(pauseCircle.scale);
		#end
		for (text in metadata.members)
			FlxTween.cancelTweensOf(text);
		for (item in menuGroup.members)
			FlxTween.cancelTweensOf(item);
		pauseMusic.destroy();
		super.destroy();
	}

	function moveSelection(delta:Int):Void
	{
		if (menuItems.length == 0)
			return;
		setSelection(FlxMath.wrap(curSelected + delta, 0, menuItems.length - 1));
	}

	function setSelection(index:Int):Void
	{
		var previous:Int = curSelected;
		curSelected = index;
		if (curSelected != previous)
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		for (num => item in menuGroup.members)
		{
			var isCurrent:Bool = num == curSelected;
			item.alpha = isCurrent ? 1 : 0.6;
			if (isCurrent && curSelected != previous)
			{
				FlxTween.cancelTweensOf(item);
				item.x = baseX + 15;
				FlxTween.tween(item, {x: baseX}, 0.2, {ease: FlxEase.backInOut});
			}
			if (isCurrent && item == skipTimeTracker)
			{
				curTime = Math.max(0, Conductor.songPosition);
				updateSkipTimeText();
			}
		}
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function regenMenu():Void
	{
		deleteSkipTimeText();
		while (menuGroup.members.length > 0)
		{
			var old:VSliceBoldText = menuGroup.members[0];
			FlxTween.cancelTweensOf(old);
			menuGroup.remove(old, true);
			old.destroy();
		}

		var count:Int = menuItems.length;
		var limit:Float = FlxG.height - ENTRY_BOTTOM_MARGIN;
		var startY:Float = ENTRY_START_Y;
		var step:Float = ENTRY_STEP;
		var span:Float = Math.max(0, count - 1);
		if (startY + step * span + ENTRY_HEIGHT > limit)
			startY = Math.max(ENTRY_MIN_START_Y, limit - ENTRY_HEIGHT - step * span);
		if (startY + step * span + ENTRY_HEIGHT > limit && span > 0)
			step = (limit - ENTRY_HEIGHT - startY) / span;
		var textScale:Float = ENTRY_TEXT_SCALE * Math.min(1, step / ENTRY_FULL_STEP);
		var maxWidth:Float = FlxG.width - baseX - 60;

		for (num => str in menuItems)
		{
			var item:VSliceBoldText = new PauseBoldText(baseX - 40, startY + step * num, Language.getPhrase('pause_$str', str), textScale);
			item.scrollFactor.set();
			item.fitTo(maxWidth * (str == 'Skip Time' ? 0.5 : 1));
			item.alpha = 0.6;
			menuGroup.add(item);
			FlxTween.tween(item, {x: baseX}, 0.4 * (num + 1), {ease: FlxEase.expoOut});

			if (str == 'Skip Time')
			{
				skipTimeText = new FlxText(0, 0, 0, '', 48);
				skipTimeText.setFormat(Paths.font("vcr.ttf"), 48, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				skipTimeText.scrollFactor.set();
				skipTimeText.borderSize = 2;
				skipTimeTracker = item;
				add(skipTimeText);

				updateSkipTextStuff();
				updateSkipTimeText();
			}
		}
		curSelected = 0;
		setSelection(0);
	}

	function deleteSkipTimeText()
	{
		if (skipTimeText != null)
		{
			skipTimeText.kill();
			remove(skipTimeText);
			skipTimeText.destroy();
		}
		skipTimeText = null;
		skipTimeTracker = null;
	}

	function updateSkipTextStuff()
	{
		if (skipTimeText == null || skipTimeTracker == null)
			return;

		skipTimeText.x = skipTimeTracker.x + skipTimeTracker.width + 40;
		skipTimeText.y = skipTimeTracker.y + (skipTimeTracker.height - skipTimeText.height) / 2;
		skipTimeText.visible = (skipTimeTracker.alpha >= 1);
	}

	function updateSkipTimeText()
		skipTimeText.text = FlxStringUtil.formatTime(Math.max(0, Math.floor(curTime / 1000)), false)
			+ ' / '
			+ FlxStringUtil.formatTime(Math.max(0, Math.floor(FlxG.sound.music.length / 1000)), false);
}

enum PauseSpecialAction
{
	NOTHING;
	RESTART;
	SKIP;
	RESUME;
}

enum PauseType
{
	VIDEO;
	CUTSCENE;
	DIALOGUE;
}
