package funkin.playfields;

import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.util.FlxSort;
import flixel.tweens.FlxTween;
import flixel.FlxG;
import flixel.tweens.FlxEase;
import lime.app.Event;
import funkin.modchart.ModManager;
import PlayState;
import flixel.FlxBasic;
import flixel.sound.FlxSound;
import Conductor.curDecBeat;
import Note.NoteCallback;
using StringTools;

/*
The system is seperated into 3 classes:

- PlayField
	- This is the gameplay component.
	- This keeps track of notes and updates them
	- This is typically per-player, and can control multiple characters, can be locked up, etc.
	- You can also swap which PlayField a player is actually controlling n all that

- NoteField
	- This is the rendering component.
	- This can be created seperately from a PlayField to duplicate the notes multiple times, for example.
	- Needs to be linked to a PlayField though, so it can keep track of what notes exist, when notes get hit (to update receptors), etc.

- ProxyField
	- Clones a NoteField
	- This cannot have its own modifiers, etc applied. All this does is render whatever's in the NoteField
	- If you need to duplicate one PlayField a bunch, you should be using ProxyFields as they are far more optimized it only calls the mod manager for the initial notefield, and not any ProxyFields
	- One use case is if you wanna include an infinite NoteField effect (i.e the end of The Government Knows by FMS_Cat, or get f**ked from UKSRT8)
*/

/*
	If you use this code, please credit me (Nebula) and 4mbr0s3 2
	Or ATLEAST credit 4mbr0s3 2 since he did the cool stuff of this system (hold note manipulation)

	Note that if you want to use this in other mods, you'll have to do some pretty drastic changes to a bunch of classes (PlayState, Note, Conductor, etc)
	If you can make it work in other engines then epic but its best to just use this engine tbh
 */



class PlayField extends FlxTypedGroup<FlxBasic>
{
	/** tracks managed by this field **/
	public var tracks:Array<FlxSound> = [];
	/** used to calculate the base position of the strums **/
	public var playerId(default, set):Int = 0;

	/** spawn time for notes **/
	public var spawnTime:Float = 1750;
	/** spawned notes **/
	public var spawnedNotes:Array<Note> = [];
	
	/** spawned notes by data. Used for input **/
	public var spawnedByData:Array<Array<Note>> = [[], [], [], []];
	/** spawned tap notes (with requiresTap) per column. Used for input but can't change spawnedByData cus of holds n shit lol! **/
	public var tapsByData:Array<Array<Note>> = [[], [], [], []];
	/** spawned tap notes (without requiresTap) per column. Used for input but can't change spawnedByData cus of holds n shit lol! **/
	public var noTapsByData:Array<Array<Note>> = [[], [], [], []];
	/** unspawned notes **/
	public var noteQueue:Array<Array<Note>> = [[], [], [], []];
	
	/** receptors **/
	public var strumNotes:Array<StrumNote> = [];
	/** characters that sing when field is hit **/
	public var characters:Array<Character> = [];
	/** default character animations to play for each column **/
	public var singAnimations:Array<String> = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
	
	/** note renderer **/
	public var noteField:NoteField;
	/** the mod manager. will be set automatically by playstate so dw bout this **/
	public var modManager:ModManager;
	/** used for the mod manager. can be set to a different number to give it a different set of modifiers. can be set to 0 to sync the modifiers w/ bf's, and 1 to sync w/ the opponent's **/
	public var modNumber:Int = 0;
	/** if this playfield takes input from the player **/
	public var isPlayer:Bool = false;
	/** if this playfield will take input at all **/
	public var inControl:Bool = true;
	/** How many lanes are in this field **/
	public var keyCount(default, set):Int = 4;
	/** if this playfield should be played automatically (botplay, opponent, etc) **/
	public var autoPlayed(default, set):Bool = false;

	public var x:Float = 0;
	public var y:Float = 0;
	
	/** function that gets called when the note is hit. goodNoteHit and opponentNoteHit in playstate for eg **/
	public var noteHitCallback:NoteCallback;
	/** function that gets called when a hold is stepped on. Only really used for calling script events. Return 'false' to not do hold logic **/
	public var holdPressCallback:NoteCallback;
	/** function that gets called when a hold is released. Only really used for calling script events. **/
	public var holdReleaseCallback:NoteCallback;
	/** function that gets called for every 'step' that a hold is pressed for. **/
	public var holdStepCallback:NoteCallback;

