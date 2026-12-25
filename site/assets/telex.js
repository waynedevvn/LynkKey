// Telex for the "try it" field of the page: a small version of LynkKeyEngine for one word at a
// time. tests/telex.sh compares it with the engine on every Vietnamese syllable.

import { LIKENESS } from "./key-likeness.js";

const MARKED = { "a^": "â", "a(": "ă", "e^": "ê", "o^": "ô", "o+": "ơ", "u+": "ư", "d-": "đ" };
const TONES = { s: "\u0301", f: "\u0300", r: "\u0309", x: "\u0303", j: "\u0323" };
const VOWELS = "aeiouy";

const ONSETS = new Set(
  " b c ch d dz đ g gh gi h k kh kr l m n ng ngh nh p ph qu r s t th tr v x".split(" "));
const OPEN =
  "a e ê i o ô ơ u ư y ai ao au ay âu ây eo êu ia iu iêu yêu oa oe oai oao oay oeo oi ôi ơi ua ưa uê ui ưi uy uơ uôi ươi ươu ưu uây uya uyu".split(" ");
const NASAL =
  "am ăm âm em êm im om ôm ơm um ưm iêm yêm ươm uôm oam oăm an ăn ân en ên in on ôn ơn un iên yên ươn uôn oan oăn oen uân uyên ang ăng âng eng ong ông ung ưng iêng yêng ương uông oang oăng uâng oong ênh anh inh oanh uynh uênh".split(" ");
const STOP =
  "ap ăp âp ep êp ip op ôp ơp up iêp ươp oap at ăt ât et êt it ot ôt ơt ut ưt iêt yêt ươt uôt oat oăt oet uât uyêt uyt ac ăc âc ec oc ôc uc ưc iêc ươc uôc oac oăc oóc ach êch ich oach uych uêch uyp ăk oăk".split(" ");
const RIMES = new Set([...OPEN, ...NASAL, ...STOP]);
const STOPS = new Set(STOP);

const isVowel = (letter) => VOWELS.includes(letter.base);
const shown = (letter) => MARKED[letter.base + letter.mark] ?? letter.base;

/** Where the vowels begin: the u of "qu" and the i of "gi" before a vowel belong to the consonant. */
function nucleusStart(letters) {
  let start = letters.findIndex(isVowel);
  if (start < 0) return letters.length;
  const before = letters.slice(0, start).map((l) => l.base).join("");
  const [first, next] = [letters[start], letters[start + 1]];
  if (next && isVowel(next)) {
    if (before === "q" && first.base === "u") start += 1;
    else if (before === "g" && first.base === "i") start += 1;
  }
  return start;
}

/** What the keys of one word show while it is being typed. */
function compose(keys) {
  const letters = [];
  let tone = "";
  let locked = false;
  const push = (key) => letters.push({ base: key.toLowerCase(), mark: "", upper: key !== key.toLowerCase() });

  for (const key of keys) {
    const k = key.toLowerCase();
    const start = nucleusStart(letters);
    const hasVowel = letters.some(isVowel);
    if (locked) {
      push(key);
    } else if (k in TONES && hasVowel) {
      if (tone === k) {
        [tone, locked] = ["", true];
        push(key);
      } else tone = k;
    } else if (k === "z" && tone) {
      tone = "";
    } else if (
      "aeo".includes(k) && letters.slice(start).some((l) => l.base === k) &&
      // "ngoeo", "ngoao": the second o is a letter of its own.
      !["oao", "oeo"].includes(letters.slice(start).map(shown).join("") + k)
    ) {
      const target = letters.slice(start).findLast((l) => l.base === k);
      if (target.mark === "^") {
        [target.mark, locked] = ["", true];
        push(key);
      } else {
        target.mark = "^";
      }
    } else if (k === "w") {
      const vowels = letters.slice(start).filter(isVowel);
      const names = vowels.map((l) => l.base).join("");
      const target =
        names.includes("uo") ? vowels[names.indexOf("uo") + 1]
        : names.startsWith("oa") ? vowels[1]
        : vowels.find((l) => "uoa".includes(l.base));
      if (!target) letters.push({ base: "u", mark: "+", upper: key !== k, fromW: true });
      // "nguwoiw": the w of the "ơ" that took its horn from "ư".
      else if (letters.at(-1) !== target && names.includes("uo") && target.mark === "" && vowels[names.indexOf("uo")].mark === "+") target.mark = "+";
      else if (target.fromW && vowels.length > 1) push(key);
      else if (target.mark === "+" || target.mark === "(") {
        locked = true;
        if (target.fromW) letters.pop();
        else target.mark = "";
        push(key);
      } else target.mark = target.base === "a" ? "(" : "+";
    } else if (k === "d" && letters[0]?.base === "d" && (letters.length === 1 || hasVowel || /^d[ckh]$/.test(letters.map((l) => l.base).join("")))) {
      if (letters[0].mark) {
        [letters[0].mark, locked] = ["", true];
        push(key);
      } else letters[0].mark = "-";
    } else {
      push(key);
    }
  }

  // One horn on "uo" is on the o at the end, on both once something follows: huơ, but hương.
  letters.forEach((l, i) => {
    const [next, after] = [letters[i + 1], letters[i + 2]];
    if (l.base !== "u" || i < nucleusStart(letters) || next?.base !== "o") return;
    if (!after && l.mark === "+" && !next.mark && !l.fromW) [l.mark, next.mark] = ["", "+"];
    else if (after)
      if ((l.mark === "+" && !next.mark) || (next.mark === "+" && !l.mark)) l.mark = next.mark = "+";
  });
  return { letters, tone, locked };
}

