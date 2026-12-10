package mikolka.funkin;

class Constants{
    /**
   * Constant for the number of milliseconds in a second.
   */
  public inline static final MS_PER_SEC:Int = 1000;
  public inline static final DEFAULT_DIFFICULTY:String = 'normal';
  public inline static final DEFAULT_CHARACTER:String = 'bf';
  public inline static final DEFAULT_FREEPLAY_STYLE:String = 'bf';

    /**
   * Default period value for vibration.
   */
  public inline static final DEFAULT_VIBRATION_PERIOD:Float = 0.1;

  /**
   * Default duration value for vibration.
   */
  public inline static final DEFAULT_VIBRATION_DURATION:Float = 0.1;

  /**
   * Min vibration amplitude.
   */
  public inline static final MIN_VIBRATION_AMPLITUDE:Float = 0.25;

  /**
   * Default vibration amplitude.
   */
  public inline static final DEFAULT_VIBRATION_AMPLITUDE:Float = 0.5;

  /**
   * Max vibration amplitude.
   */
  public inline static final MAX_VIBRATION_AMPLITUDE:Float = 1;

  /**
   * Default vibration sharpness.
   */
  public inline static final DEFAULT_VIBRATION_SHARPNESS:Float = 1;

  public inline static final HEALTH_MAX:Float = 2.0;
  public inline static final HEALTH_SICK_BONUS:Float = 1.5 / 100.0 * HEALTH_MAX;
  public inline static final HEALTH_GOOD_BONUS:Float = 0.75 / 100.0 * HEALTH_MAX;
  public inline static final HEALTH_BAD_BONUS:Float = 0.0 / 100.0 * HEALTH_MAX;
  public inline static final HEALTH_SHIT_BONUS:Float = -1.0 / 100.0 * HEALTH_MAX;
  public inline static final HEALTH_HOLD_BONUS_PER_SECOND:Float = 6.0 / 100.0 * HEALTH_MAX;
  public inline static final HEALTH_MISS_PENALTY:Float = -4.0 / 100.0 * HEALTH_MAX;
  public inline static final HEALTH_GHOST_MISS_PENALTY:Float = -4.0 / 100.0 * HEALTH_MAX;

  public inline static final SCORE_GHOST_MISS_PENALTY:Float = -10.0;
  public inline static final SCORE_HOLD_BONUS_PER_SECOND:Float = 250.0;
  public inline static final SCORE_HOLD_DROP_PENALTY_PER_SECOND:Float = -125.0;

  public inline static final JUDGEMENT_SICK_COMBO_BREAK:Bool = false;
  public inline static final JUDGEMENT_GOOD_COMBO_BREAK:Bool = false;
  public inline static final JUDGEMENT_BAD_COMBO_BREAK:Bool = true;
  public inline static final JUDGEMENT_SHIT_COMBO_BREAK:Bool = true;

  public inline static final RANK_PERFECT_THRESHOLD:Float = 1.00;
  public inline static final RANK_EXCELLENT_THRESHOLD:Float = 0.90;
  public inline static final RANK_GREAT_THRESHOLD:Float = 0.80;
  public inline static final RANK_GOOD_THRESHOLD:Float = 0.60;

  public inline static final GHOST_NOTE_ALPHA:Float = 0.5;
  public inline static final GHOST_NOTE_SATURATION:Float = 0.2;
}