	/** notesplashes **/
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash>;
	/** things that get "attached" to the receptors. custom splashes, etc. **/
	public var strumAttachments:FlxTypedGroup<NoteObject>;

 	/** Event that gets called every time you miss a note. **/
	public var noteMissed = new Event<NoteCallback>();
	/** Event that gets called every time a note is removed. **/
	public var noteRemoved = new Event<NoteCallback>(); 
	/** Event that gets called every time a note is spawned. **/
	public var noteSpawned = new Event<NoteCallback>();
	/** Event that gets called every time a hold is dropped **/
	public var holdDropped = new Event<NoteCallback>();
	/** Event that gets called every time a hold is finished **/
	public var holdFinished = new Event<NoteCallback>();
	/** Event that gets called every time a hold is updated **/
	public var holdUpdated = new Event<(Note, PlayField, Float) -> Void>();
	
	/** what keys are pressed rn **/
	public var keysPressed:Array<Bool> = [false,false,false,false];
	public var isHolding:Array<Bool> = [false,false,false,false];

	public var baseXPositions:Array<Float> = [];

	private var defaultSingAnimations = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
	private var garbage:Array<Note> = [];

	public function new(?keyCount:Int){
		super();
		this.modManager = PlayState.instance?.modManager;
		this.keyCount = keyCount ?? PlayState.keyCount;

		grpNoteSplashes = new FlxTypedGroup<NoteSplash>();
		grpNoteSplashes.visible = false; // so they dont get drawn
		add(grpNoteSplashes);

		strumAttachments = new FlxTypedGroup<NoteObject>();
		strumAttachments.visible = false;
		add(strumAttachments);

		var splash:NoteSplash = new NoteSplash(100, 100, 0);
		splash.handleRendering = false;
		splash.alpha = 0.0;
		grpNoteSplashes.add(splash);

		////
		noteField = new NoteField(this);
	}

	/** queues a note to be spawned **/
	public function queue(note:Note){
		if (noteQueue[note.noteData] == null)
			noteQueue[note.noteData] = [note];
		else{
			noteQueue[note.noteData].push(note);
			noteQueue[note.noteData].sort(sortNotesAscend);
		}
	}

	/** unqueues a note **/
	public function unqueue(note:Note)
	{
		if (noteQueue[note.noteData] != null) {
			noteQueue[note.noteData].remove(note);
			noteQueue[note.noteData].sort(sortNotesAscend);
			
		}
	}

	/** destroys a note **/
	public function removeNote(daNote:Note){
		daNote.active = false;
		daNote.visible = false;
		daNote.kill();

		noteRemoved.dispatch(daNote, this);

		daNote.kill();
		spawnedNotes.remove(daNote);
		if (spawnedByData[daNote.noteData] != null)
			spawnedByData[daNote.noteData].remove(daNote);

		if (tapsByData[daNote.noteData] != null)
			tapsByData[daNote.noteData].remove(daNote);

		if (noTapsByData[daNote.noteData] != null)
			noTapsByData[daNote.noteData].remove(daNote);

		if (noteQueue[daNote.noteData] != null)
			noteQueue[daNote.noteData].remove(daNote);

		if (daNote.unhitTail.length > 0)
			while (daNote.unhitTail.length > 0)
				removeNote(daNote.unhitTail.shift());
		

		if (daNote.parent != null && daNote.parent.tail.contains(daNote))
			daNote.parent.tail.remove(daNote);

 		if (daNote.parent != null && daNote.parent.unhitTail.contains(daNote))
			daNote.parent.unhitTail.remove(daNote); 

		if (noteQueue[daNote.noteData] != null)
			noteQueue[daNote.noteData].sort(sortNotesAscend);
		remove(daNote);
		daNote.destroy();
	}