function toneIndex(letters) {
  const start = nucleusStart(letters);
  let end = start;
  while (end < letters.length && isVowel(letters[end])) end += 1;
  const vowels = letters.slice(start, end);
  if (vowels.length === 0) return letters.findLastIndex(isVowel);
  const marked = vowels.findLastIndex((l) => l.mark);
  if (marked >= 0) return start + marked;
  if (vowels.length === 1) return start;
  const names = vowels.map((l) => l.base).join("");
  if (end < letters.length || vowels.length === 3) return start + (vowels.length === 3 ? 1 : vowels.length - 1);
  return start + (["oa", "oe", "uy"].includes(names) ? 1 : 0);
}

function render({ letters, tone }, place = tone ? toneIndex(letters) : -1) {
  return letters
    .map((l, i) => {
      const text = (shown(l) + (i === place ? TONES[tone] : "")).normalize("NFC");
      return l.upper ? text.toUpperCase() : text;
    })
    .join("");
}

/** Whether Vietnamese writes a rime that begins so after `onset`. */
function fits(onset, rime) {
  // i ê y: "gh" and "ngh" before these, "c", "g" and "ng" before the rest; "k" is free, as in Đắk.
  const front = /^[iyeê]/.test(rime);
  if (["gh", "ngh"].includes(onset) && (!front || rime === "y")) return false;
  if (["c", "g", "ng"].includes(onset) && front && !(onset === "g" && rime.startsWith("i"))) return false;
  if (onset === "qu" && /^([iuư]|o(?!ă))/.test(rime)) return false;
  // The glide after "c" is written "qu".
  if (onset === "c" && /^(o[aăe]|u[âêy])/.test(rime)) return false;
  if (rime.startsWith("yê") && onset !== "" && onset !== "qu") return false;
  return !(rime.startsWith("iê") && onset === "");
}

/** Whether a finished word is a Vietnamese syllable; if not, the keys come back as typed. */
function isSyllable({ letters, tone, locked }) {
  // A key typed twice asks for the letter itself: "carr" is car.
  if (locked) {
    // With a mark left, it was not that: "cheese".
    if (tone || letters.some((l) => l.mark)) return false;
    const before = letters.slice(0, nucleusStart(letters)).map(shown).join("");
    return !letters.some(isVowel) || (ONSETS.has(before) && !letters[0].fromW);
  }
  let start = nucleusStart(letters);
  let onset = letters.slice(0, start).map(shown).join("");
  let rime = letters.slice(start).map(shown).join("");
  if (onset === "gi" && rime.startsWith("i") || onset === "qu" && rime.startsWith("o")) return false;
  if (onset === "g" && rime.startsWith("iê")) onset = "gi";
  if (onset === "gi" && ["êng", "ên", "êm", "êt", "êc", "êp", "êu"].includes(rime)) rime = "i" + rime;
  if (["đ", "ă", "â"].includes(onset + rime)) return true;
  if (!ONSETS.has(onset) || !RIMES.has(rime)) return false;
  if (!fits(onset, rime)) return false;
  return !STOPS.has(rime) || tone === "s" || tone === "j";
}

