package mikolka.vslice.ui.quickpanel;

import flixel.FlxG;
import flixel.FlxState;
import flixel.addons.transition.FlxTransitionableState;
import flixel.group.FlxGroup;
import mikolka.vslice.ui.mods.ModSelectState;
import mikolka.vslice.freeplay.FreeplayState;
import mikolka.vslice.ui.quickpanel.QuickPanelGroup;
import mikolka.vslice.ui.quickpanel.QuickPanelGroup.PanelBlockerSubState;

class QuickPanelPlugin extends FlxGroup
{
  static final ALLOWED_STATES:Array<String> = [
    'mikolka.vslice.ui.MainMenuState',
    'mikolka.vslice.ui.StoryMenuState',
    'states.CreditsState',
    'states.AchievementsMenuState',
    'options.OptionsState'
  ];

  static var instance:Null<QuickPanelPlugin> = null;

  public static var enabled:Bool = true;

  var panelState:Null<QuickPanelState> = null;
  var hostState:Null<FlxState> = null;
  var hintTimer:Float = 0;
  var shouldShowHint:Bool = false;

  public function new()
  {
    super();
    shouldShowHint = FlxG.save.data.quickPanelHintSeen != true;
  }

  public static function initialize():Void
  {
    if (instance != null) return;

    instance = new QuickPanelPlugin();
    FlxG.plugins.drawOnTop = true;
    FlxG.plugins.addPlugin(instance);
  }

  public static function openFreeplay():Void
  {
    var host:Null<MusicBeatState> = Std.isOfType(FlxG.state, MusicBeatState) ? cast FlxG.state : null;
    if (host == null) return;

    if (instance != null) instance.removePanel();

    host.persistentDraw = true;
    host.persistentUpdate = false;
    FlxTransitionableState.skipNextTransIn = true;
    FlxTransitionableState.skipNextTransOut = true;

    FreeplayState.openFrom(host);
  }

  public static function openMods():Void
  {
    if (instance != null && instance.panelState != null && FlxG.sound.music != null)
    {
      FlxG.sound.music.volume = instance.panelState.panel.rememberedVolume;
    }

    MusicBeatState.switchState(new ModSelectState());
  }

  static function isAllowedState(state:FlxState):Bool
  {
    if (state == null) return false;
    if (!ALLOWED_STATES.contains(Type.getClassName(Type.getClass(state)))) return false;

    var sub:Null<FlxState> = state.subState;
    while (sub != null)
    {
      if (!Std.isOfType(sub, PanelBlockerSubState)) return false;
      sub = sub.subState;
    }

    return true;
  }

  function addPanel():Void
  {
    if (panelState != null) return;

    panelState = new QuickPanelState();
    add(panelState);
    panelState.create();
  }

  function removePanel():Void
  {
    if (panelState == null) return;

    panelState.panel.releaseBlocker();
    remove(panelState, true);
    panelState.destroy();
    panelState = null;
  }

  override function update(elapsed:Float):Void
  {
    if (hostState != FlxG.state)
    {
      removePanel();
      hostState = FlxG.state;
    }

    var wanted:Bool = enabled && isAllowedState(FlxG.state);

    if (wanted && panelState == null) addPanel();
    else if (!wanted && panelState != null) removePanel();

    super.update(elapsed);

    if (shouldShowHint && panelState != null && panelState.panel != null)
    {
      hintTimer += elapsed;
      if (hintTimer > 3 && panelState.panel.curState != PanelState.OPEN)
      {
        hintTimer = 0;
        shouldShowHint = false;
        FlxG.save.data.quickPanelHintSeen = true;
        FlxG.save.flush();
        panelState.panel.inactivityTimer = -1;
      }
    }
  }

  override function destroy():Void
  {
    removePanel();
    if (instance == this) instance = null;
    super.destroy();
  }
}