	/** spawns a note **/
	public function spawnNote(note:Note){
		if(note.spawned)
			return;
		
		if (noteQueue[note.noteData]!=null){
			noteQueue[note.noteData].remove(note);
			noteQueue[note.noteData].sort(sortNotesAscend);
		}

		if (spawnedByData[note.noteData] != null)
			spawnedByData[note.noteData].push(note);
		else
			return;
		

		if(note.holdType == HEAD || note.holdType == TAP){
			if(note.requiresTap){
				if (tapsByData[note.noteData] != null)
					tapsByData[note.noteData].push(note);
			}else{
				if (noTapsByData[note.noteData] != null)
					noTapsByData[note.noteData].push(note);
			}

		}

		note.targetStrum = strumNotes[note.noteData];
		noteSpawned.dispatch(note, this);
		spawnedNotes.push(note);
		note.handleRendering = false;
		note.spawned = true;

		insert(0, note);
	}

	/** gets all notes in the playfield, spawned or otherwise. **/
	public function getAllNotes(?column:Int){
		var arr:Array<Note> = [];
		if (column == null) {
			for (queue in noteQueue) {
				for (note in queue)
					arr.push(note);
			}
		}else {
			for (note in noteQueue[column])
				arr.push(note);
		}
		for (note in spawnedNotes)
			arr.push(note);
		return arr;
	}
	
	/** Returns true if this PlayField has the note, false otherwise. **/
	public function hasNote(note:Note)
		return spawnedNotes.contains(note) || noteQueue[note.noteData]!=null && noteQueue[note.noteData].contains(note);
	
	/** Sends an input to the PlayField **/
	public function input(column:Int, ?hitTime:Float):Null<Note> {
		if (column < 0 || column > keyCount) 
			return null;

		hitTime ??= Conductor.getAccPosition();

		var noteList = getTapNotes(column, (note:Note) -> !note.tooLate && note.canBeHit);
		noteList.sort(sortNotesDescend); // so lowPriority actually works (even though i hate it lol!)

		var recentHold:Null<Note> = null;

		while (noteList.length > 0)
		{
			var note:Note = noteList.pop();
			if (note.wasGoodHit && note.holdType == HEAD && note.holdingTime < note.sustainLength)
				recentHold = note; // for the sake of ghost-tapping shit.
				// returned lower so that holds dont interrupt hitting other notes as, even though that'd make sense, it also feels like shit to play on some songs i.e Bopeebo
			else{
				if (note.wasGoodHit)
					continue;
				var noteDiff:Float = hitTime - note.strumTime;
				var judge = Conductor.judgeNote(note, Math.abs(noteDiff));
				if (judge != null){
					note.hitResult.fromTimes(judge, note.strumTime, hitTime);
					if (note.hitCallback == null)
					noteHitCallback(note, this);
					else
					note.hitCallback(note, this);
					return note;
				}
			}
		}

		return recentHold;
	}

	/** generates the receptors **/
	public function generateStrums(){
		for(i in 0...keyCount){
			var strum:StrumNote = new StrumNote(ClientPrefs.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X, 0, i, playerId, this);
			strum.downScroll = ClientPrefs.downScroll;
			strum.posX = 0.25 + (0.5) * playerId;
			strum.alpha = 0;
			insert(0, strum);
			strum.x = getBaseX(i);
			strum.y = strum.downScroll ? FlxG.height - 150 : 50;
			strum.localX = strum.x;
			strum.localY = strum.y;
			strum.handleRendering = false; // NoteField handles rendering
			strum.cameras = cameras;
			strumNotes.push(strum);
			strum.postAddedToGroup();

		}
	}

	/** 
		Does the fade & slide animation for the receptors.  
		OYT uses this when mario comes in.
		@param skip If true, the receptors will immediately appear without any animation.
	**/
	public function fadeIn(skip:Bool = false)
	{
		if (skip) {
			for (column => strum in strumNotes)
				strum.alpha = 1;
		}else {	
			for (column => strum in strumNotes) {
				FlxTween.tween(strum, {alpha: 1}, 1, {ease: FlxEase.circOut, startDelay: ((0.5 * 4) / keyCount) + Conductor.beatLength * ((column * 4) / keyCount)});
				strum.alpha = 0;
			}
		}
	}

