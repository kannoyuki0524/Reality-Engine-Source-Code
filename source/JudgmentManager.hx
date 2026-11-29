package funkin.data;

import funkin.objects.notes.Note;

/**
 * Defines how a judgment interacts w/ the combo count
 */
enum abstract ComboBehaviour(Int) from Int to Int
{
	/** Doesnt increment or break your combo */
	var IGNORE = 0;
	/** Increments your combo by 1 */
	var INCREMENT = 1;
	/** Breaks your combo */
	var BREAK = -1;
}

/**
 * Defines how a judgment behaves (hit window, score, etc)
 */
typedef JudgmentData = {
	/** Internal name of the judge **/
	var internalName:String;
	/** How this judge is displayed in UI, etc **/
	var displayName:String;
	/** Hit window in milliseconds to hit this judge **/
	var window:Float;
	/** Score to gain when hitting this judge **/
	var score:Int;
	/** Percentage of health to add or remove **/
	var health:Float;
	/** Whether this judge should cause a note splash **/
	var noteSplash:Bool;
	/** Where in the judgment sheet this judgment lies **/
	//var frame:Int;

	/** How much accuracy is added by this judge. Used by Judgment accuracy sytem **/
	var accuracy:Float;
	/** if this isn't null, then Wife3 wont do any calculations and will instead just add these to the wife score/accuracy **/
	var ?wifePoints:Float;
	/** if this isn't null, then PBOT wont do any calculations and will instead just add these to the pbot score/accuracy**/
	var ?pbotPoints:Float;
	
	/** If this is true then this judge wont show a judgment image **/
	var ?hideJudge:Bool;
	/** How this judge affects your combo (IGNORE, INCREMENT or BREAK). Default behaviour is INCREMENT **/
	var ?comboBehaviour:ComboBehaviour;
	/** Used for mines, etc. makes it so the window isnt scaled by the judge difficulty. Defaults behaviour is false **/
	var ?badJudgment:Bool;
	/** False for stuff like hold drops **/
	var ?countAsHit:Bool;

}

/**
 * Ease of access to default judgments
 */
enum abstract Judgment(String) from String to String // this just makes it easier
{
	/** yet to be hit **/
	var UNJUDGED = 'unjudged';
	/** shit **/
	var TIER1 = 'tier1';
	/** bad **/
	var TIER2 = 'tier2';
	/** good **/
	var TIER3 = 'tier3';
	/** sick **/
	var TIER4 = 'tier4';
	/** epic **/
	var TIER5 = 'tier5';
	/** miss **/
	var MISS = 'miss';
	/** miss but when a hold is attached **/
	var DROPPED_HOLD = 'holdDrop';
	/** miss but this doesnt cause damage **/
	var DAMAGELESS_MISS = 'customMiss';
	/** mine **/
	var HIT_MINE = 'mine';
	/** hitCausesMiss mine. a mine but with health being derived from the note's .missHealth **/
	var MISS_MINE = 'missMine';
	/** mine, but with no health loss**/
	var CUSTOM_MINE = 'customMine';
}

/**
 * Handles judgments and everything related to them (judge windows, etc).
 * I hate how Psych does judges with its Rating classes so I decided to rewrite it lol
 */
class JudgmentManager {
	public var judgmentData:Map<Judgment, JudgmentData> = [
		TIER5 => {
			internalName: "epic",
			displayName: "Epic",
			window: ClientPrefs.epicWindow,
			score: 500,
			accuracy: 100,
			health: 1.15, // maybe change to 1, to match V-Slice?
			noteSplash: true,
		},
		TIER4 => {
			internalName: "sick",
			displayName: "Sick",
			window: ClientPrefs.sickWindow,
			score: 350,
			accuracy: 90,
			health: 1.15, // maybe change to 0.75, to match V-Slice?
			noteSplash: true,
		},
		TIER3 => {
			internalName: "good",
			displayName: "Good",
			window: ClientPrefs.goodWindow,
			score: 100,
			accuracy: 10,
			health: 0, // maybe change to 0.375 to match V-Slice?
			noteSplash: false,
		},
		TIER2 => {
			internalName: "bad",
			displayName: "Bad",
			window: ClientPrefs.badWindow,
			score: 0,
			accuracy: -75,
			health: -1.15, // I think we could make this less punishing, just to be closer to V-Slice, but I think shit should stay where it is
			comboBehaviour: BREAK,
			noteSplash: false,
		},
		TIER1 => {
			internalName: "shit",
			displayName: "Shit",
			window: ClientPrefs.hitWindow,
			score: -150,
			accuracy: -220,
			health: -2.375,
			comboBehaviour: BREAK,
			noteSplash: false,
		},
		MISS => {
			internalName: "miss",
			displayName: "Miss",
			window: -1,
			score: -350,
			accuracy: -275,
			wifePoints: Wife3.missWeight,
			pbotPoints: PBot.missWeight,
			health: -5,
			comboBehaviour: BREAK,
			noteSplash: false,
		},
		DROPPED_HOLD => {
			internalName: "miss",
			displayName: "Miss",
			window: -1,
			score: -350,
			accuracy: -175,
			wifePoints: Wife3.holdDropWeight,
			pbotPoints: 0,
			health: -2.5,
			comboBehaviour: BREAK,
			noteSplash: false,
			countAsHit: false
		},
		DAMAGELESS_MISS => {
			internalName: "miss",
			displayName: "Miss",
			window: -1,
			score: -350,
			wifePoints: Wife3.missWeight,
			pbotPoints: PBot.missWeight,
			accuracy: -450,
			health: 0, //-5,
			comboBehaviour: BREAK,
			noteSplash: false,
		},
		HIT_MINE => {
			internalName: "mine",
			displayName: "Mine",
			window: 75, // same as Etterna's mines
			score: -200,
			accuracy: -450,
			wifePoints: Wife3.mineWeight,
			pbotPoints: PBot.mineWeight,
			health: -5,
			badJudgment: true,
			comboBehaviour: IGNORE,
			noteSplash: false,
			hideJudge: true
		},
		MISS_MINE => { // for legacy reasons
			internalName: "miss",
			displayName: "Mine",
			window: 75,
			score: -200,
			accuracy: -450,
			wifePoints: Wife3.mineWeight,
			pbotPoints: PBot.mineWeight,
			health: 0,
			badJudgment: true,
			comboBehaviour: BREAK,
			noteSplash: true,
			hideJudge: true
		},
		CUSTOM_MINE => {
			internalName: "customMine",
			displayName: "Mine",
			window: 75,
			score: 0,
			accuracy: -450,
			wifePoints: Wife3.mineWeight,
			pbotPoints: PBot.mineWeight,
			health: 0,
			badJudgment: true,
			comboBehaviour: IGNORE,
			noteSplash: false,
			hideJudge: true
		}
	];

