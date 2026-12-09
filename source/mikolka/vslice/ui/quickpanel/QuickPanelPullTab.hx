package mikolka.vslice.ui.quickpanel;

import mikolka.vslice.ui.quickpanel.QuickPanelGroup.PanelState;

class QuickPanelPullTab extends FlxAnimate
{
  public function new(x:Float, y:Float, keyboard:Bool = false)
  {
    super(x, y);
    showPivot = false;
    Paths.loadAnimateAtlas(this, 'quick-panel/${keyboard ? 'tabSquareKeyboard' : 'tabSquare'}');
    loadAnimations();
    anim.onComplete.add(onAnimationFinished);
  }

  function loadAnimations():Void
  {
    anim.addByFrameLabel('idleLeft', 'idleLeft', 24, true);
    anim.addByFrameLabel('idleRight', 'idleRight', 24, true);
    anim.addByFrameLabel('held', 'held', 30, true);
    anim.addByFrameLabel('release', 'release', 30, false);
    anim.addByFrameLabel('pressRight', 'pressRight', 24, false);
    anim.addByFrameLabel('pressLeft', 'pressLeft', 24, false);
  }

  var currentName:String = '';

  public function playAnimation(name:String):Void
  {
    currentName = name;
    anim.play(name);
  }

  public function press(state:PanelState)
  {
    switch (state)
    {
      case CLOSED:
        playAnimation('pressLeft');
      case OPEN:
        playAnimation('pressRight');
      default:
    }
  }

  public function grab(state:PanelState)
  {
    playAnimation('held');
  }

  public function release(state:PanelState)
  {
    switch (state)
    {
      case OPEN:
        playAnimation('release');
      default:
        playAnimation('idleLeft');
    }
  }

  public function playIdle(state:PanelState)
  {
    switch (state)
    {
      case CLOSED:
        playAnimation('idleLeft');
      case OPENING:
        playAnimation('held');
      case OPEN:
        playAnimation('idleRight');
      default:
    }
  }

  function onAnimationFinished():Void
  {
    switch (currentName)
    {
      case 'release':
        playIdle(OPEN);
      default:
    }
  }
}