	/** 
		Spawns a notesplash w/ specified skin. 
		@param note Optional note to derive the skin and colours from. 
	**/
	public function spawnSplash(note:Null<Note>, splashSkin:String){
		var skin:String;
		var hue:Float;
		var sat:Float;
		var brt:Float;

		if (note != null) {
			skin = note.noteSplashTexture;
			hue = note.noteSplashHue;
			sat = note.noteSplashSat;
			brt = note.noteSplashBrt;
		}else{
			skin = splashSkin;
			hue = ClientPrefs.arrowHSV[note.noteData][0] / 360;
			sat = ClientPrefs.arrowHSV[note.noteData][1] / 100;
			brt = ClientPrefs.arrowHSV[note.noteData][2] / 100;
			
			/*var hsb = ClientPrefs.arrowHSV[note.noteData % 4]; 
			hue = hsb[0] / 360;
			sat = hsb[1] / 100;
			brt = hsb[2] / 100;*/
		}

		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		splash.setupNoteSplash(note.x, note.y, note.noteData, skin, hue, sat, brt, note);
		splash.handleRendering = false;
		grpNoteSplashes.add(splash);
		return splash;
	}

	/** Spawns notes, deals w/ hold inputs, etc. **/
	override public function update(elapsed:Float){
		noteField.modManager = modManager;
		noteField.modNumber = modNumber;
		noteField.cameras = cameras;

		
		// note spawning
		for (column => queue in noteQueue) {
			if (queue[0] == null)
				continue;

			var modifier = modManager.get("noteSpawnTime" + column); 
			if (modifier == null || modifier.getValue(modNumber) <= 0) 
				modifier = modManager.get("noteSpawnTime");
			
			var spawnTime:Float;
			if (modifier == null || (spawnTime = modifier.getValue(modNumber)) <= 0)
				spawnTime = this.spawnTime;
			else
				spawnTime = modifier.getValue(modNumber);
			
			while (queue.length > 0 && queue[0].strumTime - Conductor.songPosition < spawnTime)
				spawnNote(queue[0]);
		}

		super.update(elapsed);

		for(obj in strumNotes)
			modManager.updateObject(curDecBeat, obj, modNumber);

		for (daNote in spawnedNotes)
		{
			if(!daNote.alive){
				spawnedNotes.remove(daNote);
				continue;
			}
			modManager.updateObject(curDecBeat, daNote, modNumber);

			// check for hold inputs
			if(!daNote.isSustainNote){
				if(daNote.noteData >= keyCount){
					garbage.push(daNote);
					continue;
				}
				if(daNote.holdingTime < daNote.sustainLength && inControl && !daNote.blockHit){
					if(!daNote.tooLate && daNote.wasGoodHit){
						var isHeld:Bool = (autoPlayed || daNote.autoHit) || keysPressed[daNote.noteData];
						var wasHeld:Bool = daNote.isHeld;
						daNote.isHeld = isHeld;
						isHolding[daNote.noteData] = true;
						if(wasHeld != isHeld){
							if(isHeld){
								if(holdPressCallback != null)
									holdPressCallback(daNote, this);
							}else if(holdReleaseCallback!=null)
								holdReleaseCallback(daNote, this);
						}

						var receptor = strumNotes[daNote.noteData];
						var oldSteps:Int = Math.floor(daNote.holdingTime / Conductor.stepCrotchet);
						var lastTime:Float = daNote.holdingTime;
						daNote.holdingTime = Conductor.songPosition - daNote.strumTime;
						if (daNote.holdingTime > daNote.sustainLength)
							daNote.holdingTime = daNote.sustainLength;
						var currentSteps:Int = Math.floor(daNote.holdingTime / Conductor.stepCrotchet);
						if(oldSteps < currentSteps)
							if(holdStepCallback != null)
								holdStepCallback(daNote, this);
						holdUpdated.dispatch(daNote, this, daNote.holdingTime - lastTime);

						if(isHeld && !daNote.isRoll){
							if(daNote.unhitTail.length > 0)
								if (daNote.playConfirmAnim && (receptor.animation.finished || receptor.animation.name != "confirm")) 
									receptor.playAnim("confirm", true);
							
							daNote.tripProgress = 1.0;
						}else
							daNote.tripProgress -= elapsed / (daNote.maxReleaseTime);

						if(daNote.isRoll && (autoPlayed || daNote.autoHit) && daNote.tripProgress <= 0.5)
							holdPressCallback(daNote, this); // would set tripProgress back to 1 but idk maybe the roll script wants to do its own shit

						if(daNote.tripProgress <= 0){
							holdDropped.dispatch(daNote, this);
							daNote.tripProgress = 0;
							daNote.tooLate=true;
							daNote.wasGoodHit=false;
							for(tail in daNote.unhitTail){
								tail.tooLate = true;
								tail.blockHit = true;
								tail.ignoreNote = true;
							}
							isHolding[daNote.noteData] = false;
							if (!isHeld)
								receptor.playAnim("static", true);

						}else{
							for (tail in daNote.unhitTail)
							{
								if ((tail.strumTime - 25) <= Conductor.songPosition && !tail.wasGoodHit && !tail.tooLate){
									if (daNote.hitCallback == null)
									noteHitCallback(tail, this);
									else
									daNote.hitCallback(tail, this);
								}
							}

							if (daNote.holdingTime >= daNote.sustainLength)
							{
								//trace("finished hold");
								holdFinished.dispatch(daNote, this);
								daNote.holdingTime = daNote.sustainLength;
								isHolding[daNote.noteData] = false;
								if (!isHeld)
									receptor.playAnim("static", true);
							}

						}
					}
				}
			}
			// check for note deletion
			if (daNote.garbage)
				garbage.push(daNote);
			else
			{

				if (!daNote.causedMiss && daNote.tooLate && daNote.active && !daNote.isSustainNote)
				{
					if (!daNote.ignoreNote && (daNote.tooLate || !daNote.wasGoodHit)){
						daNote.causedMiss = true;
						noteMissed.dispatch(daNote, this);
					}
				} 

				if((
					(daNote.holdingTime>=daNote.sustainLength) && daNote.sustainLength>0 ||
					daNote.isSustainNote && daNote.strumTime - Conductor.songPosition < -350 ||
					!daNote.isSustainNote
					&& (daNote.sustainLength == 0 || daNote.tooLate)
					&& daNote.strumTime - Conductor.songPosition < -(200 + Rating.getBestJudgement().hitWindow + daNote.sustainLength)) && (daNote.tooLate || daNote.wasGoodHit))
				{
					daNote.garbage = true;
					garbage.push(daNote);
				}
				
			}
		}

		while (garbage.length > 0) 
			removeNote(garbage.pop());

		if (inControl)
		{
			for(i in 0...keyCount){
				for (daNote in getTapNotes(i, (note:Note) -> !note.tooLate && !note.wasGoodHit && !note.ignoreNote && !note.hitCausesMiss)){
					var hitTime:Float = Conductor.songPosition;
					var hitDiff = Conductor.songPosition - daNote.strumTime;
					if ((isPlayer && (hitDiff + ClientPrefs.ratingOffset) >= (-5 * (Wife3.timeScale>1 ? 1 : Wife3.timeScale)) || hitDiff >= 0) && (autoPlayed || daNote.autoHit)){
						daNote.hitResult.set(
							Rating.getBestJudgement(),
							(hitDiff > -5) ? -5 : hitDiff,
							hitTime,
							true
						);
							if (daNote.hitCallback == null)
							noteHitCallback(daNote, this);
							else
							daNote.hitCallback(daNote, this);
					}
					
				}
			}
		}else{
			for(column in 0...keyCount){
				if (keysPressed[column]){
					var noteList = getTapNotesWithEnd(column, Conductor.songPosition + 180, (note:Note) -> !note.isSustainNote, false);
					
					noteList.sort(sortNotesDescend);
					
					while (noteList.length > 0)
					{
						var note:Note = noteList.pop();
						var noteDiff:Float = Conductor.songPosition - note.strumTime;
						var judge = Conductor.judgeNote(note, Math.abs(noteDiff));
						if (judge != null)
						{
							note.hitResult.judgment = judge;
							note.hitResult.hitDiff = noteDiff;
							
							if (note.hitCallback == null)
							noteHitCallback(note, this);
							else
							note.hitCallback(note, this);
							
						}
						
					}
				}
			}
		}
	}
	
