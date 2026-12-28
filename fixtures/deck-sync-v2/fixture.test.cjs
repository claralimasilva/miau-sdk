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
