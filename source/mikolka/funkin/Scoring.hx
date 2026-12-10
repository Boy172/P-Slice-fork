package mikolka.funkin;

import mikolka.vslice.results.Tallies.SaveScoreData;
#if LEGACY_PSYCH
import Highscore;
#else
import backend.Highscore; // making exception for this one: identical in both versions
#end
/**
 * Which system to use when scoring and judging notes.
 */
enum abstract ScoringSystem(String)
{
	/**
	 * The scoring system used in versions of the game Week 6 and older.
	 * Scores the player based on judgement, represented by a step function.
	 */
	var LEGACY;

	/**
	 * The scoring system used in Week 7. It has tighter scoring windows than Legacy.
	 * Scores the player based on judgement, represented by a step function.
	 */
	var WEEK7;

	/**
	 * Points Based On Timing scoring system, version 1
	 * Scores the player based on the offset based on timing, represented by a sigmoid function.
	 */
	var PBOT1;
}

/**
 * A static class which holds any functions related to scoring.
 */
class Scoring
{
	public static final PBOT1_MAX_SCORE:Int = 500;
	public static final PBOT1_SCORING_OFFSET:Float = 54.99;
	public static final PBOT1_SCORING_SLOPE:Float = 0.080;
	public static final PBOT1_MIN_SCORE:Float = 9.0;
	public static final PBOT1_MISS_SCORE:Int = -100;
	public static final PBOT1_PERFECT_THRESHOLD:Float = 5.0;
	public static final PBOT1_MISS_THRESHOLD:Float = 160.0;
	public static final PBOT1_SICK_THRESHOLD:Float = 45.0;
	public static final PBOT1_GOOD_THRESHOLD:Float = 90.0;
	public static final PBOT1_BAD_THRESHOLD:Float = 135.0;
	public static final PBOT1_SHIT_THRESHOLD:Float = 160.0;

	public static final LEGACY_HIT_WINDOW:Float = (10 / 60) * 1000;
	public static final LEGACY_SICK_THRESHOLD:Float = 0.2;
	public static final LEGACY_GOOD_THRESHOLD:Float = 0.75;
	public static final LEGACY_BAD_THRESHOLD:Float = 0.9;
	public static final LEGACY_SHIT_THRESHOLD:Float = 1.0;
	public static final LEGACY_SICK_SCORE:Int = 350;
	public static final LEGACY_GOOD_SCORE:Int = 200;
	public static final LEGACY_BAD_SCORE:Int = 100;
	public static final LEGACY_SHIT_SCORE:Int = 50;
	public static final LEGACY_MISS_SCORE:Int = -10;

	public static final WEEK7_HIT_WINDOW:Float = LEGACY_HIT_WINDOW;
	public static final WEEK7_BAD_THRESHOLD:Float = 0.8;
	public static final WEEK7_GOOD_THRESHOLD:Float = 0.55;
	public static final WEEK7_SICK_THRESHOLD:Float = 0.2;
	public static final WEEK7_MISS_SCORE:Int = -10;

	public static function scoreNote(msTiming:Float, scoringSystem:ScoringSystem = PBOT1):Int
	{
		return switch (scoringSystem)
		{
			case LEGACY:
				scoreNoteWindowed(msTiming, LEGACY_HIT_WINDOW, LEGACY_SICK_THRESHOLD, LEGACY_GOOD_THRESHOLD, LEGACY_BAD_THRESHOLD, LEGACY_SHIT_THRESHOLD);
			case WEEK7:
				scoreNoteWindowed(msTiming, WEEK7_HIT_WINDOW, WEEK7_SICK_THRESHOLD, WEEK7_GOOD_THRESHOLD, WEEK7_BAD_THRESHOLD, 1.0);
			case PBOT1:
				scoreNotePBOT1(msTiming);
		}
	}

	public static function judgeNote(msTiming:Float, scoringSystem:ScoringSystem = PBOT1):String
	{
		return switch (scoringSystem)
		{
			case LEGACY:
				judgeNoteWindowed(msTiming, LEGACY_HIT_WINDOW, LEGACY_SICK_THRESHOLD, LEGACY_GOOD_THRESHOLD, LEGACY_BAD_THRESHOLD, LEGACY_SHIT_THRESHOLD);
			case WEEK7:
				judgeNoteWindowed(msTiming, WEEK7_HIT_WINDOW, WEEK7_SICK_THRESHOLD, WEEK7_GOOD_THRESHOLD, WEEK7_BAD_THRESHOLD, 1.0);
			case PBOT1:
				judgeNotePBOT1(msTiming);
		}
	}