	/** Gets all living notes w/ optional filter **/
	public function getNotes(column:Int, ?filter:Note->Bool):Array<Note>
	{
		if (spawnedByData[column]==null)
			return [];

		var collected:Array<Note> = [];
		for (note in spawnedByData[column])
		{
			if (note.alive && note.noteData == column)
			{
				if (filter == null || filter(note))
					collected.push(note);
			}
		}
		return collected;
	}
 
	/** get all living TAP notes **/
	public function getTapNotes(column:Int, ?filter:Note->Bool, requiresTap:Bool = true):Array<Note> {
		var array = requiresTap ? tapsByData[column] : noTapsByData[column];

		if (array == null)
			return [];

		var collected:Array<Note> = [];
		for (note in array) {
			if (note.alive && note.noteData == column) {
				if (filter == null || filter(note))
					collected.push(note);
			}
		}
		return collected;
	}

	/** gets all living TAP notes before a certain time w/ optional filter **/
	public function getTapNotesWithEnd(column:Int, end:Float, ?filter:Note->Bool, requiresTap:Bool = true):Array<Note> {
		var array = requiresTap ? tapsByData[column] : noTapsByData[column];

		if (array == null)
			return [];

		var collected:Array<Note> = [];
		for (note in array) {
			if (note.strumTime > end)
				break;
			if (note.alive && note.noteData == column && !note.wasGoodHit && !note.tooLate) {
				if (filter == null || filter(note))
					collected.push(note);
			}
		}
		return collected;
	}

