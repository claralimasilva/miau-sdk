const test = require('node:test');
const assert = require('node:assert/strict');
const fixture = require('./cases.json');

function checkFixture(f,eq,ok){
 const rows=f.portable.decks[0].rows,d=f.portable.decks[0],s=f.scenarios;
 eq(f.schema,2);eq(f.portable.schema,2);
 eq(rows.filter(x=>x.board==="Commander").length,2);
 eq(new Set(rows.map(x=>x.id)).size,rows.length);
 for(const r of rows){
  ok(/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/.test(r.id));
  eq(Object.keys(r).sort(),["id","name","board","count","owned","note","functions","oracleId","printingId","artPrintingId","printingRef"].sort());
  ok(r.owned<=r.count && r.count>0);
 }
 const considered=rows.find(x=>x.board==="Considering");
 ok(considered);ok(considered.note.includes("🐈\n"));
 eq(considered.functions,null);ok(considered.artPrintingId!==null);
 eq(s.promotion.request.changes,[{type:"putRow",row:{...considered,board:"Main"}}]);
 eq(s.promotion.expected.row,{...considered,board:"Main"});
 eq(s.promotion.expected.tombstones,[]);
 eq(s.removal.request.changes,[{type:"removeRow",rowId:considered.id}]);
 eq(s.removal.expected.tombstones,[considered.id]);
 eq(s.resurrection.request.changes,[{type:"putRow",row:considered}]);
 eq(s.resurrection.expected.status,409);eq(s.resurrection.expected.unchanged,true);
 eq(s.resurrection.expected.revision,s.removal.expected.revision);
 eq(s.resurrection.expected.cursor,s.removal.expected.cursor);
 eq(s.promotion.request.expectedRevision,f.initial.revision);
 eq(s.promotion.expected.revision,(BigInt(f.initial.revision)+1n).toString());
 eq(s.promotion.expected.cursor,(BigInt(f.initial.cursor)+1n).toString());
 eq(s.removal.request.expectedRevision,s.promotion.expected.revision);
 eq(s.removal.expected.revision,(BigInt(s.promotion.expected.revision)+1n).toString());
 eq(s.removal.expected.cursor,(BigInt(s.promotion.expected.cursor)+1n).toString());
 ok(BigInt(f.initial.revision)>BigInt(Number.MAX_SAFE_INTEGER));
 eq(s.staleCAS.expected.actualRevision,s.removal.expected.revision);
 ok(BigInt(s.staleCAS.request.expectedRevision)<BigInt(s.staleCAS.expected.actualRevision));
 eq(s.downgrade.expected.error,"schema_upgrade_required");
 eq(s.legacyClient.expected.requiredSchema,2);
 eq(s.negotiate.expected.generation,f.initial.generation);
 eq(s.negotiate.expected.consentEpoch,f.initial.consentEpoch);
 for(const k of ["promotion","removal","resurrection","staleCAS"]){eq(s[k].request.schema,2);eq(s[k].request.deckId,d.id);eq(s[k].request.generation,f.initial.generation);eq(s[k].request.consentEpoch,f.initial.consentEpoch);}
 eq(new Set(["promotion","removal","resurrection","staleCAS"].map(k=>s[k].request.opId)).size,4);
 eq(s.unsupportedNative.expected,{preserveEnvelope:true,blockWrites:true,doNotCollapse:true});
}

test('v2 fixture preserves row identity, exact CAS, tombstones and negotiated version', () => {
  checkFixture(fixture, assert.deepEqual, assert.ok);
});

function checkConsentFixture(f,eq,ok){
 const sc=f.scenarios,c=sc.consent,initial=f.initial;
 eq(sc.staleCAS.expected.deleted,false);eq(sc.downgrade.expected.requiredSchema,2);
 const disabled=c.initialDisabled;
 eq(disabled.request,{schema:2,enabled:false,expectedGeneration:null,expectedConsentEpoch:null});
 eq(disabled.expected,{response:{schema:2,generation:null,consentEpoch:null,consentEnabled:false},spaceCreated:false});
 eq(c.staleGeneration.request.expectedConsentEpoch,initial.consentEpoch);
 eq(c.staleGeneration.request.enabled,true);
 ok(c.staleGeneration.request.expectedGeneration!==initial.generation);
 eq(c.staleGeneration.expected,{status:409,error:"resync_required",unchanged:true});
 eq(c.noOp.request.expectedConsentEpoch,initial.consentEpoch);
 eq(c.noOp.request.expectedGeneration,initial.generation);
 eq(c.noOp.expected.response.consentEpoch,initial.consentEpoch);
 eq(c.noOp.expected.changed,false);
 eq(c.revoke.request.enabled,false);
 eq(c.revoke.request.expectedConsentEpoch,initial.consentEpoch);
 eq(c.revoke.request.expectedGeneration,initial.generation);
 eq(c.revoke.expected.response.consentEnabled,false);
 eq(c.revoke.expected.response.consentEpoch,(BigInt(initial.consentEpoch)+1n).toString());
 eq(c.staleEpoch.request.expectedGeneration,initial.generation);
 eq(c.staleEpoch.expected.currentConsentEpoch,c.revoke.expected.response.consentEpoch);
 ok(c.staleEpoch.request.expectedConsentEpoch!==c.staleEpoch.expected.currentConsentEpoch);
 eq(c.staleEpoch.expected.status,409);eq(c.staleEpoch.expected.unchanged,true);
 eq(c.reconsent.request.expectedConsentEpoch,c.revoke.expected.response.consentEpoch);
 eq(c.reconsent.request.expectedGeneration,initial.generation);
 eq(c.reconsent.request.enabled,true);
 eq(c.reconsent.expected.response.generation,initial.generation);
 eq(c.reconsent.expected.response.consentEpoch,(BigInt(c.revoke.expected.response.consentEpoch)+1n).toString());
 eq(c.archivedV1Receipt.receipt.schema,1);
 eq(c.archivedV1Receipt.request.schema,2);
 eq(c.archivedV1Receipt.receipt.opId,c.archivedV1Receipt.request.opId);
 ok(c.archivedV1Receipt.receipt.generation!==c.archivedV1Receipt.request.generation);
 eq(c.archivedV1Receipt.expected,{status:409,error:"resync_required",unchanged:true});
}

test('v2 consent fixture fences generation and epoch including no-op and archived receipt', () => {
  checkConsentFixture(fixture, assert.deepEqual, assert.ok);
});