	public static function getMissScore(scoringSystem:ScoringSystem = PBOT1):Int
	{
		return switch (scoringSystem)
		{
			case LEGACY:
				LEGACY_MISS_SCORE;
			case WEEK7:
				WEEK7_MISS_SCORE;
			case PBOT1:
				PBOT1_MISS_SCORE;
		}
	}

	static function scoreNotePBOT1(msTiming:Float):Int
	{
		var absTiming:Float = Math.abs(msTiming);
		if (absTiming > PBOT1_MISS_THRESHOLD)
			return PBOT1_MISS_SCORE;
		if (absTiming < PBOT1_PERFECT_THRESHOLD)
			return PBOT1_MAX_SCORE;
		var factor:Float = 1.0 - (1.0 / (1.0 + Math.exp(-PBOT1_SCORING_SLOPE * (absTiming - PBOT1_SCORING_OFFSET))));
		return Std.int(PBOT1_MAX_SCORE * factor + PBOT1_MIN_SCORE);
	}

	static function judgeNotePBOT1(msTiming:Float):String
	{
		var absTiming:Float = Math.abs(msTiming);
		if (absTiming <= PBOT1_SICK_THRESHOLD)
			return 'sick';
		if (absTiming <= PBOT1_GOOD_THRESHOLD)
			return 'good';
		if (absTiming <= PBOT1_BAD_THRESHOLD)
			return 'bad';
		if (absTiming <= PBOT1_SHIT_THRESHOLD)
			return 'shit';
		return 'miss';
	}

	static function scoreNoteWindowed(msTiming:Float, window:Float, sick:Float, good:Float, bad:Float, shit:Float):Int
	{
		var absTiming:Float = Math.abs(msTiming);
		if (absTiming < window * sick)
			return LEGACY_SICK_SCORE;
		if (absTiming < window * good)
			return LEGACY_GOOD_SCORE;
		if (absTiming < window * bad)
			return LEGACY_BAD_SCORE;
		if (absTiming < window * shit)
			return LEGACY_SHIT_SCORE;
		return 0;
	}

	static function judgeNoteWindowed(msTiming:Float, window:Float, sick:Float, good:Float, bad:Float, shit:Float):String
	{
		var absTiming:Float = Math.abs(msTiming);
		if (absTiming <= window * sick)
			return 'sick';
		if (absTiming <= window * good)
			return 'good';
		if (absTiming <= window * bad)
			return 'bad';
		if (absTiming <= window * shit)
			return 'shit';
		return 'miss';
	}

	public static function calculateRankForSong(formattedSngName:String):Null<ScoringRank>
	{
		if (!Highscore.songScores.exists(formattedSngName) || !Highscore.songRating.exists(formattedSngName))
			return null;
		var sngScore = Highscore.songScores.get(formattedSngName);
		var sngCompletion = Highscore.songRating.get(formattedSngName);
		var sngFC = Highscore.songFCState.get(formattedSngName);
		var sngGold = Highscore.songGold.exists(formattedSngName) && Highscore.songGold.get(formattedSngName);
		return Scoring.calculateRankFromData(sngScore, sngCompletion, sngFC, sngGold);
	}

	public static function calculateRankFromData(sngScore:Int, sngCompletion:Float, sngFC:Bool, sngGold:Bool = false):Null<ScoringRank>
	{
		if (sngScore == 0)
			return null;
		if (sngGold)
			return ScoringRank.PERFECT_GOLD;
		if (sngFC || sngCompletion >= Constants.RANK_PERFECT_THRESHOLD)
			return ScoringRank.PERFECT;
		if (sngCompletion >= Constants.RANK_EXCELLENT_THRESHOLD)
			return ScoringRank.EXCELLENT;
		if (sngCompletion >= Constants.RANK_GREAT_THRESHOLD)
			return ScoringRank.GREAT;
		if (sngCompletion >= Constants.RANK_GOOD_THRESHOLD)
			return ScoringRank.GOOD;
		return ScoringRank.SHIT;
	}

