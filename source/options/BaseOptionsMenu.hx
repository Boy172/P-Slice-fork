package options;

import mikolka.funkin.custom.mobile.MobileScaleMode;
import mobile.objects.TouchZone;
import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.gamepad.FlxGamepadManager;
import objects.CheckboxThingie;
import objects.AttachedText;
import options.Option;
import backend.InputFormatter;
import mobile.options.MobileOptionsSubState;
import mikolka.vslice.components.FunkinBackButton;
import mikolka.vslice.components.SwipeValueInput;
import mikolka.vslice.components.VSliceBoldText;
import mikolka.vslice.components.PreferenceCheckbox;
import mikolka.funkin.AtlasText;
import flixel.FlxObject;

class BaseOptionsMenu extends MusicBeatSubstate
{
	private var curOption:Option = null;
	private var curSelected:Int = 0;
	private var curSelectedPartial:Float = 0;
	private var optionsArray:Array<Option>;

	private var grpOptions:FlxTypedGroup<VSliceBoldText>;
	private var checkboxGroup:FlxTypedGroup<PreferenceCheckbox>;
	private var grpTexts:FlxTypedGroup<FlxSprite>;

	var menuCam:FlxCamera;
	var hudCam:FlxCamera;
	var camFollow:FlxObject;
	#if TOUCH_CONTROLS_ALLOWED
	var tapZone:TouchZone;
	#end

	private var descBox:FlxSprite;
	private var descText:FlxText;

	public var title:String;
	public var rpcTitle:String;

	public var bg:FlxSprite;

	var swipe:SwipeValueInput;
	var backButton:FunkinBackButton;
	var closing:Bool = false;

