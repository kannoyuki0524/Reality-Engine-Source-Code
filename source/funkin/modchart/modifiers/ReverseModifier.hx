package funkin.modchart.modifiers;

import flixel.FlxSprite;
import math.*;
import funkin.modchart.Modifier.ModifierOrder;
import funkin.playfields.*;

import funkin.modchart.*;
import funkin.modchart.Modifier;

import Math.sin;
import Math.cos;
import Math.tan;

import math.Vector3;
import math.VectorHelpers;
import flixel.FlxG;
import math.CoolMath;

import flixel.FlxSprite;
import flixel.math.FlxAngle;
import flixel.math.FlxPoint;
import flixel.math.FlxMath;
import flixel.math.FlxMath.lerp;

class ReverseModifier extends NoteModifier 
{
	override function getOrder() 
		return ModifierOrder.REVERSE;
	override function getName() 
		return 'reverse';

	override function shouldExecute(player:Int, val:Float)
		return true;
	override function ignoreUpdateNote()
		return false;

	public function getReverseValue(dir:Int, player:Int){
		var kNum = PlayState.keyCount;

		var val:Float = 0;
		if(dir>=kNum * 0.5)
			val += getSubmodValue("split" ,player);

		if((dir%2)==1)
			val += getSubmodValue("alternate" ,player);

		var first = kNum * 0.25;
		var last = kNum-1-first;

		if(dir>=first && dir<=last)
			val += getSubmodValue("cross" ,player);

		val += getValue(player) + getSubmodValue('reverse$dir', player);


		if(getSubmodValue("unboundedReverse",player)==0){
			val %=2;
			if(val>1)val=2-val;
		}

	   	if(ClientPrefs.downScroll)
			val = 1 - val;

		return val;
	}

	private inline function getCenterValue(player:Int){
		var centerPercent = getSubmodValue("centered", player);
		#if FUNNY_ALLOWED
		return (ClientPrefs.middleScroll) ? 1 - centerPercent : centerPercent;
		#else
		return centerPercent;
		#end
	}

	var distanceVec = new Vector3();

	override function getPos(visualDiff:Float, timeDiff:Float, beat:Float, pos:Vector3, data:Int, player:Int, obj:NoteObject, field:NoteField)
	{
		var swagOffset = Note.halfWidth + modMgr.vPadding; // maybe vPadding can be a field variable?
		var reversePerc = getReverseValue(data, player);
		var shift = FlxMath.lerp(swagOffset, FlxG.height - swagOffset, reversePerc);
		
		var centerPercent = getCenterValue(player);		
		shift = FlxMath.lerp(shift, (FlxG.height * 0.5), centerPercent);
		
		var distance = FlxMath.lerp(visualDiff, -visualDiff, reversePerc);

		distanceVec.setTo(0, distance, 0);
		VectorHelpers.rotateV3(distanceVec,
			(getSubmodValue('incomingAngleX', player) + getSubmodValue('incomingAngleX${data}', player)) * FlxAngle.TO_RAD,
			(getSubmodValue('incomingAngleY', player) + getSubmodValue('incomingAngleY${data}', player)) * FlxAngle.TO_RAD,
			(getSubmodValue('incomingAngleZ', player) + getSubmodValue('incomingAngleZ${data}', player)) * FlxAngle.TO_RAD,
			distanceVec
		);
		pos.y = shift;
		pos.add(distanceVec, pos);

		if ((obj.objType == NOTE))
		{
			var n:Note = cast obj;
			pos.y += n.typeOffsetY;
		}

		pos.y += obj.offsetY;

		return pos;
	}

	override function getSubmods(){
		var subMods:Array<String> = ["cross", "split", "alternate", "centered", "unboundedReverse", "incomingAngleX", "incomingAngleY", "incomingAngleZ"];

		for (i in 0...PlayState.keyCount){
			subMods.push('reverse${i}');
			subMods.push('incomingAngleX${i}');
			subMods.push('incomingAngleY${i}');
			subMods.push('incomingAngleZ${i}');
		}

		return subMods;
	}
}