	public static function tallyTotal(tallies:SaveScoreData):Int
	{
		return tallies.sick + tallies.good + tallies.bad + tallies.shit + tallies.missed;
	}

	public static function tallyCompletion(?tallies:SaveScoreData):Float
	{
		if (tallies == null)
			return 0.0;
		var total:Int = tallyTotal(tallies);
		if (total == 0)
			return 0.0;
		return Math.max(0, Math.min(1, (tallies.sick + tallies.good - tallies.missed) / total));
	}

	public static function isComboBroken(tallies:SaveScoreData):Bool
	{
		return tallies.missed + tallies.bad + tallies.shit > 0;
	}

	public static function isAllSick(tallies:SaveScoreData):Bool
	{
		var total:Int = tallyTotal(tallies);
		return total > 0 && tallies.sick == total;
	}

	public static function calculateRank(scoreData:Null<SaveScoreData>):Null<ScoringRank>
	{
		if (scoreData == null || tallyTotal(scoreData) == 0)
			return null;
		if (isAllSick(scoreData))
			return ScoringRank.PERFECT_GOLD;
		var completion:Float = tallyCompletion(scoreData);
		if (completion == Constants.RANK_PERFECT_THRESHOLD)
			return ScoringRank.PERFECT;
		if (completion >= Constants.RANK_EXCELLENT_THRESHOLD)
			return ScoringRank.EXCELLENT;
		if (completion >= Constants.RANK_GREAT_THRESHOLD)
			return ScoringRank.GREAT;
		if (completion >= Constants.RANK_GOOD_THRESHOLD)
			return ScoringRank.GOOD;
		return ScoringRank.SHIT;
	}
}

enum abstract ScoringRank(String)
{
	var PERFECT_GOLD;
	var PERFECT;
	var EXCELLENT;
	var GREAT;
	var GOOD;
	var SHIT;

	/**
	 * Converts ScoringRank to an integer value for comparison.
	 * Better ranks should be tied to a higher value.
	 */
	static function getValue(rank:Null<ScoringRank>):Int
	{
		if (rank == null)
			return -1;
		switch (rank)
		{
			case PERFECT_GOLD:
				return 5;
			case PERFECT:
				return 4;
			case EXCELLENT:
				return 3;
			case GREAT:
				return 2;
			case GOOD:
				return 1;
			case SHIT:
				return 0;
			default:
				return -1;
		}
	}

	// Yes, we really need a different function for each comparison operator.
	@:op(A > B) static function compareGT(a:Null<ScoringRank>, b:Null<ScoringRank>):Bool
	{
		if (a != null && b == null)
			return true;
		if (a == null || b == null)
			return false;

		var temp1:Int = getValue(a);
		var temp2:Int = getValue(b);

		return temp1 > temp2;
	}

	@:op(A >= B) static function compareGTEQ(a:Null<ScoringRank>, b:Null<ScoringRank>):Bool
	{
		if (a != null && b == null)
			return true;
		if (a == null || b == null)
			return false;

		var temp1:Int = getValue(a);
		var temp2:Int = getValue(b);

		return temp1 >= temp2;
	}

	@:op(A < B) static function compareLT(a:Null<ScoringRank>, b:Null<ScoringRank>):Bool
	{
		if (a != null && b == null)
			return true;
		if (a == null || b == null)
			return false;

		var temp1:Int = getValue(a);
		var temp2:Int = getValue(b);

		return temp1 < temp2;
	}

	@:op(A <= B) static function compareLTEQ(a:Null<ScoringRank>, b:Null<ScoringRank>):Bool
	{
		if (a != null && b == null)
			return true;
		if (a == null || b == null)
			return false;

		var temp1:Int = getValue(a);
		var temp2:Int = getValue(b);

		return temp1 <= temp2;
	}

	// @:op(A == B) isn't necessary!

