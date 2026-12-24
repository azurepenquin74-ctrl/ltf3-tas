package src.cards
{
   import lbg.debug.Log;
   import lbg.utils.NumberUtils;
   import lbg.utils.VectorUtils;
   import src.KongregateStuff;
   import src.system.Global;
   import src.system.ProfileState;
   
   public class CardOdds
   {
      
      public static const BP_PER_CARD:Number = 200;
      
      public static const QUICK_RUN_BP_LIFT:Number = 0.3;
      
      public static const HOURS_PER_RUN:Number = 1;
      
      protected static const BP_CARD_VALUES:Array = [10,25,50,100,150,250,500];
      
      public static const LOPSIDED_BOOSTER_CHANCE:Number = 0.06;
      
      // TAS Pack Planner force configuration (set via TAS_pack force/config).
      public static var tasForceEnabled:Boolean = false;
      public static var tasForcePack:int = 1;
      public static var tasForceCount:int = 5;
      public static var tasForcedCards:Array = null;
      public static var tasLastForceError:String = "";
      public static var tasLastForceApplied:int = 0;
      
      public var pickedCards:Vector.<String>;
      
      public var sardineHours:Number = NaN;
      
      public var runShare:Number = NaN;
      
      protected var _fromBoughtBooster:Boolean = false;
      
      protected var _afterBooster:CardOdds;
      
      protected var _secondOfRun:Boolean;
      
      protected var _itemsLeft:int;
      
      protected var _omegasLeft:int;
      
      protected var _itemComp:Number;
      
      protected var _bpComp:Number;
      
      protected var _itemCards:int;
      
      protected var _bpCards:int;
      
      protected var _consumableCards:int;
      
      protected var _omegaCards:int;
      
      public function CardOdds(param1:int, param2:int = 0, param3:Boolean = false, param4:CardOdds = null, param5:Boolean = false)
      {
         super();
         this._fromBoughtBooster = param3;
         this._afterBooster = param4;
         this._secondOfRun = param5;
         if(!param3)
         {
            this.runShare = param4 ? param4.runShare : rollRunShare(runDays);
         }
         this._itemsLeft = normalItemsNotUnlocked;
         this._omegasLeft = omegaItemsNotUnlocked;
         this._itemComp = NumberUtils.interpolate2(0.2,0.75,0,18,this._itemsLeft);
         this._bpComp = NumberUtils.interpolate2(0.5,0.2,0,18,this._itemsLeft);
         this._itemComp *= NumberUtils.randomRange(0.8,1.05);
         this._bpComp *= NumberUtils.randomRange(0.7,1.1);
         this._itemCards = Math.round(param1 * this._itemComp);
         if(this._itemsLeft >= 1)
         {
            this._itemCards = Math.max(1,this._itemCards);
         }
         if(this._itemsLeft <= 0)
         {
            this._itemCards = 0;
         }
         this._bpCards = Math.max(1,Math.round(param1 * this._bpComp));
         var _loc6_:int = NumberUtils.constrain(param1 - this._itemCards - this._bpCards,0,Math.round(0.6 + Math.random() * 1.1));
         var _loc7_:int = param1 >= 12 ? 3 : 2;
         this._omegaCards = NumberUtils.constrain(param1 - this._itemCards - this._bpCards - _loc6_,0,Math.min(this._omegasLeft,_loc7_));
         if(isNaN(this.runShare))
         {
            this._consumableCards = _loc6_;
         }
         else
         {
            this.pickPowerCount(param1);
         }
         this.pickCards(param1,this._itemCards,this._bpCards,this._consumableCards,this._omegaCards,param2);
         this.tasApplyForcedCards(param1,param2);
      }
      
      public static function tasSetForceConfigFromString(param1:String) : String
      {
         try
         {
            var s:String = String(param1 == null ? "" : param1);
            var parts:Array = s.split(";");
            if(parts.length < 3) { return "err|msg=Bad force spec (expected enabled;pack;count;cards)"; }
            tasForceEnabled = String(parts[0]) == "1";
            tasForcePack = int(Number(parts[1]));
            tasForceCount = int(Number(parts[2]));
            var cardsPart:String = parts.length > 3 ? String(parts[3]) : "";
            var arr:Array = [];
            if(cardsPart != "") { arr = cardsPart.split(","); }
            tasForcedCards = arr;
            tasLastForceError = "";
            tasLastForceApplied = 0;
            return "ok|force=" + (tasForceEnabled ? "1" : "0") + "|pack=" + tasForcePack + "|count=" + tasForceCount + "|forced=" + arr.length;
         }
         catch(e:Error)
         {
            tasLastForceError = String(e.message);
            return "err|msg=" + String(e.message);
         }
      }
      
      public static function tasClearForceConfig() : void
      {
         tasForceEnabled = false;
         tasForcePack = 1;
         tasForceCount = 5;
         tasForcedCards = null;
         tasLastForceError = "";
         tasLastForceApplied = 0;
      }
      
﻿      protected function tasApplyForcedCards(param1:int, param2:int) : void
      {
         tasLastForceApplied = 0;
         tasLastForceError = "";
         if(!tasForceEnabled) { return; }
         if(param2 != tasForcePack) { return; }
         if(tasForcedCards == null) { return; }
         var count:int = param1;
         if(count <= 0) { return; }
         var itemList:Vector.<String> = getListOfPossibleItems();
         var omegaList:Vector.<String> = omegaItems;
         var unownedItems:Vector.<String> = new <String>[];
         var ui:int = 0;
         while(ui < itemList.length) { unownedItems.push(itemList[ui]); ui++; }
         removeAlreadyOwnedItems(unownedItems);
         var unownedOmegas:Vector.<String> = new <String>[];
         var uo:int = 0;
         while(uo < omegaList.length) { unownedOmegas.push(omegaList[uo]); uo++; }
         removeAlreadyOwnedItems(unownedOmegas);
         var itemsLeft:int = unownedItems.length;
         var omegasLeft:int = unownedOmegas.length;
         var forcedPos:Object = {};
         var forcedItemIds:Object = {};
         var forcedOmegaIds:Object = {};
         var fI:int = 0;
         var fO:int = 0;
         var fB:int = 0;
         var fC:int = 0;
         var fR:int = 0;
         var fi:int = 0;
         var valid:Boolean = true;
         var err:String = "";
         while(fi < count)
         {
            var raw:String = (fi < tasForcedCards.length && tasForcedCards[fi] != null) ? String(tasForcedCards[fi]) : "";
            raw = raw.replace(/^\s+|\s+$/g, "");
            if(raw != "" && raw != "auto")
            {
               forcedPos[fi] = raw;
               if(itemList.indexOf(raw) >= 0)
               {
                  if(unownedItems.indexOf(raw) < 0) { valid = false; err = "Item is already owned: " + raw; break; }
                  if(forcedItemIds[raw] === true) { valid = false; err = "Duplicate item card in one pack: " + raw + " (base game picks unique item cards per pack)"; break; }
                  forcedItemIds[raw] = true;
                  fI++;
               }
               else if(omegaList.indexOf(raw) >= 0)
               {
                  if(unownedOmegas.indexOf(raw) < 0) { valid = false; err = "Omega item is already unlocked: " + raw; break; }
                  if(forcedOmegaIds[raw] === true) { valid = false; err = "Duplicate omega fragment in one pack: " + raw + " (base game picks unique omega cards per pack)"; break; }
                  forcedOmegaIds[raw] = true;
                  fO++;
               }
               else if(/^bp[0-6]$/.test(raw)) { fB++; }
               else if(/^consumable[1-4]$/.test(raw)) { fC++; }
               else if(/^rp[1-5]$/.test(raw)) { fR++; }
               else
               {
                  valid = false; err = "Unknown card id: " + raw; break;
               }
            }
            fi++;
         }
         var baseCounts:Object = {"i":0,"o":0,"b":0,"c":0,"r":0};
         var baseLen:int = Math.min(count, this.pickedCards == null ? 0 : this.pickedCards.length);
         fi = 0;
         while(fi < baseLen)
         {
            var bcid:String = String(this.pickedCards[fi]);
            if(itemList.indexOf(bcid) >= 0) { baseCounts.i++; }
            else if(omegaList.indexOf(bcid) >= 0) { baseCounts.o++; }
            else if(/^consumable[1-4]$/.test(bcid)) { baseCounts.c++; }
            else if(/^rp[1-5]$/.test(bcid)) { baseCounts.r++; }
            else { baseCounts.b++; }
            fi++;
         }
         var itemCompBase:Number = 0.2 + (0.75 - 0.2) * Math.max(0, Math.min(1, itemsLeft / 18));
         var maxIAllowed:int = 0;
         var minIAllowed:int = 0;
         if(itemsLeft > 1)
         {
            maxIAllowed = Math.min(itemsLeft, Math.max(1, Math.round(count * itemCompBase * 1.05)));
            minIAllowed = Math.min(itemsLeft, Math.max(1, Math.round(count * itemCompBase * 0.8)));
         }
         else if(itemsLeft == 1)
         {
            maxIAllowed = 1;
            minIAllowed = 1;
         }
         var capO:int = Math.min(omegasLeft, count >= 12 ? 3 : 2);
         if(fI > maxIAllowed)
         {
            valid = false;
            err = "Too many item cards forced (" + fI + ") for " + count + "-card pack; base game max is " + maxIAllowed + " with " + itemsLeft + " unowned item(s)";
         }
         if(valid && fO > capO)
         {
            valid = false;
            err = "Too many omega fragment cards forced (" + fO + ") for " + count + "-card pack; base game max is " + capO;
         }
         if(valid && fC > Math.min(2, count))
         {
            valid = false;
            err = "Too many consumable cards forced (" + fC + "); base game max is 2";
         }
         if(valid && fR > Math.min(2, count))
         {
            valid = false;
            err = "Too many RP cards forced (" + fR + "); base game max is 2";
         }
         if(valid && fI + fO + fB + fC + fR > count)
         {
            valid = false;
            err = "Too many forced cards";
         }
         var bestI:int = -1;
         var bestO:int = -1;
         var bestB:int = -1;
         var bestC:int = -1;
         var bestR:int = -1;
         var bestScore:Number = 1e9;
         if(valid)
         {
            var bpBase:Number = 0.5 + (0.2 - 0.5) * Math.max(0, Math.min(1, itemsLeft / 18));
            var b0Min:int = Math.max(1, Math.round(count * bpBase * 0.7));
            var b0Max:int = Math.max(1, Math.round(count * bpBase * 1.1));
            if(b0Min > b0Max) { b0Min = b0Max; }
            var cI:int = fI;
            while(cI <= count && cI <= itemsLeft)
            {
               var cO:int = fO;
               var oCapTry:int = Math.min(omegasLeft, count >= 12 ? 3 : 2);
               while(cO <= oCapTry && cO <= count)
               {
                  var cC:int = fC;
                  while(cC <= Math.min(2, count))
                  {
                     var cR:int = fR;
                     while(cR <= Math.min(2, count))
                     {
                        var cB:int = count - cI - cO - cC - cR;
                        if(cB >= fB && cB >= 0)
                        {
                           var feas:Boolean = false;
                           if(itemsLeft <= 0 && cI != 0) { feas = false; }
                           else if(itemsLeft > 0 && (cI < minIAllowed || cI > maxIAllowed)) { feas = false; }
                           else if(cI > itemsLeft || cO > omegasLeft) { feas = false; }
                           else
                           {
                              var b0:int = b0Min;
                              while(b0 <= b0Max)
                              {
                                 if(b0 <= cB)
                                 {
                                    var L:int = count - cI - b0;
                                    if(L >= 0)
                                    {
                                       var loc6List:Array = [];
                                       if(L <= 0) { loc6List.push(0); }
                                       else if(L == 1) { loc6List.push(1); }
                                       else { loc6List.push(1); loc6List.push(2); }
                                       var li:int = 0;
                                       while(li < loc6List.length)
                                       {
                                          var loc6:int = int(loc6List[li]);
                                          var oCalc:int = L - loc6;
                                          if(oCalc < 0) { oCalc = 0; }
                                          if(oCalc > oCapTry) { oCalc = oCapTry; }
                                          if(oCalc == cO && cC <= Math.max(0, L - cO))
                                          {
                                             feas = true;
                                             break;
                                          }
                                          li++;
                                       }
                                    }
                                 }
                                 if(feas) { break; }
                                 b0++;
                              }
                           }
                           if(feas)
                           {
                              var score:Number = Math.abs(cI - int(baseCounts.i)) + Math.abs(cO - int(baseCounts.o)) + Math.abs(cB - int(baseCounts.b)) + Math.abs(cC - int(baseCounts.c)) + Math.abs(cR - int(baseCounts.r));
                              if(score < bestScore)
                              {
                                 bestScore = score;
                                 bestI = cI; bestO = cO; bestB = cB; bestC = cC; bestR = cR;
                              }
                           }
                        }
                        cR++;
                     }
                     cC++;
                  }
                  cO++;
               }
               cI++;
            }
            if(bestI < 0)
            {
               valid = false;
               err = "Forced formation is not achievable in the base game for a " + count + "-card pack (unowned items=" + itemsLeft + ", unowned omegas=" + omegasLeft + ", forced I/O/B/C/R=" + fI + "/" + fO + "/" + fB + "/" + fC + "/" + fR + ")";
            }
         }
         if(!valid)
         {
            tasLastForceError = err;
            return;
         }
         var finalCards:Array = [];
         fi = 0;
         while(fi < count) { finalCards.push(""); fi++; }
         var usedItems:Object = {};
         var usedOmegas:Object = {};
         fi = 0;
         while(fi < count)
         {
            if(forcedPos.hasOwnProperty(fi))
            {
               var fcard:String = String(forcedPos[fi]);
               finalCards[fi] = fcard;
               if(forcedItemIds[fcard] === true) { usedItems[fcard] = true; }
               if(forcedOmegaIds[fcard] === true) { usedOmegas[fcard] = true; }
            }
            fi++;
         }
         var remI:int = bestI - fI;
         var remO:int = bestO - fO;
         var remB:int = bestB - fB;
         var remC:int = bestC - fC;
         var remR:int = bestR - fR;
         var baseCards:Array = [];
         fi = 0;
         while(fi < count) { baseCards.push(fi < baseLen ? String(this.pickedCards[fi]) : "bp1"); fi++; }
         var usedBase:Array = [];
         fi = 0;
         while(fi < count) { usedBase.push(false); fi++; }
         var functionCategory:String = "";
         var freshSerial:int = 0;
         fi = 0;
         while(fi < count)
         {
            if(finalCards[fi] == "")
            {
               var pickIdx:int = -1;
               var tryIdx:int = fi;
               var pass:int = 0;
               while(pass < 2 && pickIdx < 0)
               {
                  if(pass == 0) { tryIdx = fi; }
                  else { tryIdx = 0; }
                  var lim:int = pass == 0 ? 1 : count;
                  var step:int = 0;
                  while(step < lim)
                  {
                     var idx2:int = pass == 0 ? fi : step;
                     if(!usedBase[idx2])
                     {
                        var bc:String = String(baseCards[idx2]);
                        var cat:String = "b";
                        if(itemList.indexOf(bc) >= 0) { cat = "i"; }
                        else if(omegaList.indexOf(bc) >= 0) { cat = "o"; }
                        else if(/^consumable[1-4]$/.test(bc)) { cat = "c"; }
                        else if(/^rp[1-5]$/.test(bc)) { cat = "r"; }
                        var canUse:Boolean = true;
                        if(cat == "i") { canUse = remI > 0 && usedItems[bc] !== true && unownedItems.indexOf(bc) >= 0; }
                        else if(cat == "o") { canUse = remO > 0 && usedOmegas[bc] !== true && unownedOmegas.indexOf(bc) >= 0; }
                        else if(cat == "c") { canUse = remC > 0; }
                        else if(cat == "r") { canUse = remR > 0; }
                        else { canUse = remB > 0; }
                        if(canUse) { pickIdx = idx2; break; }
                     }
                     if(pass == 0) { break; }
                     step++;
                  }
                  pass++;
               }
               if(pickIdx >= 0)
               {
                  finalCards[fi] = String(baseCards[pickIdx]);
                  usedBase[pickIdx] = true;
                  var pc:String = finalCards[fi];
                  if(itemList.indexOf(pc) >= 0) { usedItems[pc] = true; remI--; }
                  else if(omegaList.indexOf(pc) >= 0) { usedOmegas[pc] = true; remO--; }
                  else if(/^consumable[1-4]$/.test(pc)) { remC--; }
                  else if(/^rp[1-5]$/.test(pc)) { remR--; }
                  else { remB--; }
               }
               else
               {
                  var made:String = "";
                  if(remI > 0)
                  {
                     var ai:int = 0;
                     while(ai < unownedItems.length)
                     {
                        var iid:String = String(unownedItems[ai]);
                        if(usedItems[iid] !== true) { made = iid; usedItems[iid] = true; remI--; break; }
                        ai++;
                     }
                  }
                  if(made == "" && remO > 0)
                  {
                     var ao:int = 0;
                     while(ao < unownedOmegas.length)
                     {
                        var oid:String = String(unownedOmegas[ao]);
                        if(usedOmegas[oid] !== true) { made = oid; usedOmegas[oid] = true; remO--; break; }
                        ao++;
                     }
                  }
                  if(made == "" && remC > 0)
                  {
                     freshSerial++;
                     made = "consumable" + String(((freshSerial - 1) % 4) + 1);
                     remC--;
                  }
                  if(made == "" && remR > 0)
                  {
                     freshSerial++;
                     made = "rp" + String(((freshSerial - 1) % 5) + 1);
                     remR--;
                  }
                  if(made == "" && remB > 0)
                  {
                     made = "bp1";
                     remB--;
                  }
                  if(made == "")
                  {
                     tasLastForceError = "Internal force fill error: could not place remaining auto card at slot " + String(fi + 1);
                     return;
                  }
                  finalCards[fi] = made;
               }
            }
            fi++;
         }
         fi = 0;
         while(fi < count)
         {
            this.pickedCards[fi] = String(finalCards[fi]);
            fi++;
         }
         tasLastForceApplied = 1;
         tasLastForceError = "";
      }

      
      public static function getListOfPossibleItems() : Vector.<String>
      {
         return new <String>["elFuego","hedgehog","rocketeer","superman","volcano","thunderbird","bigBertha","catapult","orbital","bazooka","steamLauncher","monsterTruck","rcCopter","solar","sonicDrive","torpedo","multiJump","propellerBoost","recurringBoost","rocketBoost","steamBoost","dubstepDrive","balloonBoost","extraFuel","moneyTurbine","negativeMass","potatoStage","spearhead","fuelAdditive","slickSpray"];
      }
      
      public static function get omegaItems() : Vector.<String>
      {
         return new <String>["omegaBalloon","omegaBoosters","omegaBrick","omegaCoil","omegaRocket","omegaShuttle"];
      }
      
      public static function get HighOddsPack1() : Vector.<String>
      {
         return new <String>["hedgehog","rocketeer","superman","balloonBoost","dubstepDrive","catapult","bazooka"];
      }
      
      public static function get HighOddsPack2() : Vector.<String>
      {
         return new <String>["bigBertha","steamLauncher","propellerBoost","rcCopter","multiJump","steamBoost","slickSpray"];
      }
      
      public static function get HighOddsPack3() : Vector.<String>
      {
         return new <String>["monsterTruck","rocketBoost","potatoStage","extraFuel","torpedo","recurringBoost","thunderbird","fuelAdditive"];
      }
      
      public static function get HighOddsPack4() : Vector.<String>
      {
         return new <String>["elFuego","volcano","orbital","solar","negativeMass","sonicDrive","moneyTurbine","spearhead"];
      }
      
      public static function get normalItemsNotUnlocked() : int
      {
         var _loc1_:Vector.<String> = getListOfPossibleItems();
         removeAlreadyOwnedItems(_loc1_);
         return _loc1_.length;
      }
      
      public static function get omegaItemsNotUnlocked() : int
      {
         var _loc1_:Vector.<String> = omegaItems;
         removeAlreadyOwnedItems(_loc1_);
         return _loc1_.length;
      }
      
      public static function removeAlreadyOwnedItems(param1:Vector.<String>) : void
      {
         var _loc2_:int = 0;
         while(_loc2_ < ProfileState.instance.itemUnlockKeys.length)
         {
            while(param1.indexOf(ProfileState.instance.itemUnlockKeys[_loc2_].value) >= 0)
            {
               VectorUtils.removeFromVector(param1,ProfileState.instance.itemUnlockKeys[_loc2_].value);
            }
            _loc2_++;
         }
      }
      
      public static function bringCardsForward(param1:Vector.<String>, param2:int) : void
      {
         var _loc6_:Boolean = false;
         var _loc7_:Vector.<int> = null;
         var _loc8_:int = 0;
         var _loc9_:int = 0;
         var _loc10_:String = null;
         var _loc3_:RegExp = /^rp[1-5]$/;
         var _loc4_:RegExp = /^bp[0-6]$/;
         var _loc5_:int = param2;
         while(_loc5_ < param1.length)
         {
            if(!_loc4_.test(param1[_loc5_]))
            {
               _loc6_ = _loc3_.test(param1[_loc5_]);
               _loc7_ = new Vector.<int>();
               _loc8_ = 0;
               while(_loc8_ < param2 && _loc8_ < param1.length)
               {
                  if(_loc4_.test(param1[_loc8_]))
                  {
                     _loc7_.push(_loc8_);
                  }
                  _loc8_++;
               }
               _loc8_ = 0;
               while(_loc6_ && _loc7_.length == 0 && _loc8_ < param2 && _loc8_ < param1.length)
               {
                  if(!_loc3_.test(param1[_loc8_]))
                  {
                     _loc7_.push(_loc8_);
                  }
                  _loc8_++;
               }
               if(_loc7_.length == 0)
               {
                  if(_loc6_)
                  {
                     return;
                  }
               }
               else
               {
                  _loc9_ = _loc7_[int(Math.random() * _loc7_.length)];
                  _loc10_ = param1[_loc9_];
                  param1[_loc9_] = param1[_loc5_];
                  param1[_loc5_] = _loc10_;
               }
            }
            _loc5_++;
         }
      }
      
      protected static function get runDays() : Number
      {
         return ProfileState.instance.currentGameState.day.value;
      }
      
      public static function runShareFor(param1:Number) : Number
      {
         if(param1 <= 10)
         {
            return NumberUtils.interpolate2(0.25,1,2,10,param1);
         }
         return NumberUtils.interpolate2(1,3.5,10,100,param1,0.8);
      }
      
      protected static function rollRunShare(param1:Number) : Number
      {
         var _loc2_:Number = Math.pow(Math.random(),3) * 0.35;
         return (runShareFor(param1) + _loc2_) * (0.9 + Math.random() * 0.2);
      }
      
      protected static function closestBpCard(param1:Number, param2:Number) : int
      {
         var _loc3_:int = 0;
         if(param1 <= 0)
         {
            return _loc3_;
         }
         var _loc4_:int = 1;
         while(_loc4_ < BP_CARD_VALUES.length)
         {
            if(BP_CARD_VALUES[_loc4_] > param2)
            {
               break;
            }
            if(Math.abs(Math.log(BP_CARD_VALUES[_loc4_] / param1)) < Math.abs(Math.log(BP_CARD_VALUES[_loc3_] / param1)))
            {
               _loc3_ = _loc4_;
            }
            _loc4_++;
         }
         return _loc3_;
      }
      
      protected function pickPowerCount(param1:int) : void
      {
         var _loc2_:Number = Math.min(2,this.runShare);
         var _loc3_:int = Math.floor(_loc2_) + (Math.random() < _loc2_ - Math.floor(_loc2_) ? 1 : 0);
         var _loc4_:int = param1 - this._itemCards - this._bpCards - this._omegaCards;
         this._consumableCards = NumberUtils.constrain(_loc3_,0,Math.max(0,_loc4_));
      }
      
      protected function pickCards(param1:int, param2:int, param3:int, param4:int, param5:int, param6:int = 0) : void
      {
         var _loc9_:int = 0;
         var _loc10_:Number = NaN;
         this.pickedCards = new Vector.<String>();
         var _loc7_:Boolean = !isNaN(this.runShare) && !Global.originalBalance;
         this.pickItemCards(param2,param6);
         if(!_loc7_)
         {
            this.pickBpCards(param3);
         }
         this.pickRpCards();
         this.pickConsumableCards(param4);
         this.pickOmegaCards(param5);
         if(_loc7_)
         {
            _loc9_ = Math.max(param3,param1 - this.pickedCards.length);
            _loc10_ = this.runShare + QUICK_RUN_BP_LIFT * NumberUtils.interpolate2(1,0,2,10,runDays);
            this.pickBudgetBpCards(_loc9_,BP_PER_CARD * Math.pow(_loc9_,0.6) * _loc10_);
         }
         var _loc8_:int = 0;
         while(_loc8_ <= 80)
         {
            this.pickedCards.sort(VectorUtils.randomSort);
            _loc8_++;
         }
         if(_loc7_)
         {
            _loc8_ = 0;
            while(_loc8_ < 11)
            {
               this.pickedCards.push("bp1");
               _loc8_++;
            }
         }
         else
         {
            this.pickBpCards(11);
         }
      }
      
      protected function pickBudgetBpCards(param1:int, param2:Number) : void
      {
         var _loc10_:int = 0;
         if(param1 <= 0)
         {
            return;
         }
         if(param1 == 1)
         {
            this.pickedCards.push("bp" + closestBpCard(param2 * (0.55 + Math.random() * 0.9),param2 * 1.25));
            return;
         }
         var _loc3_:Number = param2;
         var _loc4_:int = param1 >= 4 && Math.random() < 0.5 ? 2 : 1;
         var _loc5_:Number = param2 * (0.2 + Math.random() * 0.25);
         var _loc6_:Array = [];
         var _loc7_:Boolean = param2 >= BP_CARD_VALUES[6] + BP_CARD_VALUES[0] * (param1 - 1) && Math.random() < LOPSIDED_BOOSTER_CHANCE;
         var _loc8_:int = 0;
         while(_loc8_ < param1)
         {
            if(_loc7_ && _loc8_ == 0)
            {
               _loc10_ = 6;
            }
            else if(!_loc7_ && _loc8_ < _loc4_)
            {
               _loc10_ = closestBpCard(_loc5_ / _loc4_ * (0.8 + Math.random() * 0.45),param2 * 0.6);
               if(BP_CARD_VALUES[3] <= param2 * 0.6)
               {
                  _loc10_ = Math.max(_loc10_,3);
               }
            }
            else
            {
               _loc10_ = closestBpCard(_loc3_ / (param1 - _loc8_) * (0.55 + Math.random() * 0.9),Number.MAX_VALUE);
            }
            _loc6_.push(_loc10_);
            _loc3_ -= BP_CARD_VALUES[_loc10_];
            _loc8_++;
         }
         var _loc9_:Boolean = true;
         _loc8_ = 1;
         while(_loc8_ < param1)
         {
            if(_loc6_[_loc8_] != _loc6_[0])
            {
               _loc9_ = false;
            }
            _loc8_++;
         }
         if(_loc9_)
         {
            _loc6_[param1 - 1] += _loc6_[param1 - 1] > 0 ? -1 : 1;
         }
         for each(_loc10_ in _loc6_)
         {
            this.pickedCards.push("bp" + _loc10_);
         }
      }
      
      protected function pickItemCards(param1:int, param2:int) : void
      {
         var _loc4_:Vector.<String> = null;
         var _loc5_:String = null;
         var _loc6_:int = 0;
         var _loc3_:Vector.<String> = getListOfPossibleItems();
         switch(param2)
         {
            case 1:
               _loc4_ = HighOddsPack1.concat();
               break;
            case 2:
               _loc4_ = HighOddsPack2.concat();
               break;
            case 3:
               _loc4_ = HighOddsPack3.concat();
               break;
            case 4:
               _loc4_ = HighOddsPack4.concat();
               break;
            case 0:
            default:
               _loc4_ = new Vector.<String>();
         }
         for each(_loc5_ in _loc4_)
         {
            _loc6_ = 0;
            while(_loc6_ <= 6)
            {
               _loc3_.push(_loc5_);
               _loc6_++;
            }
         }
         removeAlreadyOwnedItems(_loc3_);
         _loc6_ = 0;
         while(_loc6_ <= 100)
         {
            _loc3_ = _loc3_.sort(VectorUtils.randomSort);
            _loc6_++;
         }
         _loc6_ = 0;
         while(_loc6_ < param1)
         {
            if(Global.originalBalance ? _loc6_ < _loc3_.length : _loc3_.length > 0)
            {
               while(this.pickedCards.indexOf(_loc3_[0]) >= 0)
               {
                  _loc3_.shift();
                  if(_loc3_.length <= 0)
                  {
                     return;
                  }
               }
               if(_loc3_.length <= 0)
               {
                  return;
               }
               this.pickedCards.push(_loc3_.shift());
            }
            _loc6_++;
         }
      }
      
      protected function pickBpCards(param1:int) : void
      {
         var _loc2_:Vector.<String> = null;
         var _loc4_:Number = NaN;
         if(param1 == 1)
         {
            _loc2_ = new <String>["bp4","bp5"];
         }
         else if(param1 <= 2)
         {
            _loc2_ = new <String>["bp2","bp3","bp4","bp5"];
         }
         else if(param1 <= 3)
         {
            _loc2_ = new <String>["bp1","bp2","bp3","bp4","bp5"];
         }
         else
         {
            _loc2_ = new <String>["bp1","bp2","bp2","bp3","bp3","bp4","bp5","bp1","bp2","bp3","bp3","bp4","bp5"];
            _loc4_ = 0;
            if(ProfileState.instance.boughtUpgrades.value == true)
            {
               _loc4_ += 20;
            }
            _loc4_ += ProfileState.instance.stats.totalGamesFinished;
            if(_loc4_ <= 5)
            {
               _loc2_.push("bp1","bp1","bp2","bp2","bp3","bp3","bp4","bp5");
            }
            else if(_loc4_ <= 10)
            {
               _loc2_.push("bp1","bp2","bp2","bp3","bp3","bp4","bp5","bp3","bp4","bp5","bp3","bp4","bp5");
            }
            else if(_loc4_ <= 20)
            {
               _loc2_.push("bp2","bp3","bp3","bp4","bp4","bp3","bp4","bp4","bp3","bp4","bp5","bp4","bp5");
            }
            else if(_loc4_ <= 35)
            {
               _loc2_.push("bp3","bp3","bp4","bp5","bp4","bp4","bp5","bp4","bp4","bp5","bp4","bp5","bp4","bp5");
            }
            else if(_loc4_ <= 50)
            {
               _loc2_.push("bp4","bp5","bp3","bp4","bp5","bp3","bp4","bp4","bp4","bp4","bp4","bp5","bp4","bp5");
            }
            else
            {
               _loc2_.push("bp4","bp4","bp4","bp4","bp4","bp5","bp4","bp5","bp4","bp5","bp4","bp5","bp4","bp5","bp4","bp5","bp4","bp5");
            }
         }
         var _loc3_:int = 0;
         while(_loc3_ <= 20)
         {
            _loc2_ = _loc2_.sort(VectorUtils.randomSort);
            _loc3_++;
         }
         _loc3_ = 0;
         while(_loc3_ < param1)
         {
            if(_loc3_ < _loc2_.length)
            {
               this.pickedCards.push(_loc2_[_loc3_]);
            }
            else
            {
               Log.log("pickBpCards() ERROR - Not enough BP cards generated, index out of bounds");
               this.pickedCards.push("bp2");
            }
            _loc3_++;
         }
      }
      
      protected function pickRpCards() : void
      {
         var _loc1_:Vector.<String> = null;
         var _loc5_:* = 0;
         var _loc6_:* = 0;
         var _loc7_:* = 0;
         var _loc8_:* = 0;
         var _loc9_:* = 0;
         var _loc10_:int = 0;
         if(KongregateStuff.isLoggedIntoSteam == false)
         {
            return;
         }
         if(this._fromBoughtBooster)
         {
            return;
         }
         var _loc2_:Date = new Date();
         if(!this._afterBooster && !this._secondOfRun)
         {
            ProfileState.instance.timeAtLastRpEarned -= HOURS_PER_RUN * 60 * 60 * 1000;
         }
         var _loc3_:Number = (_loc2_.valueOf() - ProfileState.instance.timeAtLastRpEarned) / 1000 / 60 / 60;
         if(Boolean(this._afterBooster) && !isNaN(this._afterBooster.sardineHours))
         {
            _loc3_ = this._afterBooster.sardineHours;
         }
         this.sardineHours = _loc3_;
         var _loc4_:Number = NumberUtils.interpolate2(0.25,1.5,1,36,_loc3_,0.8,true);
         if(_loc3_ < 1)
         {
            _loc4_ = 0.05 + 0.2 * Math.max(0,_loc3_);
         }
         if(Boolean(this._afterBooster) || this._secondOfRun)
         {
            _loc4_ *= 0.5;
         }
         Log.log("pickRpCards()","rpOdds:",_loc4_,",",_loc3_,"hours since last RP card earned.");
         while(_loc4_ > 0)
         {
            if(Math.random() <= _loc4_)
            {
               _loc5_ = 1;
               _loc6_ = 1;
               _loc7_ = 1;
               _loc8_ = 1;
               _loc9_ = 1;
               _loc1_ = new Vector.<String>();
               if(_loc3_ <= 1)
               {
                  _loc5_ = 7;
                  _loc6_ = 6;
                  _loc7_ = 3;
                  _loc8_ = 0;
                  _loc9_ = 0;
               }
               else if(_loc3_ <= 4)
               {
                  _loc5_ = 2;
                  _loc6_ = 12;
                  _loc7_ = 10;
                  _loc8_ = 3;
                  _loc9_ = 0;
               }
               else if(_loc3_ <= 8)
               {
                  _loc5_ = 0;
                  _loc6_ = 4;
                  _loc7_ = 6;
                  _loc8_ = 2;
                  _loc9_ = 0;
               }
               else if(_loc3_ <= 12)
               {
                  _loc5_ = 0;
                  _loc6_ = 1;
                  _loc7_ = 4;
                  _loc8_ = 5;
                  _loc9_ = 1;
               }
               else if(_loc3_ <= 24)
               {
                  _loc5_ = 0;
                  _loc6_ = 0;
                  _loc7_ = 2;
                  _loc8_ = 6;
                  _loc9_ = 2;
               }
               else if(_loc3_ <= 48)
               {
                  _loc5_ = 0;
                  _loc6_ = 0;
                  _loc7_ = 2;
                  _loc8_ = 10;
                  _loc9_ = 3;
               }
               else
               {
                  _loc5_ = 0;
                  _loc6_ = 0;
                  _loc7_ = 0;
                  _loc8_ = 10;
                  _loc9_ = 3;
               }
               while(_loc5_ > 0)
               {
                  _loc5_--;
                  _loc1_.push("rp1");
               }
               while(_loc6_ > 0)
               {
                  _loc6_--;
                  _loc1_.push("rp2");
               }
               while(_loc7_ > 0)
               {
                  _loc7_--;
                  _loc1_.push("rp3");
               }
               while(_loc8_ > 0)
               {
                  _loc8_--;
                  _loc1_.push("rp4");
               }
               while(_loc9_ > 0)
               {
                  _loc9_--;
                  _loc1_.push("rp5");
               }
               _loc10_ = 0;
               while(_loc10_ <= 120)
               {
                  _loc1_ = _loc1_.sort(VectorUtils.randomSort);
                  _loc10_++;
               }
               this.pickedCards.push(_loc1_[0]);
            }
            _loc4_--;
         }
      }
      
      protected function pickConsumableCards(param1:int) : void
      {
         var _loc3_:Number = NaN;
         var _loc2_:int = 0;
         while(_loc2_ < param1)
         {
            _loc3_ = Math.random();
            if(_loc3_ <= 0.25)
            {
               this.pickedCards.push("consumable1");
            }
            else if(_loc3_ <= 0.5)
            {
               this.pickedCards.push("consumable2");
            }
            else if(_loc3_ <= 0.75)
            {
               this.pickedCards.push("consumable3");
            }
            else
            {
               this.pickedCards.push("consumable4");
            }
            _loc2_++;
         }
      }
      
      protected function pickOmegaCards(param1:int) : void
      {
         var _loc2_:Vector.<String> = omegaItems;
         removeAlreadyOwnedItems(_loc2_);
         var _loc3_:int = 0;
         while(_loc3_ <= 25)
         {
            _loc2_ = _loc2_.sort(VectorUtils.randomSort);
            _loc3_++;
         }
         _loc3_ = 0;
         while(_loc3_ < param1)
         {
            if(_loc2_.length > 0)
            {
               while(this.pickedCards.indexOf(_loc2_[0]) >= 0)
               {
                  _loc2_.shift();
                  if(_loc2_.length <= 0)
                  {
                     return;
                  }
               }
               if(_loc2_.length <= 0)
               {
                  return;
               }
               this.pickedCards.push(_loc2_.shift());
            }
            _loc3_++;
         }
      }
   }
}