// The vowels a final consonant may follow, and the finals of a word that only reads as Vietnamese.
const CLOSED = new Set([...NASAL, ...STOP].map((rime) => rime.match(/^[aăâeêioôơuưy]+/)[0]));
const LOOSE_FINAL = /^(ch?|m|ng?|nh|p|t|g|h)$/;

/** Letters without their marks. */
const bare = (letters) => letters.replace(/[âăêôơưđ]/g, (l) => ({ â: "a", ă: "a", ê: "e", ô: "o", ơ: "o", ư: "u", đ: "d" })[l]);

/** Whether a syllable begins with `onset` and `rime`, or does with marks typed later. */
function mayGrow(onset, rime) {
  if (!ONSETS.has(onset) || (onset === "gi" && rime.startsWith("i"))) return false;
  // The u of "qu" may be the first letter of the rime, too.
  if (onset === "qu" && !/^[iuư]/.test(rime) && mayGrow("", "u" + rime)) return true;
  return [...RIMES].some((whole) =>
    whole.length >= rime.length && (rime.at(-1) !== "k" || rime === whole) && fits(onset, whole) && [...rime].every((l, i) => l === whole[i] || l === bare(whole[i])));
}

/**
 * Whether a word outside standard spelling keeps its marks: it reads as a syllable, and its keys
 * are hardly ever those of an English word ("vuwn" is "vưn"; "meet" and "next" stay).
 */
function isLoose({ letters, tone, locked }, keys) {
  if (locked) return false;
  const start = nucleusStart(letters);
  const onset = letters.slice(0, start).map(shown).join("");
  const rime = letters.slice(start).map(shown).join("");
  const [, vowels, final] = rime.match(/^([aăâeêioôơuưy]*)(.*)$/);
  const typed = keys.toLowerCase();
  const fromD = typed.startsWith("dd");
  if (!onset || !ONSETS.has(onset) || vowels.length > 3) return false;
  if (onset === "gi" && vowels.startsWith("i")) return false;
  if (final === "" ? !OPEN.includes(vowels) : !CLOSED.has(vowels)) return false;
  if (final && !LOOSE_FINAL.test(final) && !(fromD && final === "k")) return false;
  if (!fromD && vowels === "ă" && /^[gh]$/.test(final)) return false;

  if (fromD) return true;
  if (/.aa/.test(typed) && vowels.includes("â")) return true;
  if (/[iy]ee/.test(typed) && vowels.includes("ê")) return true;
  if (typed.includes("uoo") && vowels.includes("ô")) return true;
  if (!/[ăơư]/.test(vowels)) return false;
  const lone = letters.findIndex((l) => l.fromW);
  if (lone >= 0 && !/[nm]/.test(letters[lone + 1]?.base) && !(letters[lone + 1]?.base === "o" && /w.*w/.test(typed)))
    return false;
  // "macaw" would lose a vowel.
  return typed.match(/[aeiouy]/g)?.length === letters.filter((l) => isVowel(l) && !l.fromW).length
    || (lone >= 0 && !/[aeiouy]/.test(typed));
}

/** The word as the app shows it: once no syllable begins so, it takes the keys as they are. */
function asTyped(keys) {
  for (let i = 1; i <= keys.length; i += 1) {
    const { letters, locked } = compose(keys.slice(0, i));
    if (locked) {
      // The letter comes back; the tone stays where it is.
      const word = compose(keys);
      return render(word, word.tone ? toneIndex(compose(keys.slice(0, i - 1)).letters) : -1);
    }
    const from = nucleusStart(letters);
    const [onset, rime] = [letters.slice(0, from), letters.slice(from)].map((part) => part.map(shown).join(""));
    if (rime ? onset + rime === "qu" || mayGrow(onset, rime) : /^[dđ][ckh]$/.test(onset) || [...ONSETS].some((o) => o.startsWith(onset))) continue;
    // A key that would mark a letter there is a letter itself.
    const before = compose(keys.slice(0, i - 1));
    const kept = letters.length > before.letters.length && !letters.at(-1).fromW ? i : i - 1;
    // The tone stays where it is.
    const word = compose(keys.slice(0, kept));
    return render(word, word.tone ? toneIndex(before.letters) : -1) + keys.slice(kept);
  }
  return render(compose(keys));
}

