import test from 'node:test';
import assert from 'node:assert/strict';
import {diagnose,advance} from './domain.mjs';
const profile={holder:'nonresident',services:'yes',channel:'both',units:'several',territory:'catalonia'};
test('review candidates depend on profile',()=>{const result=diagnose(profile);assert.match(result[0].name,/IRNR/);assert.ok(result.some(x=>x.name.includes('intermediarios')));assert.ok(result.some(x=>x.name==='Gestión por alojamiento'));assert.ok(!diagnose({...profile,channel:'direct'}).some(x=>x.name.includes('intermediarios')));});
test('invalid inputs rejected',()=>assert.throws(()=>diagnose({...profile,holder:'bad'})));
test('workflow blocks incomplete gates',()=>{for(const state of ['pending','review','authorization','ready','recorded'])assert.throws(()=>advance(state,{}));});
test('workflow progresses through all stages',()=>{let stage='pending';for(const checks of [{documents:true},{},{review:true},{authorization:true},{receipt:true}])stage=advance(stage,checks);assert.equal(stage,'recorded');});