	/** gets all living notes before a certain time w/ optional filter **/
	public function getNotesWithEnd(column:Int, end:Float, ?filter:Note->Bool):Array<Note>
	{
		if (spawnedByData[column] == null)
			return [];
		var collected:Array<Note> = [];
		for (note in spawnedByData[column])
		{
			if (note.strumTime>end)break;
			if (note.alive && note.noteData == column && !note.wasGoodHit && !note.tooLate)
			{
				if (filter == null || filter(note))
					collected.push(note);
			}
		}
		return collected;
	}

	/** go through every queued note and call a func on it **/
	public function forEachQueuedNote(callback:Note->Void)
	{
		for(column in noteQueue){
			var i:Int = 0;
			var note:Note = null;

			while (i < column.length)
			{
				note = column[i++];

				if (note != null && note.exists && note.alive)
					callback(note);
			}
		}
	}

	/** kills all notes which are stacked **/
	public function clearStackedNotes(){

		var goobaeg:Array<Note> = [];
		for (column in noteQueue)
		{
			if (column.length >= 2)
			{
				for (nIdx in 1...column.length)
				{
					var last = column[nIdx - 1];
					var current = column[nIdx];
					if (last == null || current == null)
						continue;
					if (last.isSustainNote || current.isSustainNote)
						continue; // holds only get fukt if their parents get fukt
					if (!last.alive || !current.alive)
						continue; // just incase
					if (Math.abs(last.strumTime - current.strumTime) <= Conductor.jackLimit)
					{
						if (last.sustainLength < current.sustainLength) // keep the longer hold
							removeNote(last);
						else
						{
							current.kill();
							goobaeg.push(current); // mark to delete after, cant delete here because otherwise it'd fuck w/ stuff
						}
					}
				}
			}
		}
		for (note in goobaeg)
			removeNote(note);
	}

	/** as is in the name, removes all dead notes **/
	public function clearDeadNotes(){
		var dead:Array<Note> = [];
		for(note in spawnedNotes){
			if(!note.alive)
				dead.push(note);
		}
		for(column in noteQueue){
			for(note in column){
				if(!note.alive)
					dead.push(note);
			}
		}

		for(note in dead)
			removeNote(note);
	}

	public function setDefaultBaseXPositions() {
		for (i in 0...keyCount)
			baseXPositions[i] = getDefaultBaseX(i);
	}

	public inline function getBaseX(direction:Int)
		return baseXPositions[direction];

	public inline function getDefaultBaseX(direction:Int)
		return modManager.getBaseX(direction, this.playerId, keyCount);

	private static inline function sortNotesAscend(a:Note, b:Note):Int
		return Std.int(a.strumTime - b.strumTime);

	private static inline function sortNotesDescend(a:Note, b:Note):Int
		return Std.int(b.strumTime - a.strumTime);

	override function destroy(){
		noteSpawned.removeAll();
		noteSpawned.cancel();
		noteMissed.removeAll();
		noteMissed.cancel();
		noteRemoved.removeAll();
		noteRemoved.cancel();

		return super.destroy();
	}

	#if true
	function set_playerId(v) {
		playerId = v;
		setDefaultBaseXPositions();
		return playerId;
	}

