package src.steamapi
{
   import com.hurlant.util.Base64;
   import flash.utils.ByteArray;
   import lbg.anticheatengine.SafeBoolean;
   import lbg.anticheatengine.SafeNumber;
   import lbg.debug.Log;
   import src.KongregateStuff;
   import src.Main;
   import src.paidshop.BuyCompleteDialog;
   import src.paidshop.BuyCurrencyDialog2;
   import src.paidshop.SardinePack;
   import src.paidshop.SardinePacks;
   import src.system.Global;
   import src.system.Metrics;
   import src.system.ProfileState;
   import src.system.SaveLoadModule;
   
   public class PremiumContentManager
   {
      
      protected static var debugResetPremiumFileOngameLaunch:Boolean = false;
      
      protected static var _dialogCompleteQueue:Vector.<String> = new Vector.<String>();
      
      public function PremiumContentManager()
      {
         super();
      }
      
      // TAS local fallback (Steam backend unavailable in the TAS Ruffle hosts):
      // build a populated SafePremiumContentObject from the live ProfileState so
      // the stock changeSafePremium/changeItems/buy* validation and deltas work
      // against the local profile instead of null fields on a blank object.
      protected static function tasSafeFromProfile() : SafePremiumContentObject
      {
         var s:SafePremiumContentObject = SafePremiumContentObject.createNewWithInstatiateFields();
         var p:ProfileState = null;
         try { p = ProfileState.instance; } catch(_eTsP:Error) { p = null; }
         if(p == null) { return s; }
         try { s.consumableEarninator.value = p.consumableEarninator.value; } catch(_eTs1:Error) {}
         try { s.consumableFloatifier.value = p.consumableFloatifier.value; } catch(_eTs2:Error) {}
         try { s.consumableSpeedifier.value = p.consumableSpeedifier.value; } catch(_eTs3:Error) {}
         try { s.consumableSmashifier.value = p.consumableSmashifier.value; } catch(_eTs4:Error) {}
         try { s.sardines.value = p.sardines.value; } catch(_eTs5:Error) {}
         try { s.receivedTutorialGift.value = p.receivedTutorialGift.value; } catch(_eTs6:Error) {}
         try { s.gotSardinesForSupportKey.value = p.gotSardinesForSupportKey.value; } catch(_eTs7:Error) {}
         try { s.boughtBundle.value = p.boughtBundle.value; } catch(_eTs8:Error) {}
         try { s.boughtItems.value = p.boughtItems.value; } catch(_eTs9:Error) {}
         try { s.boughtUpgrades.value = p.boughtUpgrades.value; } catch(_eTs10:Error) {}
         try { s.boughtCheats.value = p.boughtCheats.value; } catch(_eTs11:Error) {}
         try { s.boughtTimeWarp.value = p.boughtTimeWarp.value; } catch(_eTs12:Error) {}
         try { s.boughtAutopilot.value = p.boughtAutopilot.value; } catch(_eTs13:Error) {}
         try { s.timeAtLastRpEarned = p.timeAtLastRpEarned; } catch(_eTs14:Error) {}
         try
         {
            if(p.steamTransactionsApplied != null)
            {
               var ti:int = 0;
               while(ti < p.steamTransactionsApplied.length)
               {
                  s.steamTransactionsApplied.push(String(p.steamTransactionsApplied[ti]));
                  ti++;
               }
            }
         }
         catch(_eTs15:Error) {}
         return s;
      }
      
      public static function getSafePremiumAndUpdateProfile() : SafePremiumContentObject
      {
         if(KongregateStuff.isLoggedIntoSteam == false)
         {
            Log.log("PremiumContentManager.getSafePremiumAndUpdateProfile() User not logged into steam - using TAS local profile store.");
            return tasSafeFromProfile();
         }
         createPremiumFileIfNoneExists();
         var _loc1_:SafePremiumContentObject = getSafePremiumContentObject();
         if(_loc1_)
         {
            updateProfileStatePremiumStuff(_loc1_);
            return _loc1_;
         }
         return new SafePremiumContentObject();
      }
      
      protected static function getSafePremiumContentObject() : SafePremiumContentObject
      {
         var ba:ByteArray = null;
         var saveObject:PremiumContentSaveObject = null;
         try
         {
            ba = LtF3FRESteamWorks.readFromFile(LtF3FRESteamWorks.PREMIUM_FILE_NAME);
            saveObject = PremiumContentSaveObject.createFromBase64ByteArray(ba);
            if(saveObject)
            {
               ProfileState.instance.premiumBackupBase64String = Base64.encodeByteArray(ba);
            }
            return saveObject.getValidatedPremiumData();
         }
         catch(e:Error)
         {
            Log.log("PremiumContentManager.getPremiumContentSaveObject() ERROR reading premium data",e.name,e.message);
         }
         return null;
      }
      
      protected static function updateProfileStatePremiumStuff(param1:SafePremiumContentObject) : void
      {
         var entryAlreadyExists:Boolean = false;
         var t:String = null;
         var tt:String = null;
         var safeContent:SafePremiumContentObject = param1;
         try
         {
            ProfileState.instance.consumableEarninator.value = safeContent.consumableEarninator.value;
            ProfileState.instance.consumableFloatifier.value = safeContent.consumableFloatifier.value;
            ProfileState.instance.consumableSpeedifier.value = safeContent.consumableSpeedifier.value;
            ProfileState.instance.consumableSmashifier.value = safeContent.consumableSmashifier.value;
            ProfileState.instance.sardines.value = safeContent.sardines.value;
            ProfileState.instance.receivedTutorialGift.value = safeContent.receivedTutorialGift.value;
            ProfileState.instance.gotSardinesForSupportKey.value = safeContent.gotSardinesForSupportKey.value;
            ProfileState.instance.boughtBundle.value = safeContent.boughtBundle.value;
            ProfileState.instance.boughtItems.value = safeContent.boughtItems.value;
            ProfileState.instance.boughtUpgrades.value = safeContent.boughtUpgrades.value;
            ProfileState.instance.boughtCheats.value = safeContent.boughtCheats.value;
            ProfileState.instance.boughtTimeWarp.value = safeContent.boughtTimeWarp.value;
            ProfileState.instance.boughtAutopilot.value = safeContent.boughtAutopilot.value;
            entryAlreadyExists = false;
            for each(t in safeContent.steamTransactionsApplied)
            {
               entryAlreadyExists = false;
               for each(tt in ProfileState.instance.steamTransactionsApplied)
               {
                  if(tt == t)
                  {
                     entryAlreadyExists = true;
                  }
               }
               if(entryAlreadyExists == false)
               {
                  ProfileState.instance.steamTransactionsApplied.push(t);
               }
            }
         }
         catch(e:Error)
         {
            Log.log("PremiumContentManager.getSafePremiumAndUpdateProfile() ERROR updating profile",e.name,e.message);
         }
      }
      
      protected static function createPremiumFileIfNoneExists() : Boolean
      {
         var profile:ProfileState = null;
         var success:Boolean = false;
         var backup:PremiumContentSaveObject = null;
         var safePremium:SafePremiumContentObject = null;
         if(LtF3FRESteamWorks.steamReady == false)
         {
            Log.log("createPremiumFileIfNoneExists() ERROR - Fres is not ready");
            return false;
         }
         try
         {
            if(LtF3FRESteamWorks.steam.fileExists(LtF3FRESteamWorks.PREMIUM_FILE_NAME) && getSafePremiumContentObject() != null && debugResetPremiumFileOngameLaunch == false)
            {
               return true;
            }
            debugResetPremiumFileOngameLaunch = false;
            profile = SaveLoadModule.loadProfileFromSaveFile();
            if(Boolean(profile) && Boolean(profile.base64ContentObject) && profile.base64ContentObject.length > 0)
            {
               try
               {
                  backup = new PremiumContentSaveObject();
                  backup.base64Checksums = profile.base64Checksums;
                  backup.base64ContentObject = profile.base64ContentObject;
                  backup.base64ManualValues = profile.base64ManualValues;
                  safePremium = backup.getValidatedPremiumData();
                  if(safePremium)
                  {
                     success = writeSafePremium(safePremium);
                     if(success)
                     {
                        Log.log("createPremiumFileIfNoneExists() No premium data could be read, backup was loaded successfully.");
                        getSafePremiumAndUpdateProfile();
                        return true;
                     }
                     Log.log("createPremiumFileIfNoneExists() ERROR - Could not create premium data from backup");
                     return false;
                  }
               }
               catch(e:Error)
               {
                  Log.log("createPremiumFileIfNoneExists() ERROR 2",e.errorID,e.name,e.message);
                  Log.log("createPremiumFileIfNoneExists() ERROR - Could not load backup premium data");
               }
            }
            else
            {
               Log.log("createPremiumFileIfNoneExists() No premium data found, no backup.");
               if(profile)
               {
                  if(profile.base64Checksums)
                  {
                     Log.log("createPremiumFileIfNoneExists() Backup1:",profile.base64Checksums.length);
                  }
                  if(profile.base64ContentObject)
                  {
                     Log.log("createPremiumFileIfNoneExists() Backup2:",profile.base64ContentObject.length);
                  }
                  if(profile.base64ManualValues)
                  {
                     Log.log("createPremiumFileIfNoneExists() Backup3:",profile.base64ManualValues.length);
                  }
               }
               else
               {
                  Log.log("createPremiumFileIfNoneExists() profile is null, no backup found.");
               }
            }
            success = writeSafePremium(SafePremiumContentObject.createNewWithInstatiateFields());
            if(success)
            {
               Log.log("createPremiumFileIfNoneExists() No premium data existed, one has been created.");
               getSafePremiumAndUpdateProfile();
               return true;
            }
            Log.log("createPremiumFileIfNoneExists() ERROR - Could not create premium data");
            return false;
         }
         catch(e:Error)
         {
            Log.log("createPremiumFileIfNoneExists() ERROR 1",e.errorID,e.name,e.message);
         }
         if(LtF3FRESteamWorks.steam.fileExists(LtF3FRESteamWorks.PREMIUM_FILE_NAME))
         {
            Log.log("createPremiumFileIfNoneExists() Ran with errors but the data appears to have been created.");
            return true;
         }
         Log.log("createPremiumFileIfNoneExists() Ran with errors and data could not be written");
         return false;
      }
      
      public static function writeSafePremium(param1:SafePremiumContentObject) : Boolean
      {
         var _loc3_:Boolean = false;
         if(!LtF3FRESteamWorks.steamReady)
         {
            // TAS local fallback: no Steam premium file is available; the
            // profile fields updated here are the local store, persisted by
            // the normal savedata.dat save.
            updateProfileStatePremiumStuff(param1);
            try { Main.saveGame(true); } catch(_eTsWrE:Error) {}
            return true;
         }
         var _loc2_:PremiumContentSaveObject = new PremiumContentSaveObject(param1);
         if(_loc2_.checkIfValid())
         {
            updateProfileStatePremiumStuff(param1);
            _loc3_ = LtF3FRESteamWorks.writeToFile(_loc2_.convertToBase64ByteArray(),LtF3FRESteamWorks.PREMIUM_FILE_NAME);
            if(_loc3_)
            {
               Log.log("writeSafePremium()",_loc2_.base64Checksums.length,_loc2_.base64ContentObject.length,_loc2_.base64ManualValues.length);
               ProfileState.instance.base64Checksums = _loc2_.base64Checksums;
               ProfileState.instance.base64ContentObject = _loc2_.base64ContentObject;
               ProfileState.instance.base64ManualValues = _loc2_.base64ManualValues;
               Main.saveGame(true);
            }
            return _loc3_;
         }
         Log.log("PremiumContentManager.setSafePremium() ERROR - Part of the save data is null or empty");
         return false;
      }
      
      public static function recordSardineTime(param1:Number) : Boolean
      {
         if(isNaN(param1) || param1 <= 0)
         {
            return false;
         }
         var _loc2_:SafePremiumContentObject = getSafePremiumAndUpdateProfile();
         if(_loc2_ == null)
         {
            return false;
         }
         if(param1 <= _loc2_.timeAtLastRpEarned)
         {
            return true;
         }
         _loc2_.timeAtLastRpEarned = param1;
         return writeSafePremium(_loc2_);
      }
      
      public static function changeSafePremium(param1:SafePremiumContentObject, param2:String) : Boolean
      {
         var _loc7_:String = null;
         var _loc8_:String = null;
         var _loc9_:int = 0;
         Log.log("changeSafePremium()");
         var _loc3_:SafePremiumContentObject = getSafePremiumAndUpdateProfile();
         var _loc4_:SafePremiumContentObject = getSafePremiumAndUpdateProfile();
         if(param1.boughtBundle)
         {
            _loc4_.boughtBundle.value = param1.boughtBundle.value;
         }
         if(param1.boughtItems)
         {
            _loc4_.boughtItems.value = param1.boughtItems.value;
         }
         if(param1.boughtCheats)
         {
            _loc4_.boughtCheats.value = param1.boughtCheats.value;
         }
         if(param1.boughtTimeWarp)
         {
            _loc4_.boughtTimeWarp.value = param1.boughtTimeWarp.value;
         }
         if(param1.boughtAutopilot)
         {
            _loc4_.boughtAutopilot.value = param1.boughtAutopilot.value;
         }
         if(param1.boughtUpgrades)
         {
            _loc4_.boughtUpgrades.value = param1.boughtUpgrades.value;
         }
         if(Boolean(param1.receivedTutorialGift) && param1.receivedTutorialGift.value)
         {
            _loc4_.receivedTutorialGift.value = true;
         }
         if(param1.consumableEarninator)
         {
            _loc4_.consumableEarninator.value += param1.consumableEarninator.value;
         }
         if(param1.consumableFloatifier)
         {
            _loc4_.consumableFloatifier.value += param1.consumableFloatifier.value;
         }
         if(param1.consumableSpeedifier)
         {
            _loc4_.consumableSpeedifier.value += param1.consumableSpeedifier.value;
         }
         if(param1.consumableSmashifier)
         {
            _loc4_.consumableSmashifier.value += param1.consumableSmashifier.value;
         }
         if(param1.sardines)
         {
            _loc4_.sardines.value += param1.sardines.value;
         }
         if(param1.gotSardinesForSupportKey)
         {
            _loc4_.gotSardinesForSupportKey.value = Math.max(_loc4_.gotSardinesForSupportKey.value,param1.gotSardinesForSupportKey.value);
         }
         if(_loc4_.consumableEarninator.value < 0 || _loc4_.consumableFloatifier.value < 0 || _loc4_.consumableSpeedifier.value < 0 || _loc4_.consumableSmashifier.value < 0)
         {
            Log.log("changeSafePremium() -> Trying to consume a consumable of <=0 count");
            return false;
         }
         if(_loc4_.sardines.value < 0)
         {
            Log.log("changeSafePremium() -> Not enough sardines for transaction");
            Metrics.packScreenOpened("not-enough",param2,Math.abs(_loc4_.sardines.value));
            new BuyCurrencyDialog2(Math.abs(_loc4_.sardines.value));
            return false;
         }
         var _loc5_:Boolean = false;
         if(param1.steamTransactionsApplied)
         {
            for each(_loc7_ in param1.steamTransactionsApplied)
            {
               _loc5_ = false;
               for each(_loc8_ in _loc4_.steamTransactionsApplied)
               {
                  if(_loc8_ == _loc7_)
                  {
                     _loc5_ = true;
                  }
               }
               if(_loc5_ == false)
               {
                  _loc4_.steamTransactionsApplied.push(_loc7_);
               }
            }
         }
         if(param1.consumableEarninator)
         {
            if(_loc4_.consumableEarninator.value != _loc3_.consumableEarninator.value + param1.consumableEarninator.value)
            {
               Log.log("changeSafePremium() ERROR - Earninators change did not apply coorectly");
               return false;
            }
         }
         if(param1.consumableFloatifier)
         {
            if(_loc4_.consumableFloatifier.value != _loc3_.consumableFloatifier.value + param1.consumableFloatifier.value)
            {
               Log.log("changeSafePremium() ERROR - Floatifier change did not apply coorectly");
               return false;
            }
         }
         if(param1.consumableSpeedifier)
         {
            if(_loc4_.consumableSpeedifier.value != _loc3_.consumableSpeedifier.value + param1.consumableSpeedifier.value)
            {
               Log.log("changeSafePremium() ERROR - Speedifier change did not apply coorectly");
               return false;
            }
         }
         if(param1.consumableSmashifier)
         {
            if(_loc4_.consumableSmashifier.value != _loc3_.consumableSmashifier.value + param1.consumableSmashifier.value)
            {
               Log.log("changeSafePremium() ERROR - Smashifier change did not apply coorectly");
               return false;
            }
         }
         if(param1.sardines)
         {
            if(_loc4_.sardines.value != _loc3_.sardines.value + param1.sardines.value)
            {
               Log.log("changeSafePremium() ERROR - Sardines change did not apply coorectly");
               return false;
            }
         }
         if(param1.gotSardinesForSupportKey)
         {
            if(_loc4_.gotSardinesForSupportKey.value != Math.max(_loc3_.gotSardinesForSupportKey.value,param1.gotSardinesForSupportKey.value))
            {
               Log.log("changeSafePremium() ERROR - SardinesForSupport change did not apply coorectly");
               return false;
            }
         }
         Log.log("***** changeSafePremium changes *****");
         if(_loc3_.boughtBundle.value != _loc4_.boughtBundle.value)
         {
            Log.log("boughtBundle =",_loc4_.boughtBundle.value);
         }
         if(_loc3_.boughtItems.value != _loc4_.boughtItems.value)
         {
            Log.log("boughtItems =",_loc4_.boughtItems.value);
         }
         if(_loc3_.boughtCheats.value != _loc4_.boughtCheats.value)
         {
            Log.log("boughtCheats =",_loc4_.boughtCheats.value);
         }
         if(_loc3_.boughtTimeWarp.value != _loc4_.boughtTimeWarp.value)
         {
            Log.log("boughtTimeWarp =",_loc4_.boughtTimeWarp.value);
         }
         if(_loc3_.boughtAutopilot.value != _loc4_.boughtAutopilot.value)
         {
            Log.log("boughtAutopilot =",_loc4_.boughtAutopilot.value);
         }
         if(_loc3_.boughtUpgrades.value != _loc4_.boughtUpgrades.value)
         {
            Log.log("boughtUpgrades =",_loc4_.boughtUpgrades.value);
         }
         if(_loc3_.receivedTutorialGift.value != _loc4_.receivedTutorialGift.value)
         {
            Log.log("receivedTutorialGift =",_loc4_.receivedTutorialGift.value);
         }
         if(_loc3_.consumableEarninator.value != _loc4_.consumableEarninator.value)
         {
            Log.log("consumableEarninator =",_loc4_.consumableEarninator.value);
         }
         if(_loc3_.consumableFloatifier.value != _loc4_.consumableFloatifier.value)
         {
            Log.log("consumableFloatifier =",_loc4_.consumableFloatifier.value);
         }
         if(_loc3_.consumableSpeedifier.value != _loc4_.consumableSpeedifier.value)
         {
            Log.log("consumableSpeedifier =",_loc4_.consumableSpeedifier.value);
         }
         if(_loc3_.consumableSmashifier.value != _loc4_.consumableSmashifier.value)
         {
            Log.log("consumableSmashifier =",_loc4_.consumableSmashifier.value);
         }
         if(_loc3_.sardines.value != _loc4_.sardines.value)
         {
            Log.log("sardines =",_loc4_.sardines.value);
         }
         if(_loc3_.gotSardinesForSupportKey.value != _loc4_.gotSardinesForSupportKey.value)
         {
            Log.log("gotSardinesForSupportKey =",_loc4_.gotSardinesForSupportKey.value);
         }
         if(_loc3_.steamTransactionsApplied.length != _loc4_.steamTransactionsApplied.length)
         {
            Log.log("steamTransactionsApplied =",_loc4_.steamTransactionsApplied.length);
            _loc9_ = 0;
            while(_loc9_ < _loc4_.steamTransactionsApplied.length)
            {
               Log.log("Transaction",_loc9_,_loc4_.steamTransactionsApplied[_loc9_]);
               _loc9_++;
            }
         }
         Log.log("***** changeSafePremium changes *****");
         var _loc6_:Boolean = writeSafePremium(_loc4_);
         if(_loc6_)
         {
            Metrics.sardinesChanged(param2,_loc3_,_loc4_);
         }
         return _loc6_;
      }
      
      public static function changeItems(param1:Number, param2:Number, param3:Number, param4:Number, param5:Number, param6:String) : Boolean
      {
         var item1:SafeNumber = null;
         var item2:SafeNumber = null;
         var item3:SafeNumber = null;
         var item4:SafeNumber = null;
         var item5:SafeNumber = null;
         var result:Boolean = false;
         var earninator:Number = param1;
         var floatifier:Number = param2;
         var speedifier:Number = param3;
         var smashifier:Number = param4;
         var sardines:Number = param5;
         var reason:String = param6;
         Log.log("changeItems()");
         try
         {
            if(!isNaN(earninator) && earninator != 0)
            {
               item1 = SafeNumber.creatwWithValueOf(earninator);
            }
            if(!isNaN(floatifier) && floatifier != 0)
            {
               item2 = SafeNumber.creatwWithValueOf(floatifier);
            }
            if(!isNaN(speedifier) && speedifier != 0)
            {
               item3 = SafeNumber.creatwWithValueOf(speedifier);
            }
            if(!isNaN(smashifier) && smashifier != 0)
            {
               item4 = SafeNumber.creatwWithValueOf(smashifier);
            }
            if(!isNaN(sardines) && sardines != 0)
            {
               item5 = SafeNumber.creatwWithValueOf(sardines);
            }
         }
         catch(e:Error)
         {
            Log.log("changeItems() ERROR - Failed to create the safe change values");
            return false;
         }
         try
         {
            result = PremiumContentManager.changeSafePremium(SafePremiumContentObject.createForConsumables(item1,item2,item3,item4,item5),reason);
         }
         catch(e:Error)
         {
            Log.log("changeItems() ERROR - Failed to apply change");
            return false;
         }
         if(item1)
         {
            item1.destroy();
         }
         if(item2)
         {
            item2.destroy();
         }
         if(item3)
         {
            item3.destroy();
         }
         if(item4)
         {
            item4.destroy();
         }
         if(item5)
         {
            item5.destroy();
         }
         return result;
      }
      
      public static function buyPremiumContent(param1:Number, param2:Boolean = false, param3:Boolean = false, param4:Boolean = false, param5:Boolean = false, param6:Boolean = false, param7:Boolean = false) : Boolean
      {
         var _loc8_:SafePremiumContentObject = new SafePremiumContentObject();
         if(isNaN(param1) || param1 <= 0)
         {
            Log.log("buyPremiumContent() ERROR - cost is NaN or <= 0");
            return false;
         }
         _loc8_.sardines = SafeNumber.creatwWithValueOf(-param1);
         if(param2)
         {
            _loc8_.boughtBundle = new SafeBoolean(true);
            _loc8_.consumableEarninator = SafeNumber.creatwWithValueOf(5);
            _loc8_.consumableFloatifier = SafeNumber.creatwWithValueOf(5);
            _loc8_.consumableSpeedifier = SafeNumber.creatwWithValueOf(5);
            _loc8_.consumableSmashifier = SafeNumber.creatwWithValueOf(5);
         }
         if(param3)
         {
            _loc8_.boughtCheats = new SafeBoolean(true);
         }
         if(param4)
         {
            _loc8_.boughtUpgrades = new SafeBoolean(true);
         }
         if(param5)
         {
            _loc8_.boughtItems = new SafeBoolean(true);
         }
         if(param6)
         {
            _loc8_.boughtTimeWarp = new SafeBoolean(true);
         }
         if(param7)
         {
            _loc8_.boughtAutopilot = new SafeBoolean(true);
         }
         var _loc9_:Boolean = ProfileState.instance.boughtItems.value;
         var _loc10_:Boolean = ProfileState.instance.boughtUpgrades.value;
         var _loc11_:Boolean = ProfileState.instance.boughtCheats.value;
         var _loc12_:Boolean = ProfileState.instance.boughtTimeWarp.value;
         var _loc13_:Boolean = ProfileState.instance.boughtAutopilot.value;
         var _loc14_:String = param2 ? "bundle" : (param3 ? "cheats" : (param4 ? "upgrades" : (param5 ? "items" : (param7 ? "autopilot" : "time-warp"))));
         var _loc15_:Boolean = PremiumContentManager.changeSafePremium(_loc8_,_loc14_);
         _loc8_.destroy();
         if(_loc15_)
         {
            if(param2)
            {
               new BuyCompleteDialog("bundle",runBuyCompleteDialogQueue);
               if(!_loc9_)
               {
                  _dialogCompleteQueue.push("extraItems");
               }
               if(!_loc10_)
               {
                  _dialogCompleteQueue.push("extraUpgrades2");
               }
               if(!_loc11_)
               {
                  _dialogCompleteQueue.push("cheatOptions2");
               }
               if(!_loc12_)
               {
                  _dialogCompleteQueue.push("timeWarp2");
               }
               if(!_loc13_)
               {
                  _dialogCompleteQueue.push("autopilot");
               }
            }
            else if(param3)
            {
               if(!_loc11_)
               {
                  _dialogCompleteQueue.push("cheatOptions2");
               }
               new BuyCompleteDialog("cheatOptions",runBuyCompleteDialogQueue);
            }
            else if(param4)
            {
               if(!_loc10_)
               {
                  _dialogCompleteQueue.push("extraUpgrades2");
               }
               new BuyCompleteDialog("extraUpgrades",runBuyCompleteDialogQueue);
            }
            else if(param5)
            {
               new BuyCompleteDialog("extraItems",runBuyCompleteDialogQueue);
            }
            else if(param7)
            {
               new BuyCompleteDialog("autopilot",runBuyCompleteDialogQueue);
            }
            else if(param6)
            {
               if(!_loc12_)
               {
                  _dialogCompleteQueue.push("timeWarp2");
               }
               new BuyCompleteDialog("timeWarp",runBuyCompleteDialogQueue);
            }
         }
         return _loc15_;
      }
      
      public static function runBuyCompleteDialogQueue() : void
      {
         if(Boolean(_dialogCompleteQueue) && _dialogCompleteQueue.length >= 1)
         {
            new BuyCompleteDialog(_dialogCompleteQueue.shift(),runBuyCompleteDialogQueue);
         }
      }
      
      public static function buyItems(param1:Number, param2:Number, param3:Number, param4:Number) : Boolean
      {
         Log.log("BuyItems()");
         if(isNaN(param1))
         {
            param1 = 0;
         }
         if(isNaN(param2))
         {
            param2 = 0;
         }
         if(isNaN(param3))
         {
            param3 = 0;
         }
         if(isNaN(param4))
         {
            param4 = 0;
         }
         param1 = Math.max(0,param1);
         param2 = Math.max(0,param2);
         param3 = Math.max(0,param3);
         param4 = Math.max(0,param4);
         var _loc5_:Number = (param1 + param2 + param3 + param4) * Global.PREMIUM_CONSUMABLE_COST;
         var _loc6_:Boolean = PremiumContentManager.changeItems(param1,param2,param3,param4,-_loc5_,"power");
         if(_loc6_)
         {
            if(param1 > 0)
            {
               new BuyCompleteDialog("power1",runBuyCompleteDialogQueue);
            }
            else if(param2 > 0)
            {
               new BuyCompleteDialog("power2",runBuyCompleteDialogQueue);
            }
            else if(param3 > 0)
            {
               new BuyCompleteDialog("power3",runBuyCompleteDialogQueue);
            }
            else if(param4 > 0)
            {
               new BuyCompleteDialog("power4",runBuyCompleteDialogQueue);
            }
         }
         return _loc6_;
      }
      
      public static function buyPowerPack() : Boolean
      {
         var _loc1_:Number = Global.POWER_PACK_COUNT;
         var _loc2_:Boolean = PremiumContentManager.changeItems(_loc1_,_loc1_,_loc1_,_loc1_,-Global.POWER_PACK_COST,"power-pack");
         if(_loc2_)
         {
            new BuyCompleteDialog("powerPack",runBuyCompleteDialogQueue);
         }
         return _loc2_;
      }
      
      public static function applyMtx(param1:String, param2:String, param3:String = null) : Boolean
      {
         var safeData:SafePremiumContentObject = null;
         var t:String = null;
         var sardinesAmount:Number = NaN;
         var pack:SardinePack = null;
         var sardines:SafeNumber = null;
         var change:SafePremiumContentObject = null;
         var success:Boolean = false;
         var orderID:String = param1;
         var packageID:String = param2;
         var orderSardines:String = param3;
         try
         {
            safeData = getSafePremiumAndUpdateProfile();
            if(ProfileState.instance.steamTransactionsApplied.length != safeData.steamTransactionsApplied.length)
            {
               Log.log("PremiumContentManager.applyMtx() - ProfileState and safe data have different lengths");
            }
            for each(t in ProfileState.instance.steamTransactionsApplied)
            {
               if(t == orderID)
               {
                  Log.log("PremiumContentManager.applyMtx() - Already applied order",orderID,"package:",packageID);
                  return true;
               }
            }
            for each(t in safeData.steamTransactionsApplied)
            {
               if(t == orderID)
               {
                  Log.log("PremiumContentManager.applyMtx() - Already applied order",orderID,"package:",packageID);
                  return true;
               }
            }
         }
         catch(e:Error)
         {
            Log.log("PremiumContentManager.applyMtx() ERROR trying to get and verify SafePremiumContentObject",e.name,e.message,e.errorID);
         }
         try
         {
            sardinesAmount = 0;
            pack = SardinePacks.find(int(packageID));
            if(orderSardines != null && int(orderSardines) > 0)
            {
               sardinesAmount = int(orderSardines);
            }
            else
            {
               if(!pack)
               {
                  Log.log("PremiumContentManager.applyMtx() ERROR - Unknown packageID:",packageID);
                  return false;
               }
               sardinesAmount = pack.sardines;
            }
         }
         catch(e:Error)
         {
            Log.log("PremiumContentManager.applyMtx() ERROR trying to determine sardines amount",e.name,e.message,e.errorID);
         }
         try
         {
            Log.log("Going to apply mtx",orderID,"with value of",sardinesAmount);
            sardines = SafeNumber.creatwWithValueOf(sardinesAmount);
            change = SafePremiumContentObject.createForConsumables(null,null,null,null,sardines);
            if(change.steamTransactionsApplied == null)
            {
               change.steamTransactionsApplied = new Vector.<String>();
            }
            change.steamTransactionsApplied.push(orderID);
            success = PremiumContentManager.changeSafePremium(change,"pack");
            if(sardines)
            {
               sardines.destroy();
            }
            if(success)
            {
               Log.log("Successfully applied order #" + orderID,"package:",packageID);
            }
            else
            {
               Log.log("Failed to apply order #" + orderID,"package:",packageID);
            }
            return success;
         }
         catch(e:Error)
         {
            Log.log("PremiumContentManager.applyMtx() ERROR trying to apply mtx",e.name,e.message,e.errorID);
         }
         return false;
      }
   }
}

