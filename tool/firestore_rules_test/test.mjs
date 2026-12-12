import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { doc, setDoc, getDoc, updateDoc, deleteDoc, writeBatch, collection, query, where, getDocs, arrayUnion, arrayRemove, increment, runTransaction } from 'firebase/firestore';

const env = await initializeTestEnvironment({ projectId: 'demo-imtidad', firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8085 } });
const db = (uid) => env.authenticatedContext(uid).firestore();
let ok = 0, ko = 0;
async function t(name, p) { try { await p; ok++; console.log('OK ', name); } catch (e) { ko++; console.log('FAIL', name, e.message); } }

const A = db('a'), B = db('b'), C = db('c');
const group = { name: 'Famille', code: 'ABCDEF', ownerUid: 'a', split: 'juz', riwaya: 'hafs', round: 1, memberUids: ['a'], leaderboard: false };
// création (comme dans l'app : transaction)
await t('create group+code+member', assertSucceeds(runTransaction(A, async (tr) => {
  const c = doc(A, 'codes/ABCDEF'); await tr.get(c);
  tr.set(doc(A, 'groups/g1'), { ...group, createdAt: new Date() });
  tr.set(c, { gid: 'g1' });
  tr.set(doc(A, 'groups/g1/members/a'), { name: 'Amina', doneCount: 0 });
})));
await t('code pris par autrui refusé', assertFails(setDoc(doc(B, 'codes/ABCDEF'), { gid: 'gx' })));
await t('lire code', assertSucceeds(getDoc(doc(B, 'codes/ABCDEF'))));
await t('lister codes refusé', assertFails(getDocs(collection(B, 'codes'))));
await t('non-membre ne lit pas le cercle', assertFails(getDoc(doc(B, 'groups/g1'))));
// rejoindre
let bt = writeBatch(B); bt.update(doc(B, 'groups/g1'), { memberUids: arrayUnion('b') }); bt.set(doc(B, 'groups/g1/members/b'), { name: 'Bilal', doneCount: 0 });
await t('rejoindre', assertSucceeds(bt.commit()));
await t('membre lit', assertSucceeds(getDoc(doc(B, 'groups/g1'))));
await t('liste mes cercles', assertSucceeds(getDocs(query(collection(B, 'groups'), where('memberUids', 'array-contains', 'b')))));
await t('ajouter quelqu\'un d\'autre refusé', assertFails(updateDoc(doc(C, 'groups/g1'), { memberUids: arrayUnion('c', 'd') })));
await t('membre ne renomme pas', assertFails(updateDoc(doc(B, 'groups/g1'), { name: 'X' })));
await t('créatrice renomme', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { name: 'Famille 2' })));
await t('créatrice classement', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { leaderboard: true })));
// parts
await t('prendre part', assertSucceeds(runTransaction(B, async (tr) => { const r = doc(B, 'groups/g1/parts/1_1'); await tr.get(r); tr.set(r, { number: 1, round: 1, uid: 'b', name: 'Bilal', done: false }); })));
await t('prendre part au nom d\'autrui refusé', assertFails(setDoc(doc(B, 'groups/g1/parts/1_2'), { number: 2, round: 1, uid: 'a', name: 'A', done: false })));
await t('mauvais id refusé', assertFails(setDoc(doc(B, 'groups/g1/parts/1_9'), { number: 2, round: 1, uid: 'b', name: 'B', done: false })));
await t('part 31 refusée (juz)', assertFails(setDoc(doc(B, 'groups/g1/parts/1_31'), { number: 31, round: 1, uid: 'b', name: 'B', done: false })));
await t('reprendre une part prise refusé', assertFails(setDoc(doc(A, 'groups/g1/parts/1_1'), { number: 1, round: 1, uid: 'a', name: 'A', done: false })));
bt = writeBatch(B); bt.update(doc(B, 'groups/g1/parts/1_1'), { done: true }); bt.update(doc(B, 'groups/g1/members/b'), { doneCount: increment(1) });
await t('cocher sa part', assertSucceeds(bt.commit()));
await t('cocher la part d\'autrui refusé', assertFails(updateDoc(doc(A, 'groups/g1/parts/1_1'), { done: false })));
await t('lire parts du tour', assertSucceeds(getDocs(query(collection(B, 'groups/g1/parts'), where('round', '==', 1)))));
await t('non-membre ne lit pas les parts', assertFails(getDocs(query(collection(C, 'groups/g1/parts'), where('round', '==', 1)))));
await t('khatma suivante', assertSucceeds(updateDoc(doc(B, 'groups/g1'), { round: 2 })));
await t('sauter une khatma refusé', assertFails(updateDoc(doc(B, 'groups/g1'), { round: 4 })));
// changer son nom
bt = writeBatch(B); bt.update(doc(B, 'groups/g1/members/b'), { name: 'Bilal B' }); bt.update(doc(B, 'groups/g1/parts/1_1'), { name: 'Bilal B' });
await t('changer mon nom', assertSucceeds(bt.commit()));
// C rejoint puis la créatrice le retire
bt = writeBatch(C); bt.update(doc(C, 'groups/g1'), { memberUids: arrayUnion('c') }); bt.set(doc(C, 'groups/g1/members/c'), { name: 'C', doneCount: 0 });
await t('C rejoint', assertSucceeds(bt.commit()));
await t('C prend une part', assertSucceeds(setDoc(doc(C, 'groups/g1/parts/2_3'), { number: 3, round: 2, uid: 'c', name: 'C', done: false })));
const pend = await getDocs(query(collection(A, 'groups/g1/parts'), where('round', '==', 2), where('uid', '==', 'c')));
bt = writeBatch(A); pend.docs.forEach(d => bt.delete(d.ref)); bt.delete(doc(A, 'groups/g1/members/c')); bt.update(doc(A, 'groups/g1'), { memberUids: arrayRemove('c') });
await t('créatrice retire C', assertSucceeds(bt.commit()));
await t('B ne peut pas retirer A', assertFails(updateDoc(doc(B, 'groups/g1'), { memberUids: arrayRemove('a') })));
// la créatrice part : transmet puis se retire
await t('transmettre', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { ownerUid: 'b' })));
bt = writeBatch(A); bt.delete(doc(A, 'groups/g1/members/a')); bt.update(doc(A, 'groups/g1'), { memberUids: arrayRemove('a') });
await t('A quitte', assertSucceeds(bt.commit()));
// B supprime
for (const sub of ['parts', 'members']) { const s = await getDocs(collection(B, 'groups/g1/' + sub)); const b2 = writeBatch(B); s.docs.forEach(d => b2.delete(d.ref)); await t('suppr ' + sub, assertSucceeds(b2.commit())); }
bt = writeBatch(B); bt.delete(doc(B, 'codes/ABCDEF')); bt.delete(doc(B, 'groups/g1'));
await t('supprimer cercle + code', assertSucceeds(bt.commit()));
// ---- cercles répartis (khatma du jour) ----
const daily = { name: 'Jour', code: 'DDDDDD', ownerUid: 'a', split: 'hizb', riwaya: 'hafs', round: 0, memberUids: ['a'], leaderboard: false, kind: 'daily', target: 3, delayDays: 0, total: 60, roundMembers: [], roundStart: null, deadline: null };
await t('créer khatma du jour (round 0)', assertSucceeds(runTransaction(A, async (tr) => {
  const c = doc(A, 'codes/DDDDDD'); await tr.get(c);
  tr.set(doc(A, 'groups/d1'), { ...daily, createdAt: new Date() });
  tr.set(c, { gid: 'd1' });
  tr.set(doc(A, 'groups/d1/members/a'), { name: 'A', doneCount: 0 });
})));
await t('khatma du jour en round 1 refusée', assertFails(setDoc(doc(A, 'groups/d2'), { ...daily, round: 1 })));
await t('type inconnu refusé', assertFails(setDoc(doc(A, 'groups/d3'), { ...daily, kind: 'x' })));
await t('délai invalide refusé', assertFails(setDoc(doc(A, 'groups/d4'), { ...daily, delayDays: 5 })));
for (const [u, D] of [['b', B], ['c', C]]) {
  const b2 = writeBatch(D); b2.update(doc(D, 'groups/d1'), { memberUids: arrayUnion(u) }); b2.set(doc(D, 'groups/d1/members/' + u), { name: u.toUpperCase(), doneCount: 0 });
  await t(u + ' rejoint la khatma du jour', assertSucceeds(b2.commit()));
}
await t('ancienne façon de passer au tour suivant refusée', assertFails(updateDoc(doc(B, 'groups/d1'), { round: 1 })));
await t('lancer avec d\'autres membres refusé', assertFails(updateDoc(doc(B, 'groups/d1'), { round: 1, roundMembers: ['b', 'c'], roundStart: 1, deadline: 2 })));
const past = Date.now() - 1000, future = Date.now() + 3600e3;
await t('un membre lance la khatma', assertSucceeds(updateDoc(doc(B, 'groups/d1'), { round: 1, roundMembers: ['a', 'b', 'c'], roundStart: Date.now(), deadline: future })));
// tranches : 1 → a, 2 → b, 3 → c
await t('marquer lue sa tranche', assertSucceeds(runTransaction(C, async (tr) => {
  const r = doc(C, 'groups/d1/parts/1_3'); await tr.get(r);
  tr.set(r, { number: 3, round: 1, uid: 'c', name: 'C', done: true });
  tr.update(doc(C, 'groups/d1/members/c'), { doneCount: increment(1) });
})));
await t('marquer la tranche d\'autrui refusé', assertFails(setDoc(doc(C, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'c', name: 'C', done: true })));
await t('tranche 4 inexistante refusée', assertFails(setDoc(doc(C, 'groups/d1/parts/1_4'), { number: 4, round: 1, uid: 'c', name: 'C', done: true })));
await t('reprendre avant l\'échéance refusé', assertFails(setDoc(doc(C, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'c', name: 'C', done: false, takenFrom: 'a' })));
await env.withSecurityRulesDisabled(async (c) => { await updateDoc(doc(c.firestore(), 'groups/d1'), { deadline: past }); });
await t('reprendre en se trompant de personne refusé', assertFails(setDoc(doc(C, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'c', name: 'C', done: false, takenFrom: 'b' })));
await t('lire à sa place après l\'échéance', assertSucceeds(setDoc(doc(C, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'c', name: 'C', done: false, takenFrom: 'a' })));
await t('cocher la tranche reprise', assertSucceeds(updateDoc(doc(C, 'groups/d1/parts/1_1'), { done: true })));
await t('A ne coche plus sa tranche reprise', assertFails(setDoc(doc(A, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'a', name: 'A', done: true })));
await t('B marque lue sa tranche en retard', assertSucceeds(setDoc(doc(B, 'groups/d1/parts/1_2'), { number: 2, round: 1, uid: 'b', name: 'B', done: true })));
await t('khatma suivante (réparti)', assertSucceeds(updateDoc(doc(A, 'groups/d1'), { round: 2, roundMembers: ['a', 'b', 'c'], roundStart: Date.now(), deadline: future })));
await t('doublon de lancement refusé', assertFails(updateDoc(doc(A, 'groups/d1'), { round: 2, roundMembers: ['a', 'b', 'c'], roundStart: Date.now(), deadline: future })));
// tour 2 : 1 → b, 2 → c, 3 → a (rotation)
await t('rotation : A a la tranche 3', assertSucceeds(setDoc(doc(A, 'groups/d1/parts/2_3'), { number: 3, round: 2, uid: 'a', name: 'A', done: true })));
await t('rotation : A n\'a plus la tranche 1', assertFails(setDoc(doc(A, 'groups/d1/parts/2_1'), { number: 1, round: 2, uid: 'a', name: 'A', done: true })));
// C part : sa tranche peut être reprise sans attendre l'échéance
bt = writeBatch(C); bt.delete(doc(C, 'groups/d1/members/c')); bt.update(doc(C, 'groups/d1'), { memberUids: arrayRemove('c') });
await t('C quitte', assertSucceeds(bt.commit()));
await t('reprendre la tranche d\'une personne partie', assertSucceeds(setDoc(doc(B, 'groups/d1/parts/2_2'), { number: 2, round: 2, uid: 'b', name: 'B', done: false, takenFrom: 'c' })));
// entrée libre : créée en attente, pages
await t('créer entrée libre', assertSucceeds(setDoc(doc(A, 'groups/o1'), { ...daily, code: 'OOOOOO', kind: 'open', target: 0, delayDays: 7, total: 604 })));
// signalements
const rep = { kind: 'verse', target: '2:255', reason: 'verseText', details: 'x', riwaya: 'hafs', extra: {}, reporterUid: 'b', status: 'new', createdAt: new Date() };
await t('envoyer un signalement', assertSucceeds(setDoc(doc(B, 'reports/r1'), rep)));
await t('signalement au nom d\'autrui refusé', assertFails(setDoc(doc(B, 'reports/r2'), { ...rep, reporterUid: 'a' })));
await t('signalement trop long refusé', assertFails(setDoc(doc(B, 'reports/r3'), { ...rep, details: 'x'.repeat(501) })));
await t('lire les signalements refusé (non admin)', assertFails(getDoc(doc(B, 'reports/r1'))));
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'admins/z'), {}); });
const Z = db('z');
await t('admin lit', assertSucceeds(getDoc(doc(Z, 'reports/r1'))));
await t('admin marque traité', assertSucceeds(updateDoc(doc(Z, 'reports/r1'), { status: 'done' })));
// messages du formulaire
const msg = { topic: 'question', message: 'Salam', email: '', lang: 'fr', version: '0.1.0+1', senderUid: 'b', status: 'new', createdAt: new Date() };
await t('envoyer un message', assertSucceeds(setDoc(doc(B, 'messages/m1'), msg)));
await t('message vide refusé', assertFails(setDoc(doc(B, 'messages/m2'), { ...msg, message: '' })));
await t('lire les messages refusé (non admin)', assertFails(getDoc(doc(B, 'messages/m1'))));
await t('admin lit les messages', assertSucceeds(getDoc(doc(Z, 'messages/m1'))));
// testeurs toujours OK
await t('testeur', assertSucceeds(setDoc(doc(A, 'testers/a'), { name: 'A', updatedAt: new Date(), hafs: {}, warsh: {} })));
// suppression du compte
await t('B ne supprime pas la fiche testeur de A', assertFails(deleteDoc(doc(B, 'testers/a'))));
await t('supprimer sa fiche testeur', assertSucceeds(deleteDoc(doc(A, 'testers/a'))));
const D = db('d'), E = db('e');
await t('D crée un cercle', assertSucceeds(runTransaction(D, async (tr) => {
  const c = doc(D, 'codes/DELETE'); await tr.get(c);
  tr.set(doc(D, 'groups/g9'), { ...group, code: 'DELETE', ownerUid: 'd', memberUids: ['d'], createdAt: new Date() });
  tr.set(c, { gid: 'g9' });
  tr.set(doc(D, 'groups/g9/members/d'), { name: 'Dounia', doneCount: 0 });
})));
bt = writeBatch(E); bt.update(doc(E, 'groups/g9'), { memberUids: arrayUnion('e') }); bt.set(doc(E, 'groups/g9/members/e'), { name: 'E', doneCount: 0 });
await t('E rejoint', assertSucceeds(bt.commit()));
await t('D prend une part', assertSucceeds(setDoc(doc(D, 'groups/g9/parts/1_1'), { number: 1, round: 1, uid: 'd', name: 'Dounia', done: false })));
await t('D coche sa part', assertSucceeds(updateDoc(doc(D, 'groups/g9/parts/1_1'), { done: true })));
await t('D prend une autre part', assertSucceeds(setDoc(doc(D, 'groups/g9/parts/1_2'), { number: 2, round: 1, uid: 'd', name: 'Dounia', done: false })));
await t('suppression : retirer son nom des parts', assertSucceeds(updateDoc(doc(D, 'groups/g9/parts/1_1'), { name: '—' })));
await t('suppression : confier le cercle', assertSucceeds(updateDoc(doc(D, 'groups/g9'), { ownerUid: 'e' })));
bt = writeBatch(D); bt.delete(doc(D, 'groups/g9/parts/1_2')); bt.delete(doc(D, 'groups/g9/members/d')); bt.update(doc(D, 'groups/g9'), { memberUids: arrayRemove('d') });
await t('suppression : quitter le cercle', assertSucceeds(bt.commit()));
await t('E reste créatrice', assertSucceeds(updateDoc(doc(E, 'groups/g9'), { name: 'Suite' })));
// sauvegarde en ligne
const part = { data: '{"format":1,"stores":{}}', index: 0 };
await t('écrire un morceau de sa sauvegarde', assertSucceeds(setDoc(doc(A, 'backups/a/parts/x_0'), part)));
await t('écrire sa fiche de sauvegarde', assertSucceeds(setDoc(doc(A, 'backups/a'), { format: 1, savedAt: new Date(), records: 3, parts: ['x_0'] })));
await t('lire sa sauvegarde', assertSucceeds(getDoc(doc(A, 'backups/a/parts/x_0'))));
await t('lire la sauvegarde d\'autrui refusé', assertFails(getDoc(doc(B, 'backups/a'))));
await t('lire un morceau d\'autrui refusé', assertFails(getDoc(doc(B, 'backups/a/parts/x_0'))));
await t('écrire chez autrui refusé', assertFails(setDoc(doc(B, 'backups/a/parts/y_0'), part)));
await t('champ inconnu refusé', assertFails(setDoc(doc(A, 'backups/a'), { format: 1, savedAt: new Date(), records: 3, parts: [], extra: 1 })));
await t('morceau trop gros refusé', assertFails(setDoc(doc(A, 'backups/a/parts/x_1'), { data: 'x'.repeat(300001), index: 1 })));
await t('supprimer sa sauvegarde', assertSucceeds(deleteDoc(doc(A, 'backups/a/parts/x_0'))));
// dates hégiriennes officielles
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'config/hijri'), { format: 1, countries: {} }); });
await t('lire les dates officielles', assertSucceeds(getDoc(doc(A, 'config/hijri'))));
await t('modifier les dates officielles refusé', assertFails(setDoc(doc(A, 'config/hijri'), { format: 1, countries: { MA: { '1400-01': '2000-01-01' } } })));
console.log(`\n${ok} OK, ${ko} échecs`);
await env.cleanup();
process.exit(ko ? 1 : 0);
