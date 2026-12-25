// Compares assets/telex.js with LynkKeyEngine on every Vietnamese syllable and on English words.
// Usage: node compare.mjs <path of the built "engine" tool>
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { telex } from "../assets/telex.js";

const source = readFileSync(new URL("../assets/telex.js", import.meta.url), "utf8");
const list = (name) => source.match(new RegExp(`const ${name} =\\s*"([^"]+)"`))[1].split(" ");
const onsets = " b c ch d dd g gh gi h k kh l m n ng ngh nh p ph qu r s t th tr v x".split(" ");
const keysOf = { â: "aa", ă: "aw", ê: "ee", ô: "oo", ơ: "ow", ư: "uw", ó: "o" };
const keys = (rime) => [...rime].map((c) => keysOf[c] ?? c).join("").replace("uwow", "uow");
const english =
  "google email meeting deadline car carr class off facebook windows laptop view app web test file link yes no hello free code Mac iPhone apple zalo wifi www show".split(" ");

const cases = new Set(english.flatMap((word) => [word + " "]));
for (const onset of onsets)
  for (const rime of [...list("OPEN"), ...list("NASAL"), ...list("STOP")]) {
    if ((onset === "gi" && rime[0] === "i") || (onset === "qu" && /^[uưo]/.test(rime))) continue;
    for (const tone of ["", "s", "f", "r", "x", "j"]) {
      const [, vowels, rest] = keys(rime).match(/^([aeiouyw]+)(.*)$/);
      cases.add(onset + keys(rime) + tone + " ");
      cases.add(onset + vowels + tone + rest + " ");
      cases.add(onset + keys(rime) + tone);
    }
  }

for (const word of ["choiwf", "chowf", "oiw", "khoong", "vaang", "dduwngf", "treex", "daj", "boos", "quas", "ddepj", "yeeu", "roi", "thoois"])
  for (let more = 2; more < 9; more += 1) {
    const last = { choiwf: "i", chowf: "i", oiw: "i", treex: "e", daj: "a", boos: "o", quas: "a", ddepj: "p", thoois: "i" }[word] ?? word.replace(/[sfrxj]$/, "").at(-1);
    cases.add(word + last.repeat(more) + " ");
  }
for (const word of "cheese roommate retest guru siri tiara Wii greenness hmmmm hiiii dduuw".split(" ")) cases.add(word + " ");

// Words that only read as Vietnamese: any vowels with any final.
for (const onset of ["", "v", "d", "dd", "nh", "qu", "gi"])
  for (const vowels of "aa aw ee oo ow uw iee uow uwow uoo uaa oaw uyee a e o w wow oi".split(" "))
    for (const final of ["", "n", "m", "ng", "nh", "t", "c", "ch", "p", "g", "h", "k"])
      for (const tone of ["", "s", "f", "j"]) {
        cases.add(onset + vowels + final + tone + " ");
        cases.add(onset + vowels + tone + final + " ");
      }
const words = "macaw kowtow toprow yeet dawg law hawk meet root keep next part person church data photo piece music wp wc win swim twist owing haas vunw nuocw truongw danhsach hocsinh chinhsua cuocsong anhxinh nhanxet tamsu ngocson truongson nguyenxuan";
for (const word of words.split(" ")) cases.add(word + " ");

// Slips of the hand: two keys swapped, one left out, one twice, and one next to it.
for (const word of "khoong nguowif tieengs vieetj dduocwj laf mootj nhuwngx cuar thaays bieets chuyeenj toots ddepj tuw muaj hoom ddungs quas giuwx nois xin noi".split(" "))
  for (let i = 0; i < word.length; i += 1) {
    cases.add(word.slice(0, i) + word.slice(i + 1) + " ");
    cases.add(word.slice(0, i + 1) + word.slice(i) + " ");
    cases.add(word.slice(0, i) + (word[i + 1] ?? "") + word[i] + word.slice(i + 2) + " ");
    for (const slip of "kgnsaewop") cases.add(word.slice(0, i + 1) + slip + word.slice(i + 1) + " ");
  }

const input = [...cases];
const engine = execFileSync(process.argv[2], { input: input.join("\n") + "\n", maxBuffer: 1e8 }).toString().split("\n");
// While a word is typed the engine already stops at one that cannot be Vietnamese; the page waits
// for its end.
const wrong = input.filter((k, i) => telex(k) !== engine[i] && !(engine[i].replace(/^đ/, "dd") === k && !k.endsWith(" ")));
console.log(`${input.length} words, ${wrong.length} differ ${wrong.slice(0, 10).map((k) => `${k.trim()}=${telex(k).trim()}=${engine[input.indexOf(k)].trim()}`).join(" ")}`);
process.exit(wrong.length ? 1 : 0);
