import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { doc, setDoc, getDoc, updateDoc, deleteDoc, writeBatch, collection, query, where, getDocs, arrayUnion, arrayRemove, increment, runTransaction } from 'firebase/firestore';

const env = await initializeTestEnvironment({ projectId: 'demo-imtidad', firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8085 } });
const db = (uid) => env.authenticatedContext(uid).firestore();
let ok = 0, ko = 0;
async function t(name, p) { try { await p; ok++; console.log('OK ', name); } catch (e) { ko++; console.log('FAIL', name, e.message); } }

const A = db('a'), B = db('b'), C = db('c');
const group = { name: 'Famille', code: 'ABCDEF', ownerUid: 'a', riwaya: 'hafs', round: 1, memberUids: ['a'], kind: 'together', paceUnit: 'juz', perDay: 1, total: 30, startDay: '2026-12-16' };
// création (comme dans l'app : transaction)
await t('create group+code+member', assertSucceeds(runTransaction(A, async (tr) => {
  const c = doc(A, 'codes/ABCDEF'); await tr.get(c);
  tr.set(doc(A, 'groups/g1'), { ...group, createdAt: new Date() });
  tr.set(c, { gid: 'g1' });
  tr.set(doc(A, 'groups/g1/members/a'), { name: 'Amina', doneCount: 0 });
})));
await t('ancien type de cercle refusé', assertFails(setDoc(doc(A, 'groups/gx1'), { ...group, kind: 'free', split: 'juz' })));
await t('rythme invalide refusé', assertFails(setDoc(doc(A, 'groups/gx2'), { ...group, paceUnit: 'surah' })));
await t('date invalide refusée', assertFails(setDoc(doc(A, 'groups/gx3'), { ...group, startDay: 'demain' })));
await t('khatma 2 à la création refusée', assertFails(setDoc(doc(A, 'groups/gx4'), { ...group, round: 2 })));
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
// lire ensemble : chacun coche ses jours
await t('cocher ses jours lus', assertSucceeds(updateDoc(doc(B, 'groups/g1/members/b'), { readRound: 1, readDays: [1, 2], doneCount: 2 })));
await t('cocher les jours d\'autrui refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/a'), { readRound: 1, readDays: [1] })));
await t('jours lus pas en liste refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/b'), { readDays: 3 })));
await t('autre champ refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/b'), { admin: true })));
await t('non-membre ne lit pas les membres', assertFails(getDocs(collection(C, 'groups/g1/members'))));
await t('plus de parts réparties', assertFails(setDoc(doc(B, 'groups/g1/parts/1_1'), { number: 1, round: 1, uid: 'b', name: 'Bilal', done: false })));
// khatma suivante : la créatrice seule, une à la fois
await t('un membre ne lance pas la khatma suivante', assertFails(updateDoc(doc(B, 'groups/g1'), { round: 2, startDay: '2027-01-15' })));
await t('khatma suivante', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { round: 2, startDay: '2027-01-15' })));
await t('sauter une khatma refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { round: 4, startDay: '2027-01-15' })));
await t('changer le rythme refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { perDay: 2 })));
// quiz
await t('créatrice règle le quiz', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { quizRhythm: 'daily', quizLevel: 'medium' })));
await t('niveau inconnu refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { quizLevel: 'expert' })));
await t('membre ne règle pas le quiz', assertFails(updateDoc(doc(B, 'groups/g1'), { quizRhythm: 'weekly' })));
const qs = { uid: 'b', name: 'Bilal', period: 'w2026-12-14', week: 'w2026-12-14', month: '2026-12', score: 0, correct: 0, done: false, at: new Date() };
await t('commencer le quiz', assertSucceeds(runTransaction(B, async (tr) => { const r = doc(B, 'groups/g1/quizScores/w2026-12-14_b'); await tr.get(r); tr.set(r, qs); })));
await t('commencer avec une note refusé', assertFails(setDoc(doc(B, 'groups/g1/quizScores/w2026-12-21_b'), { ...qs, period: 'w2026-12-21', score: 50 })));
await t('résultat au nom d\'autrui refusé', assertFails(setDoc(doc(A, 'groups/g1/quizScores/w2026-12-14_a'), qs)));
await t('note trop haute refusée', assertFails(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 151, correct: 10, done: true })));
await t('finir le quiz', assertSucceeds(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 120, correct: 9, done: true })));
await t('rejouer refusé', assertFails(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 150, correct: 10, done: true })));
await t('recommencer refusé', assertFails(setDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), qs)));
await t('membre lit le classement', assertSucceeds(getDocs(query(collection(A, 'groups/g1/quizScores'), where('week', '==', 'w2026-12-14')))));
await t('non-membre ne lit pas le classement', assertFails(getDocs(collection(C, 'groups/g1/quizScores'))));
// changer son nom
await t('changer mon nom', assertSucceeds(updateDoc(doc(B, 'groups/g1/members/b'), { name: 'Bilal B' })));
// C rejoint puis la créatrice le retire
bt = writeBatch(C); bt.update(doc(C, 'groups/g1'), { memberUids: arrayUnion('c') }); bt.set(doc(C, 'groups/g1/members/c'), { name: 'C', doneCount: 0 });
await t('C rejoint', assertSucceeds(bt.commit()));
bt = writeBatch(A); bt.delete(doc(A, 'groups/g1/members/c')); bt.update(doc(A, 'groups/g1'), { memberUids: arrayRemove('c') });
await t('créatrice retire C', assertSucceeds(bt.commit()));
await t('B ne peut pas retirer A', assertFails(updateDoc(doc(B, 'groups/g1'), { memberUids: arrayRemove('a') })));
// la créatrice part : transmet puis se retire
await t('transmettre', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { ownerUid: 'b' })));
bt = writeBatch(A); bt.delete(doc(A, 'groups/g1/members/a')); bt.update(doc(A, 'groups/g1'), { memberUids: arrayRemove('a') });
await t('A quitte', assertSucceeds(bt.commit()));
// B supprime
for (const sub of ['parts', 'quizScores', 'members']) { const s = await getDocs(collection(B, 'groups/g1/' + sub)); const b2 = writeBatch(B); s.docs.forEach(d => b2.delete(d.ref)); await t('suppr ' + sub, assertSucceeds(b2.commit())); }
bt = writeBatch(B); bt.delete(doc(B, 'codes/ABCDEF')); bt.delete(doc(B, 'groups/g1'));
await t('supprimer cercle + code', assertSucceeds(bt.commit()));
// ---- ancien cercle (parts réparties) converti par la créatrice ----
const old = { name: 'Jour', code: 'DDDDDD', ownerUid: 'a', split: 'hizb', riwaya: 'hafs', round: 0, memberUids: ['a', 'b'], leaderboard: false, kind: 'daily', target: 3, delayDays: 0, total: 60, roundMembers: [], roundStart: null, deadline: null };
await env.withSecurityRulesDisabled(async (c) => {
  const f = c.firestore();
  await setDoc(doc(f, 'groups/d1'), old);
  await setDoc(doc(f, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'b', name: 'B', done: true });
  const { kind: _k, ...free } = old;
  await setDoc(doc(f, 'groups/f1'), { ...free, code: 'FFFFFF', split: 'juz', round: 3 });
});
const conv = { kind: 'together', paceUnit: 'hizb', perDay: 1, total: 60, startDay: '2026-12-16', round: 1 };
await t('un membre ne convertit pas', assertFails(updateDoc(doc(B, 'groups/d1'), conv)));
await t('conversion sans date refusée', assertFails(updateDoc(doc(A, 'groups/d1'), { ...conv, startDay: null })));
await t('conversion avec autre champ refusée', assertFails(updateDoc(doc(A, 'groups/d1'), { ...conv, name: 'X' })));
await t('la créatrice convertit', assertSucceeds(updateDoc(doc(A, 'groups/d1'), conv)));
await t('reconvertir refusé', assertFails(updateDoc(doc(A, 'groups/d1'), { ...conv, perDay: 2 })));
await t('ancien cercle libre converti (khatmas gardées)', assertSucceeds(updateDoc(doc(A, 'groups/f1'), { ...conv, paceUnit: 'juz', total: 30, round: 3 })));
await t('B efface son ancienne part', assertSucceeds(deleteDoc(doc(B, 'groups/d1/parts/1_1'))));
// signalements
await t('signaler une question de quiz', assertSucceeds(setDoc(doc(B, 'reports/rq'), { kind: 'quiz', target: 'hafs:nextVerse:2:255', reason: 'quizWrong', details: '', riwaya: 'hafs', extra: {}, reporterUid: 'b', status: 'new', createdAt: new Date() })));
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
// testeurs (désignés par l'admin, voir reviewers)
await t('non testeur refusé', assertFails(setDoc(doc(A, 'testers/a'), { name: 'A', updatedAt: new Date(), hafs: {}, warsh: {} })));
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'reviewers/a'), { name: 'A' }); });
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
await t('D coche ses jours', assertSucceeds(updateDoc(doc(D, 'groups/g9/members/d'), { readRound: 1, readDays: [1], doneCount: 1 })));
await t('suppression : confier le cercle', assertSucceeds(updateDoc(doc(D, 'groups/g9'), { ownerUid: 'e' })));
bt = writeBatch(D); bt.delete(doc(D, 'groups/g9/members/d')); bt.update(doc(D, 'groups/g9'), { memberUids: arrayRemove('d') });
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
