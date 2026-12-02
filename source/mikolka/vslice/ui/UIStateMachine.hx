package mikolka.vslice.ui;

enum UIState
{
	Idle;
	Interacting;
	EnteringMainMenu;
	EnteringFreeplay;
	Exiting;
	Disabled;
}

class UIStateMachine
{
	public var currentState(default, null):UIState = Idle;
	public var previousState(default, null):UIState = Idle;

	var validTransitions:Map<UIState, Array<UIState>>;
	var listeners:Array<(UIState, UIState) -> Void> = [];

	public function new(?transitions:Map<UIState, Array<UIState>>)
	{
		validTransitions = transitions != null ? transitions : defaultTransitions();
	}

	static function defaultTransitions():Map<UIState, Array<UIState>>
	{
		var map:Map<UIState, Array<UIState>> = new Map<UIState, Array<UIState>>();
		map.set(Idle, [Interacting, EnteringMainMenu, EnteringFreeplay, Exiting, Disabled]);
		map.set(Interacting, [Idle, EnteringMainMenu, EnteringFreeplay, Exiting, Disabled]);
		map.set(EnteringMainMenu, [Idle, Exiting, Disabled, Interacting]);
		map.set(EnteringFreeplay, [Idle]);
		map.set(Exiting, [Idle]);
		map.set(Disabled, [Idle]);
		return map;
	}

	public function canTransition(from:UIState, to:UIState):Bool
	{
		if (from != currentState)
			return false;

		var allowed:Array<UIState> = validTransitions.get(from);
		return allowed != null && allowed.indexOf(to) != -1;
	}

	public function transition(newState:UIState):Bool
	{
		if (newState == currentState)
			return true;

		if (!canTransition(currentState, newState))
			return false;

		previousState = currentState;
		currentState = newState;

		for (listener in listeners)
			listener(previousState, currentState);

		return true;
	}

	public function onStateChanged(callback:(UIState, UIState) -> Void):Void
	{
		listeners.push(callback);
	}

	public function reset():Void
	{
		previousState = currentState;
		currentState = Idle;
	}

	public function isState(state:UIState):Bool
	{
		return currentState == state;
	}

	public function canInteract():Bool
	{
		return currentState == Idle || currentState == EnteringMainMenu;
	}
}
