package mobile.states;

import flixel.effects.FlxFlicker;
import mikolka.vslice.freeplay.FreeplayState;
import mikolka.vslice.ui.title.TitleState;
import mikolka.funkin.custom.mobile.MobileScaleMode;
import mobile.objects.GridButtons;
import mikolka.vslice.components.FunkinBackButton;
import flixel.FlxBasic;
import mikolka.compatibility.VsliceOptions;
import mobile.objects.grid.*;
#if !LEGACY_PSYCH
#if MODS_ALLOWED
import states.ModsMenuState;
import mikolka.vslice.ui.mods.ModSelectState;
#end
import states.AchievementsMenuState;
import states.CreditsState;
import states.editors.MasterEditorMenu;
#else
import editors.MasterEditorMenu;
#end

@:access(mikolka.vslice.ui.MainMenuState)
class MobileMenuState extends FlxBasic {
    var selectedSomethin:Bool = false;
    
	
    var host:MainMenuState;
	var grid:GridButtons;
	#if TOUCH_CONTROLS_ALLOWED
	var backButton:FunkinBackButton;
	#end
    public function new(host:MainMenuState) {
        super();
        this.host = host;
        host.add(this);
		
        grid = new GridButtons((MobileScaleMode.gameCutoutSize.x/4)+30, 20, 2,Math.floor((MobileScaleMode.gameCutoutSize.x/4)+750));
		host.add(grid);
		grid.onItemSelect.add(s ->{
			FlxG.sound.play(Paths.sound('confirmMenu'));
				FlxTransitionableState.skipNextTransIn = false;
				FlxTransitionableState.skipNextTransOut = false;
				selectedSomethin = true;

				if (VsliceOptions.FLASHBANG)
					FlxFlicker.flicker(host.magenta, 1.1, 0.15, false);
		});
		var storyBtn = grid.makeButton('story_mode', 0, pick('story_mode', () ->
		{
			FlxG.mouse.visible = false;
			MusicBeatState.switchState(new StoryMenuState());
		}));
		storyBtn.selectedOffset.set(10,15);

		grid.makeButton('freeplay', 0, pick('freeplay', () ->
		{
			FlxG.mouse.visible = false;
			host.persistentDraw = true;
			host.persistentUpdate = false;
			// Freeplay has its own custom transition
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;

			host.openSubState(new FreeplayState());
			host.subStateOpened.addOnce(state ->
			{
				grid.revealButtons();
				selectedSomethin = false;
				grid.selectButton();
			});
			if(!host.controls.mobileC) host.subStateClosed.addOnce((x) ->{
				FlxG.mouse.visible = true;
			});
		})).selectedOffset.set(10,20);
		#if MODS_ALLOWED
		grid.makeButton('mods', 0, pick('mods', () ->
		{
			FlxG.mouse.visible = false;
			MusicBeatState.switchState(new ModSelectState());
		}));
		#end
		#if ACHIEVEMENTS_ALLOWED
		grid.makeButton('awards', 1, pick('awards', () ->
		{
			FlxG.mouse.visible = false;
			MusicBeatState.switchState(new AchievementsMenuState());
		})).selectedOffset.set(70,15);
		#end

		grid.makeButton('credits', 1, pick('credits', () ->
		{
			FlxG.mouse.visible = false;
			MusicBeatState.switchState(new CreditsState());
		})).selectedOffset.set(150,10);

		#if !switch
		var donateBtn = new GridTileDonate(grid);
		grid.addButton(donateBtn, 1);
		donateBtn.selectedOffset.set(30,0);
		#end

		var optionsBtn = new OptionsButton(grid, pick('options', () ->
		{
			FlxG.mouse.visible = false;
            host.goToOptions();
		}));
		grid.addButton(optionsBtn,0);
		optionsBtn.setPosition((MobileScaleMode.gameCutoutSize.x/4)+35, FlxG.height - 200);

        #if TOUCH_CONTROLS_ALLOWED
		backButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, goToTitle, 1.0);
		host.add(backButton);
		#end

		host.scripts.call('onCreateGrid', [grid]);

		if(!host.controls.mobileC) {
			FlxG.mouse.visible = true;
			grid.selectButton();
		}
    }

    function pick(name:String, action:() -> Void):() -> Void
    {
        return () ->
        {
            if (host.scripts.call('onSelectItem', [name]))
            {
                grid.revealButtons();
                selectedSomethin = false;
                grid.selectButton();
                return;
            }
            action();
        };
    }

    function goToTitle() {
        if (selectedSomethin) return;
        if (host.scripts.call('onBack')) return;
        selectedSomethin = true;
        FlxG.sound.play(Paths.sound('cancelMenu'));
        MusicBeatState.switchState(new TitleState());
    }

    override function update(elapsed:Float) {
        if (host.subState != null)
            return;

        if (!selectedSomethin)
		{
			final controls = host.controls;

			if (controls.UI_UP_P)
				grid.changeSelection(0, -1);

			if (controls.UI_DOWN_P)
				grid.changeSelection(0, 1);
			if (controls.UI_LEFT_P)
				grid.changeSelection(-1, 0);

			if (controls.UI_RIGHT_P)
				grid.changeSelection(1, 0);

			if (controls.BACK) goToTitle();

			if (controls.ACCEPT) {
				selectedSomethin = true;
				grid.confirmCurrentButton();
			}
			if (#if LEGACY_PSYCH FlxG.keys.anyJustPressed(ClientPrefs.keyBinds.get('debug_1')
				.filter(s -> s != -1)) #else controls.justPressed('debug_1') #end)
			{
				selectedSomethin = true;
				FlxTransitionableState.skipNextTransIn = false;
				FlxTransitionableState.skipNextTransOut = false;
				MusicBeatState.switchState(new MasterEditorMenu());
			}
		}
        super.update(elapsed);
    }
}
