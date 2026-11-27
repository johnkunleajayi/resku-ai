public with sharing class ReskuAgentforceProgress {
 public class Input { @InvocableVariable(required=true label='Affected Business Id') public String affectedBusinessId; }
 public class Output { @InvocableVariable(label='Progress List') public String progressList; }
 @InvocableMethod(label='Resku Get Recovery Progress' description='Read-only recovery progress retrieval for an affected business')
 public static List<Output> retrieve(List<Input> inputs) {
  Set<Id> ids=new Set<Id>();List<Id> orderIds=new List<Id>();
  if(inputs==null || inputs.isEmpty() || inputs.size()>20) throw new IllegalArgumentException('Supply 1 to 20 business IDs');
  for(Input i:inputs){
   if(i==null || String.isBlank(i.affectedBusinessId)) throw new IllegalArgumentException('Business ID required');
   Id x;
   try{x=Id.valueOf(i.affectedBusinessId.trim());}catch(Exception e){throw new IllegalArgumentException('Invalid business ID');}
   if(x.getSObjectType()!=Resku_Affected_Business__c.SObjectType) throw new IllegalArgumentException('Expected affected business ID');
   ids.add(x);orderIds.add(x);
  }
  Map<Id,Resku_Affected_Business__c> visible=new Map<Id,Resku_Affected_Business__c>([
   SELECT Id FROM Resku_Affected_Business__c WHERE Id IN :ids WITH USER_MODE
  ]);
  Set<Id> visibleIds=visible.keySet();
  Map<Id,List<Object>> grouped=new Map<Id,List<Object>>();
  for(Resku_Recovery_Progress__c p:[
   SELECT Id,Name,Affected_Business__c,Recovery_Stage__c,Progress_Notes__c,
   Evidence_Reference__c,Assistance_Type__c,Assistance_Value__c,Outstanding_Needs__c,
   Recorded_At__c,Recorded_By__c FROM Resku_Recovery_Progress__c
   WHERE Affected_Business__c IN :visibleIds WITH USER_MODE ORDER BY Recorded_At__c DESC LIMIT 200
  ]){
   if(!grouped.containsKey(p.Affected_Business__c))grouped.put(p.Affected_Business__c,new List<Object>());
   grouped.get(p.Affected_Business__c).add(new Map<String,Object>{
    'id'=>p.Id,'name'=>p.Name,'stageAtEntry'=>p.Recovery_Stage__c,
    'progressNotes'=>p.Progress_Notes__c,'evidenceReference'=>p.Evidence_Reference__c,
    'evidenceVerified'=>false,'assistanceType'=>p.Assistance_Type__c,
    'assistanceValueNGN'=>p.Assistance_Value__c,'outstandingNeeds'=>p.Outstanding_Needs__c,
    'recordedAt'=>p.Recorded_At__c,'recordedByUserId'=>p.Recorded_By__c
   });
  }
  List<Output> results=new List<Output>();
  for(Id idValue:orderIds){
   Output o=new Output();o.progressList=JSON.serialize(new Map<String,Object>{
    'affectedBusinessId'=>idValue,'found'=>visible.containsKey(idValue),
    'evidenceTier'=>'Recorded; evidence references not independently verified',
    'progressEntries'=>grouped.containsKey(idValue)?grouped.get(idValue):new List<Object>()
   });results.add(o);
  }
  return results;
 }
}