/** How much likelier the keys are as a Vietnamese word than as an English one, in quarters. */
function likeness(keys, isWhole = true) {
  const typed = [...keys.toLowerCase()].map((key) => key.charCodeAt(0) - 97);
  let [sum, a, b] = [0, 26, 26];
  for (const key of isWhole ? [...typed, 26] : typed) {
    sum += LIKENESS.charCodeAt((a * 27 + b) * 27 + key) - 59;
    [a, b] = [b, key];
  }
  return sum;
}

/** Whether the letters are a syllable written without marks, or, if not `isWhole`, may begin one. */
function isPlain(letters, isWhole) {
  const parts = [...letters].map((base) => ({ base }));
  const from = nucleusStart(parts);
  let [onset, rime] = [letters.slice(0, from), letters.slice(from)];
  if (!rime) return !isWhole && [...ONSETS].some((o) => o.startsWith(onset));
  if (!isWhole) return onset + rime === "qu" || mayGrow(onset, rime);
  return ONSETS.has(onset) && [...RIMES, "ăk"].some((whole) => bare(whole) === rime && fits(onset, whole) || onset === "gi" && bare(whole) === "i" + rime);
}

/** Two syllables without marks, written as one word: "danhsach". */
function isTwoPlainSyllables(keys, isWhole) {
  const typed = keys.toLowerCase();
  if (typed.length < 4) return false;
  for (let i = 1; i < typed.length; i += 1)
    if (isPlain(typed.slice(0, i), true) && isPlain(typed.slice(i), isWhole)) return true;
  return false;
}

/** Whether the keys, shown as `app`, are those of a Vietnamese word, mistyped. */
function looksVietnamese(keys, app) {
  if (compose(keys).letters[0].fromW || isTwoPlainSyllables(keys, app.length <= 7)) return false;
  const isStroke = /^dd/i.test(keys) && /^đ/i.test(app);
  // Past seven letters the app judges the keys before the eighth.
  if (app.length > 7) return likeness(keys.slice(0, 7 - app.length), false) > 48;
  return likeness(keys) > (isStroke ? 0 : 28);
}

/** Whether a syllable is an English word by its keys: "here" is not "hể", nor "was" "ứa". */
function looksEnglish({ letters }, keys) {
  if (letters.length < 2 || letters[0].mark === "-" || /o[sfrxj]o/i.test(keys)) return false;
  return likeness(keys) < (letters[0].fromW && keys.match(/w/gi).length === 1 ? -10 : -24);
}

/** A syllable with a mark whose last key is pressed again and again: "choiwfiii" is "chờiiii". */
function stretched(keys) {
  const [run, last] = keys.match(/([aceghimnoptuy])\1+$/i) ?? [];
  if (!run) return null;
  const syllable = keys.slice(0, -run.length);
  for (const own of [0, 1]) {
    const word = compose(syllable + run.slice(0, own));
    const { letters, tone, locked } = word;
    const isMarked = tone || letters.some((l) => l.mark);
    if (locked || !isMarked || letters.at(-1).base !== last.toLowerCase() || !isSyllable(word)) continue;
    if (letters[0].fromW && !tone) return null;
    // English ends in two of these too: "referee".
    return run.length - own >= (/[aeo]/i.test(last) ? 3 : 1) ? render(word) + run.slice(own) : null;
  }
  return null;
}

export function typing(keys) {
  const word = compose(keys);
  return (word.locked && stretched(keys)) || render(word);
}

export function finished(keys) {
  const word = compose(keys);
  const text = render(word);
  // "đc", "đt": no English word begins with dd.
  if ((/^dd[^aeiouyw]+$/i.test(keys) || /^đ[ckh]$/i.test(text)) && !word.locked) return text;
  if (!word.locked && isSyllable(word)) return looksEnglish(word, keys) ? keys : text;
  const app = asTyped(keys);
  if (text === app && isLoose(word, keys)) return text;
  const long = stretched(keys);
  if (long) return long;
  if (app === keys || (app === text && isSyllable(word))) return app;
  return looksVietnamese(keys, app) ? app : keys;
}

/** A whole text: words of letters go through Telex, the rest stays. */
export function telex(keys) {
  const parts = keys.split(/([^A-Za-z]+)/);
  return parts
    .map((part, i) => (/^[A-Za-z]/.test(part) ? (i === parts.length - 1 ? typing(part) : finished(part)) : part))
    .join("");
}