	public function new()
	{
		controls.isInSubstate = true;

		super();

		swipe = new SwipeValueInput();

		if (title == null)
			title = 'Options';
		if (rpcTitle == null)
			rpcTitle = 'Options Menu';

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(rpcTitle, null);
		#end

		for (customOption in CustomSettings.optionsFor(Type.getClassName(Type.getClass(this))))
			addOption(customOption);

		menuCam = new FlxCamera();
		menuCam.bgColor.alpha = 0;
		FlxG.cameras.add(menuCam, false);

		hudCam = new FlxCamera();
		hudCam.bgColor.alpha = 0;
		FlxG.cameras.add(hudCam, false);

		bg = OptionsState.createBackground();
		add(bg);

		grpOptions = new FlxTypedGroup<VSliceBoldText>();
		grpOptions.cameras = [menuCam];
		add(grpOptions);

		grpTexts = new FlxTypedGroup<FlxSprite>();
		grpTexts.cameras = [menuCam];
		add(grpTexts);

		checkboxGroup = new FlxTypedGroup<PreferenceCheckbox>();
		checkboxGroup.cameras = [menuCam];
		add(checkboxGroup);

		descBox = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		descBox.alpha = 0.6;
		descBox.cameras = [hudCam];
		add(descBox);

		descText = new FlxText(0, 0, 1180, "", 32);
		descText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		descText.scrollFactor.set();
		descText.borderSize = 3;
		descText.cameras = [hudCam];
		add(descText);

		var notch:Float = MobileScaleMode.gameNotchSize.x;
		for (i in 0...optionsArray.length)
		{
			var optionText:VSliceBoldText = new VSliceBoldText(notch + 120, 120 * i + 30, optionsArray[i].name);
			grpOptions.add(optionText);

			if (optionsArray[i].type == BOOL)
			{
				var checkbox:PreferenceCheckbox = new PreferenceCheckbox(notch, 120 * i, Std.string(optionsArray[i].getValue()) == 'true');
				checkbox.ID = i;
				checkboxGroup.add(checkbox);
			}
			else
			{
				var valueText:FlxSprite;
				if (optionsArray[i].type == KEYBIND)
				{
					var bindText:AttachedText = new AttachedText('' + optionsArray[i].getValue(), 0);
					valueText = bindText;
				}
				else
					valueText = new AtlasText(notch + 15, 120 * i + 30, '' + optionsArray[i].getValue(), AtlasFont.DEFAULT);

				valueText.ID = i;
				grpTexts.add(valueText);
				optionsArray[i].child = valueText;
			}
			updateTextFrom(optionsArray[i]);
		}

		camFollow = new FlxObject(FlxG.width / 2, 0, 140, 70);
		menuCam.follow(camFollow, null, 0.085);
		menuCam.deadzone.set(0, 160, menuCam.width, menuCam.height - 320);
		menuCam.minScrollY = 0;

		changeSelection(0, true);
		reloadCheckboxes();
		layoutRows();
		menuCam.snapToTarget();

		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad('LEFT_FULL', 'A_B_C');

		tapZone = new TouchZone(85, 300, 1070, 100, FlxColor.PURPLE);

		var scroll = new ScrollableObject(-0.008, 100, 0, FlxG.width - 200, FlxG.height, tapZone);
		scroll.onPartialScroll.add(delta ->
		{
			if (!swipe.horizontal)
				changeSelection(delta, false);
		});
		scroll.onFullScrollSnap.add(() -> changeSelection(0, true));
		scroll.onTap.add(() ->
		{
			if (!swipe.horizontal)
				onAcceptPress();
		});
		add(scroll);
		add(tapZone);

		setBackTouchButton(false);
		backButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, () -> closeMenu(false), 1.0);
		backButton.cameras = [hudCam];
		add(backButton);
		#end
	}

	function layoutRows():Void
	{
		var notch:Float = MobileScaleMode.gameNotchSize.x;
		for (i in 0...optionsArray.length)
		{
			var name:VSliceBoldText = grpOptions.members[i];
			var offset:Float = (i == curSelected) ? 150 : 120;
			var child:FlxSprite = cast optionsArray[i].child;
			if (optionsArray[i].type != BOOL && child != null)
			{
				offset += child.width - 75;
				child.x = notch + 15;
				child.y = name.y;
			}
			name.x = notch + offset;
		}

		if (grpOptions.members[curSelected] != null)
			camFollow.y = grpOptions.members[curSelected].y;

		#if TOUCH_CONTROLS_ALLOWED
		var selected:VSliceBoldText = grpOptions.members[curSelected];
		if (tapZone != null && selected != null)
		{
			tapZone.x = (FlxG.width - tapZone.width) / 2;
			tapZone.y = selected.y - menuCam.scroll.y + (selected.height - tapZone.height) / 2;
		}
		#end
	}

	override function destroy()
	{
		if (menuCam != null)
			FlxG.cameras.remove(menuCam);
		if (hudCam != null)
			FlxG.cameras.remove(hudCam);
		super.destroy();
	}

	function setBackTouchButton(show:Bool)
	{
		#if TOUCH_CONTROLS_ALLOWED
		if (touchPad != null && touchPad.buttonB != null)
			touchPad.buttonB.visible = touchPad.buttonB.active = show;
		#end
	}

	function closeMenu(playSound:Bool)
	{
		if (closing)
			return;
		closing = true;
		close();
		if (playSound)
			FlxG.sound.play(Paths.sound('cancelMenu'));
	}

	function configureSwipe()
	{
		if (swipe == null || curOption == null)
			return;

		switch (curOption.type)
		{
			case INT, FLOAT, PERCENT:
				var span:Float = (curOption.maxValue : Float) - (curOption.minValue : Float);
				var change:Float = curOption.changeValue;
				swipe.configure(change > 0 ? span / change : 0, false);
			case STRING:
				swipe.configure(0, true);
			default:
		}
	}

	public function addOption(option:Option)
	{
		if (optionsArray == null || optionsArray.length < 1)
			optionsArray = [];
		optionsArray.push(option);
		return option;
	}

	var nextAccept:Int = 5;
	var holdTime:Float = 0;
	var holdValue:Float = 0;

	var bindingKey:Bool = false;
	var holdingEsc:Float = 0;
	var bindingBlack:FlxSprite;
	var bindingText:Alphabet;
	var bindingText2:Alphabet;

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		layoutRows();

		swipe.enabled = !bindingKey && !closing;
		swipe.update(elapsed);

		if (bindingKey)
		{
			bindingKeyUpdate(elapsed);
			return;
		}

		if (controls.UI_UP_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(-1,true);
		}
		if (controls.UI_DOWN_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(1,true);
		}

		if (controls.BACK)
			closeMenu(true);

		if (nextAccept <= 0)
		{
			switch (curOption.type)
			{
				case BOOL | KEYBIND:
					if (controls.ACCEPT)
						onAcceptPress();
				default:
					var uiLeft:Bool = controls.UI_LEFT || swipe.left;
					var uiRight:Bool = controls.UI_RIGHT || swipe.right;
					var uiLeftP:Bool = controls.UI_LEFT_P || swipe.leftP;
					var uiRightP:Bool = controls.UI_RIGHT_P || swipe.rightP;
					if (uiLeft || uiRight)
					{
						var pressed = (uiLeftP || uiRightP);
						if (holdTime > 0.5 || pressed)
						{
							if (pressed)
							{
								var add:Dynamic = null;
								if (curOption.type != STRING)
									add = uiLeft ? -curOption.changeValue : curOption.changeValue;

								switch (curOption.type)
								{
									case INT, FLOAT, PERCENT:
										holdValue = curOption.getValue() + add;
										if (holdValue < curOption.minValue)
											holdValue = curOption.minValue;
										else if (holdValue > curOption.maxValue)
											holdValue = curOption.maxValue;

										if (curOption.type == INT)
										{
											holdValue = Math.round(holdValue);
											curOption.setValue(holdValue);
										}
										else
										{
											holdValue = FlxMath.roundDecimal(holdValue, curOption.decimals);
											curOption.setValue(holdValue);
										}

									case STRING:
										var num:Int = curOption.curOption; // lol
										if (uiLeftP)
											--num;
										else
											num++;

										if (num < 0)
											num = curOption.options.length - 1;
										else if (num >= curOption.options.length)
											num = 0;

										curOption.curOption = num;
										curOption.setValue(curOption.options[num]);

									default:
								}
								updateTextFrom(curOption);
								curOption.change();
								FlxG.sound.play(Paths.sound('scrollMenu'));
							}
							else if (curOption.type != STRING)
							{
								holdValue += curOption.scrollSpeed * elapsed * (uiLeft ? -1 : 1);
								if (holdValue < curOption.minValue)
									holdValue = curOption.minValue;
								else if (holdValue > curOption.maxValue)
									holdValue = curOption.maxValue;

								switch (curOption.type)
								{
									case INT:
										curOption.setValue(Math.round(holdValue));

									case PERCENT:
										curOption.setValue(FlxMath.roundDecimal(holdValue, curOption.decimals));

									default:
								}
								updateTextFrom(curOption);
								curOption.change();
							}
						}

						if (curOption.type != STRING)
							holdTime += elapsed;
					}
					else if (controls.UI_LEFT_R || controls.UI_RIGHT_R || swipe.leftR || swipe.rightR)
					{
						if (holdTime > 0.5)
							FlxG.sound.play(Paths.sound('scrollMenu'));
						holdTime = 0;
					}
			}

			if (controls.RESET #if TOUCH_CONTROLS_ALLOWED || touchPad.buttonC.justPressed #end)
			{
				var leOption:Option = optionsArray[curSelected];
				if (leOption.type != KEYBIND)
				{
					leOption.setValue(leOption.defaultValue);
					if (leOption.type != BOOL)
					{
						if (leOption.type == STRING)
							leOption.curOption = leOption.options.indexOf(leOption.getValue());
						updateTextFrom(leOption);
					}
				}
				else
				{
					leOption.setValue(!Controls.instance.controllerMode ? leOption.defaultKeys.keyboard : leOption.defaultKeys.gamepad);
					updateBind(leOption);
				}
				leOption.change();
				FlxG.sound.play(Paths.sound('cancelMenu'));
				reloadCheckboxes();
			}
		}

		if (nextAccept > 0)
		{
			nextAccept -= 1;
		}
	}

	function onAcceptPress()
	{
		switch (curOption.type)
		{
			case BOOL:
				FlxG.sound.play(Paths.sound('scrollMenu'));
				curOption.setValue((curOption.getValue() == true) ? false : true);
				curOption.change();
				reloadCheckboxes();

			case KEYBIND:
				bindingBlack = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
				bindingBlack.scale.set(FlxG.width, FlxG.height);
				bindingBlack.updateHitbox();
				bindingBlack.alpha = 0;
				bindingBlack.cameras = [hudCam];
				FlxTween.tween(bindingBlack, {alpha: 0.6}, 0.35, {ease: FlxEase.linear});
				add(bindingBlack);

				bindingText = new Alphabet(FlxG.width / 2, 160, Language.getPhrase('controls_rebinding', 'Rebinding {1}', [curOption.name]), false);
				bindingText.alignment = CENTERED;
				bindingText.cameras = [hudCam];
				add(bindingText);

				final escape:String = (controls.mobileC) ? "B" : "ESC";
				final backspace:String = (controls.mobileC) ? "C" : "Backspace";

				bindingText2 = new Alphabet(FlxG.width / 2, 340,
					Language.getPhrase('controls_rebinding2', 'Hold {1} to Cancel\nHold {2} to Delete', [escape, backspace]), true);
				bindingText2.alignment = CENTERED;
				bindingText2.cameras = [hudCam];
				add(bindingText2);

				bindingKey = true;
				setBackTouchButton(true);
				holdingEsc = 0;
				ClientPrefs.toggleVolumeKeys(false);
				FlxG.sound.play(Paths.sound('scrollMenu'));
			default:
				return;
		}
	}

	function bindingKeyUpdate(elapsed:Float)
	{
		if (#if TOUCH_CONTROLS_ALLOWED touchPad.buttonB.pressed || #end FlxG.keys.pressed.ESCAPE || FlxG.gamepads.anyPressed(B))
		{
			holdingEsc += elapsed;
			if (holdingEsc > 0.5)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				closeBinding();
			}
		}
		else if (#if TOUCH_CONTROLS_ALLOWED touchPad.buttonC.pressed || #end FlxG.keys.pressed.BACKSPACE || FlxG.gamepads.anyPressed(BACK))
		{
			holdingEsc += elapsed;
			if (holdingEsc > 0.5)
			{
				if (!controls.controllerMode)
					curOption.keys.keyboard = NONE;
				else
					curOption.keys.gamepad = NONE;
				updateBind(!controls.controllerMode ? InputFormatter.getKeyName(NONE) : InputFormatter.getGamepadName(NONE));
				FlxG.sound.play(Paths.sound('cancelMenu'));
				closeBinding();
			}
		}
		else
		{
			holdingEsc = 0;
			var changed:Bool = false;
			if (!controls.controllerMode)
			{
				if (FlxG.keys.justPressed.ANY || FlxG.keys.justReleased.ANY)
				{
					var keyPressed:FlxKey = cast(FlxG.keys.firstJustPressed(), FlxKey);
					var keyReleased:FlxKey = cast(FlxG.keys.firstJustReleased(), FlxKey);

					if (keyPressed != NONE && keyPressed != ESCAPE && keyPressed != BACKSPACE)
					{
						changed = true;
						curOption.keys.keyboard = keyPressed;
					}
					else if (keyReleased != NONE && (keyReleased == ESCAPE || keyReleased == BACKSPACE))
					{
						changed = true;
						curOption.keys.keyboard = keyReleased;
					}
				}
			}
			else if (FlxG.gamepads.anyJustPressed(ANY)
				|| FlxG.gamepads.anyJustPressed(LEFT_TRIGGER)
				|| FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER)
				|| FlxG.gamepads.anyJustReleased(ANY))
			{
				var keyPressed:FlxGamepadInputID = NONE;
				var keyReleased:FlxGamepadInputID = NONE;
				if (FlxG.gamepads.anyJustPressed(LEFT_TRIGGER))
					keyPressed = LEFT_TRIGGER; // it wasnt working for some reason
				else if (FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER))
					keyPressed = RIGHT_TRIGGER; // it wasnt working for some reason
				else
				{
					for (i in 0...FlxG.gamepads.numActiveGamepads)
					{
						var gamepad:FlxGamepad = FlxG.gamepads.getByID(i);
						if (gamepad != null)
						{
							keyPressed = gamepad.firstJustPressedID();
							keyReleased = gamepad.firstJustReleasedID();
							if (keyPressed != NONE || keyReleased != NONE)
								break;
						}
					}
				}

				if (keyPressed != NONE && keyPressed != FlxGamepadInputID.BACK && keyPressed != FlxGamepadInputID.B)
				{
					changed = true;
					curOption.keys.gamepad = keyPressed;
				}
				else if (keyReleased != NONE && (keyReleased == FlxGamepadInputID.BACK || keyReleased == FlxGamepadInputID.B))
				{
					changed = true;
					curOption.keys.gamepad = keyReleased;
				}
			}

			if (changed)
			{
				var key:String = null;
				if (!controls.controllerMode)
				{
					if (curOption.keys.keyboard == null)
						curOption.keys.keyboard = 'NONE';
					curOption.setValue(curOption.keys.keyboard);
					key = InputFormatter.getKeyName(FlxKey.fromString(curOption.keys.keyboard));
				}
				else
				{
					if (curOption.keys.gamepad == null)
						curOption.keys.gamepad = 'NONE';
					curOption.setValue(curOption.keys.gamepad);
					key = InputFormatter.getGamepadName(FlxGamepadInputID.fromString(curOption.keys.gamepad));
				}
				updateBind(key);
				FlxG.sound.play(Paths.sound('confirmMenu'));
				closeBinding();
			}
		}
	}

	final MAX_KEYBIND_WIDTH = 320;

	function updateBind(?text:String = null, ?option:Option = null)
	{
		if (option == null)
			option = curOption;
		if (text == null)
		{
			text = option.getValue();
			if (text == null)
				text = 'NONE';

			if (!controls.controllerMode)
				text = InputFormatter.getKeyName(FlxKey.fromString(text));
			else
				text = InputFormatter.getGamepadName(FlxGamepadInputID.fromString(text));
		}

		var bind:AttachedText = cast option.child;
		var attach:AttachedText = new AttachedText(text, bind.offsetX);
		attach.sprTracker = bind.sprTracker;
		attach.copyAlpha = true;
		attach.ID = bind.ID;
		playstationCheck(attach);
		attach.scaleX = Math.min(1, MAX_KEYBIND_WIDTH / attach.width);
		attach.x = bind.x;
		attach.y = bind.y;

		option.child = attach;
		grpTexts.insert(grpTexts.members.indexOf(bind), attach);
		grpTexts.remove(bind);
		bind.destroy();
	}

	function playstationCheck(alpha:Alphabet)
	{
		if (!controls.controllerMode)
			return;

		var gamepad:FlxGamepad = FlxG.gamepads.firstActive;
		var model:FlxGamepadModel = gamepad != null ? gamepad.detectedModel : UNKNOWN;
		var letter = alpha.letters[0];
		if (model == PS4)
		{
			switch (alpha.text)
			{
				case '[', ']': // Square and Triangle respectively
					letter.image = 'alphabet_playstation';
					letter.updateHitbox();

					letter.offset.x += 4;
					letter.offset.y -= 5;
			}
		}
	}

	function closeBinding()
	{
		bindingKey = false;
		setBackTouchButton(false);
		bindingBlack.destroy();
		remove(bindingBlack);

		bindingText.destroy();
		remove(bindingText);

		bindingText2.destroy();
		remove(bindingText2);
		ClientPrefs.toggleVolumeKeys(true);
	}

	function updateTextFrom(option:Option)
	{
		if (option.type == KEYBIND)
		{
			updateBind(option);
			return;
		}

		var text:String = option.displayFormat;
		var val:Dynamic = option.getValue();
		if (option.type == PERCENT)
			val *= 100;
		var def:Dynamic = option.defaultValue;
		if (option.defaultLabel != null && val == def)
			text = option.defaultLabel;
		option.text = text.replace('%v', val).replace('%d', def);
	}

	function changeSelection(delta:Float, usePrecision:Bool = false)
	{
		if (usePrecision)
		{
			curSelected = FlxMath.wrap(curSelected + Std.int(delta), 0, optionsArray.length - 1);
			curSelectedPartial = curSelected;
		}
		else
		{
			curSelectedPartial = FlxMath.bound(curSelectedPartial + delta, 0, optionsArray.length - 1);
			if(curSelected != Math.round(curSelectedPartial)) FlxG.sound.play(Paths.sound('scrollMenu'));
			curSelected = Math.round(curSelectedPartial);
		}
		descText.text = optionsArray[curSelected].description;
		descText.screenCenter();
		descText.y += 270;

		for (num => item in grpOptions.members)
			item.alpha = num == curSelected ? 1 : 0.6;

		descBox.setPosition(descText.x - 10, descText.y - 10);
		descBox.setGraphicSize(Std.int(descText.width + 20), Std.int(descText.height + 25));
		descBox.updateHitbox();

		curOption = optionsArray[curSelected]; // shorter lol
		configureSwipe();
	}

	function reloadCheckboxes()
		for (checkbox in checkboxGroup)
			checkbox.currentValue = Std.string(optionsArray[checkbox.ID].getValue()) == 'true';
}
