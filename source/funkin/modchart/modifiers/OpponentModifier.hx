package funkin.modchart.modifiers;

import flixel.FlxSprite;
import math.*;
import funkin.modchart.*;
import funkin.modchart.Modifier;

import Math.sin;
import Math.cos;
import Math.tan;
import flixel.FlxG;
import math.Vector3;
import math.VectorHelpers;
import math.CoolMath;

import flixel.FlxSprite;
import flixel.math.FlxAngle;
import flixel.math.FlxPoint;
import flixel.math.FlxMath;
import flixel.math.FlxMath.lerp;

import funkin.playfields.*;
class OpponentModifier extends NoteModifier {
	override function getName()
		return 'opponentSwap';

	inline function sign(x:Int)
		return x == 0 ? 0 : (x <= -1 ? -1 : 1);

	override function getPos(diff:Float, tDiff:Float, beat:Float, pos:Vector3, data:Int, player:Int, obj:FlxSprite, field:NoteField)
	{
		var distX = FlxG.width / modMgr.playerAmount;

		pos.x += distX * sign((player + 1) * 2 - 3) * getValue(player);
		// any pN > 0 should go right whereas any pN < 0 should go left 
		return pos;
	}
}