	function set_keyCount(cnt:Int){
		if (cnt < 0)
			cnt=0;

		if (spawnedByData.length < cnt) {
			for (_ in (spawnedByData.length)...cnt)
				spawnedByData.push([]);
		} else if(spawnedByData.length > cnt){
			spawnedByData.resize(cnt);
		}

		if (tapsByData.length < cnt) {
			for (_ in (tapsByData.length)...cnt)
				tapsByData.push([]);
		} else if (tapsByData.length > cnt) {
			tapsByData.resize(cnt);
		} 

		if (noTapsByData.length < cnt) {
			for (_ in (noTapsByData.length)...cnt)
				noTapsByData.push([]);
		} else if (noTapsByData.length > cnt) {
			noTapsByData.resize(cnt);
		} 

		if (noteQueue.length < cnt) {
			for (_ in (noteQueue.length)...cnt)
				noteQueue.push([]);
		} else if (noteQueue.length > cnt) {
			noteQueue.resize(cnt);
		}

		if (keysPressed.length < cnt) {
			for (_ in (keysPressed.length)...cnt)
				keysPressed.push(false);
		}

		if (baseXPositions.length < cnt) {
			for (_ in (baseXPositions.length)...cnt)
				baseXPositions.push(getDefaultBaseX(baseXPositions.length));
		} else if (baseXPositions.length > cnt) {
			baseXPositions.resize(cnt);
		}


		return keyCount = cnt;
	}

	function set_autoPlayed(aP:Bool){
		if(aP == autoPlayed)return aP;
		
		for (idx in 0...keysPressed.length)
			keysPressed[idx] = false;
		
		for(obj in strumNotes){
			obj.playAnim("static");
			obj.resetAnim = 0;
		}
		return autoPlayed = aP;
	}

	override function set_camera(to){
		for (strumLine in strumNotes)
			strumLine.camera = to;
		
		noteField.camera = to;

		return super.set_camera(to);
	}

	override function set_cameras(to){
		for (strumLine in strumNotes)
			strumLine.cameras = to;
		
		noteField.cameras = to;

		return super.set_cameras(to);
	}

	#end
}
// Etterna
class Wife3
{
	public static var judgeScales:Map<String, Float> = [
		"J1" => 1.50,
		"J2" => 1.33,
		"J3" => 1.16,
		"J4" => 1.0,
		"J5" => 0.84,
		"J6" => 0.66,
		"J7" => 0.5,
		"J8" => 0.33,
		"JUSTICE" => 0.2
	];
	
	public static inline final version:Float = 1; // increment this if any values for scoring changes

	public static final missWeight:Float = -5.5;
	public static final mineWeight:Float = -7;
	public static final holdDropWeight:Float = -4.5;
	
	static inline final a1 = 0.254829592;
	static inline final a2 = -0.284496736;
	static inline final a3 = 1.421413741;
	static inline final a4 = -1.453152027;
	static inline final a5 = 1.061405429;
	static inline final p = 0.3275911;

	public static function werwerwerwerf(x:Float):Float
	{
		var neg = x < 0;
		x = Math.abs(x);
		var t = 1 / (1+p*x);
		var y = 1 - (((((a5*t+a4)*t)+a3)*t+a2)*t+a1)*t*Math.exp(-x*x);
		return neg ? -y : y;
	}

	public static var timeScale:Float = 1;
	public static function getAcc(noteDiff:Float, ?ts:Float):Float { // https://github.com/etternagame/etterna/blob/0a7bd768cffd6f39a3d84d76964097e43011ce33/src/RageUtil/Utils/RageUtil.h
		if(ts==null)ts=timeScale;
		if(ts>1)ts=1;
		var jPow:Float = 0.75;
		var maxPoints:Float = 2.0;
		var ridic:Float = 5 * ts;
		var shit_weight:Float = 200;
		var absDiff = Math.abs(noteDiff);
		var zero:Float = 65 * Math.pow(ts, jPow);
		var dev:Float = 22.7 * Math.pow(ts, jPow);

		if(absDiff<=ridic){
			return maxPoints;
		}else if(absDiff<=zero){
			return maxPoints*werwerwerwerf((zero-absDiff)/dev);
		}else if(absDiff<=shit_weight){
			return (absDiff-zero)*missWeight/(shit_weight-zero);
		}
		return missWeight;
	}
}