	/**
		Judgments that you can *actually* hit and arent caused by special notes (i.e Mines)  
		Should be ordered from highest to lowest
	**/
	public var hittableJudgments:Array<Judgment>;
	/** scales hit windows **/
	public var judgeTimescale:Float = 1;
	public var useEpics:Bool;

	public function new(?useEpics:Bool)
	{
		useEpics ??= ClientPrefs.useEpics;
		
		if (this.useEpics = useEpics){
			hittableJudgments = [TIER5, TIER4, TIER3, TIER2, TIER1];
		}else {
			hittableJudgments = [TIER4, TIER3, TIER2, TIER1];
			judgmentData.remove(TIER5);
			judgmentData.get(TIER4).accuracy = 100;
			judgmentData.get(TIER2).comboBehaviour = INCREMENT;
		}
	}

	/**
	 * Returns the hit window for a judgment, with the judgeTimescale taken into account
	 * @param judgment The judgment to get the hit window for
	 */
	inline public function getWindow(judgment:Judgment):Float {
		var d:JudgmentData = judgmentData.get(judgment);
		return d.window * ((d.badJudgment && judgeTimescale<1)?1:judgeTimescale);
	}
	
	/**
	 * Returns a judgment for a time difference.
	 * @param diff The absolute time difference in milliseconds to judge
	 */
	public function judgeTimeDiff(diff:Float):Judgment {
		for (judge in hittableJudgments) {
			if (diff <= getWindow(judge))
				return judge;
		}
		return UNJUDGED;
	}

	/**
	 * Returns a judgment for a note.
	 * @param note Note to return a judgment for
	 * @param time The position the note time is compared to for judgment
	 */
	public function judgeNote(note:Note, hitTime:Float):Judgment
	{
		// might be inefficient? idk might wanna optimize this at some point if so

		var diff:Float = Math.abs(note.strumTime - hitTime);

		switch(note.noteType){
			case 'Hurt Note':
				if (diff <= getWindow(HIT_MINE)) 
					return HIT_MINE;

			default:
				if (note.noteScript != null){
					var judge = note.noteScript.executeFunc("judgeNote", [note, diff], note);
					if (judge != null) return judge;
				}

				if (note.defaultJudgement != null) {
					if (diff <= getWindow(note.defaultJudgement))
						return note.defaultJudgement;

					return UNJUDGED;
				}


				if (note.hitCausesMiss) {
					if (diff <= getWindow(MISS_MINE))
						return MISS_MINE;

					return UNJUDGED;
				}
				
				return judgeTimeDiff(diff);
		}
		// did you know if you always return UNJUDGED a note won't be hittable?
		// i thought that was interesting
		return UNJUDGED;
		// (aka fake notes when)
	}
}

// V-Slice

class PBot
{
	public static inline final version:Float = 1; // increment this if any values for scoring changes
	
	public static var missThreshold:Float = 160.0; // This gets set in PlayState

	static inline final perfectThreshold:Float = 5.0;
	public static var holdScorePerSecond:Float = 250.0;
	public static final missWeight = -10; // PBot is weird and barely penalizes a miss lol
	public static final minWeight = 0;
	public static final perfectWeight:Float = 500; // PBot is out of 500

	// troll-specific
	public static final mineWeight = -500;

	static inline final scoringSlope = 0.080;
	static inline final scoringOffset = 54.99;

	public static function getAcc(noteDiff:Float) {
		// trace(noteDiff, missThreshold);

		// TODO: find a math wizard who can add timescale to this
		
		return (switch (noteDiff) {
			case(_ <= perfectThreshold) => true:
				perfectWeight;
			case(_ > missThreshold) => true:
				missWeight;
			default:
				// Fancy equation.
				var factor:Float = 1.0 - (1.0 / (1.0 + Math.exp(-scoringSlope * (noteDiff - scoringOffset))));

				Std.int(perfectWeight * factor + minWeight);
		}) * 0.01;
	}
}