	/**
	 * Delay in seconds
	 */
	public function getMusicDelay():Float
	{
		switch (abstract)
		{
			case PERFECT_GOLD | PERFECT:
				// return 2.5;
				return 95 / 24;
			case EXCELLENT:
				return 0;
			case GREAT:
				return 5 / 24;
			case GOOD:
				return 3 / 24;
			case SHIT:
				return 2 / 24;
			default:
				return 3.5;
		}
	}

	public function getBFDelay():Float
	{
		switch (abstract)
		{
			case PERFECT_GOLD | PERFECT:
				// return 2.5;
				return 95 / 24;
			case EXCELLENT:
				return 97 / 24;
			case GREAT:
				return 95 / 24;
			case GOOD:
				return 95 / 24;
			case SHIT:
				return 95 / 24;
			default:
				return 3.5;
		}
	}

	public function getFlashDelay():Float
	{
		switch (abstract)
		{
			case PERFECT_GOLD | PERFECT:
				// return 2.5;
				return 129 / 24;
			case EXCELLENT:
				return 122 / 24;
			case GREAT:
				return 109 / 24;
			case GOOD:
				return 107 / 24;
			case SHIT:
				return 186 / 24;
			default:
				return 3.5;
		}
	}

	public function getHighscoreDelay():Float
	{
		switch (abstract)
		{
			case PERFECT_GOLD | PERFECT:
				// return 2.5;
				return 140 / 24;
			case EXCELLENT:
				return 140 / 24;
			case GREAT:
				return 129 / 24;
			case GOOD:
				return 127 / 24;
			case SHIT:
				return 207 / 24;
			default:
				return 3.5;
		}
	}

	public function getMusicPath():String
	{
		switch (abstract)
		{
			case PERFECT_GOLD:
				return 'resultsPERFECT';
			case PERFECT:
				return 'resultsPERFECT';
			case EXCELLENT:
				return 'resultsEXCELLENT';
			case GREAT:
				return 'resultsNORMAL';
			case GOOD:
				return 'resultsNORMAL';
			case SHIT:
				return 'resultsSHIT';
			default:
				return 'resultsNORMAL';
		}
	}

	public function hasMusicIntro():Bool
	{
		switch (abstract)
		{
			case EXCELLENT:
				return true;
			case SHIT:
				return true;
			default:
				return false;
		}
	}

	public function getFreeplayRankIconAsset():Null<String>
	{
		switch (abstract)
		{
			case PERFECT_GOLD:
				return 'PERFECTSICK';
			case PERFECT:
				return 'PERFECT';
			case EXCELLENT:
				return 'EXCELLENT';
			case GREAT:
				return 'GREAT';
			case GOOD:
				return 'GOOD';
			case SHIT:
				return 'LOSS';
			default:
				return null;
		}
	}

	public function shouldMusicLoop():Bool
	{
		switch (abstract)
		{
			case PERFECT_GOLD | PERFECT | EXCELLENT | GREAT | GOOD:
				return true;
			case SHIT:
				return false;
			default:
				return false;
		}
	}

	public function getHorTextAsset()
	{
		switch (abstract)
		{
			case PERFECT_GOLD:
				return 'resultScreen/rankText/rankScrollPERFECT';
			case PERFECT:
				return 'resultScreen/rankText/rankScrollPERFECT';
			case EXCELLENT:
				return 'resultScreen/rankText/rankScrollEXCELLENT';
			case GREAT:
				return 'resultScreen/rankText/rankScrollGREAT';
			case GOOD:
				return 'resultScreen/rankText/rankScrollGOOD';
			case SHIT:
				return 'resultScreen/rankText/rankScrollLOSS';
			default:
				return 'resultScreen/rankText/rankScrollGOOD';
		}
	}

	public function getVerTextAsset()
	{
		switch (abstract)
		{
			case PERFECT_GOLD:
				return 'resultScreen/rankText/rankTextPERFECT';
			case PERFECT:
				return 'resultScreen/rankText/rankTextPERFECT';
			case EXCELLENT:
				return 'resultScreen/rankText/rankTextEXCELLENT';
			case GREAT:
				return 'resultScreen/rankText/rankTextGREAT';
			case GOOD:
				return 'resultScreen/rankText/rankTextGOOD';
			case SHIT:
				return 'resultScreen/rankText/rankTextLOSS';
			default:
				return 'resultScreen/rankText/rankTextGOOD';
		}
	}
}
