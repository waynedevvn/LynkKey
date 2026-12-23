import { finished, typing } from "./telex.js";

// The field to try. What is typed before the current word stays; the word follows Telex.
const field = document.querySelector("#try");
const keyList = document.querySelector(".keys");
let before = "";
let keys = "";
let isShowing = true;

function showKey(key, changesLetter) {
  const item = document.createElement("li");
  item.textContent = key;
  if (key === " ") item.className = "gap";
  else if (changesLetter) item.className = "mark";
  keyList.append(item);
  while (keyList.scrollWidth > keyList.clientWidth) keyList.firstChild.remove();
}

function press(text) {
  for (const key of text) {
    const length = typing(keys).length;
    if (/[A-Za-z]/.test(key)) keys += key;
    else [before, keys] = [before + finished(keys) + key, ""];
    // A key that changes a letter adds none.
    showKey(key, keys !== "" && typing(keys).length <= length);
  }
  field.value = before + typing(keys);
}

function stopShowing() {
  if (!isShowing) return;
  isShowing = false;
  [before, keys] = ["", ""];
  field.value = "";
  keyList.replaceChildren();
}

field.addEventListener("focus", stopShowing);
field.addEventListener("beforeinput", (event) => {
  const atEnd = field.selectionStart === field.value.length;
  // An input method of the visitor's own is left alone.
  if (event.isComposing || !atEnd || event.inputType !== "insertText" || !event.data) return;
  event.preventDefault();
  press(event.data);
});
field.addEventListener("input", () => {
  [before, keys] = [field.value, ""];
  keyList.replaceChildren();
});

const wait = (ms) => new Promise((done) => setTimeout(done, ms));
async function showOnce(text) {
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) {
    press(text);
    return;
  }
  await wait(700);
  for (const key of text) {
    if (!isShowing) return;
    press(key);
    await wait(key === " " ? 260 : 150);
  }
}
showOnce(field.dataset.show);

// Selected text and its menu: a prepared example.
const text = document.querySelector(".fix-text");
const [marked, spark] = [text.querySelector("mark"), text.querySelector(".spark")];
const [menu, after] = [document.querySelector(".menu"), document.querySelector(".after")];
const original = marked.textContent;

// The menu stands open at first, so the example explains itself.
function openMenu(isOpen) {
  menu.hidden = !isOpen;
  menu.classList.add("opens");
  spark.setAttribute("aria-expanded", String(isOpen));
  if (isOpen) menu.querySelector("button").focus({ preventScroll: true });
}
function use(result, name) {
  marked.textContent = result ?? original;
  text.classList.toggle("done", Boolean(result));
  spark.hidden = Boolean(result);
  after.hidden = !result;
  after.querySelector("span").textContent = name ?? "";
  if (result) after.querySelector("button").focus({ preventScroll: true });
  else openMenu(true);
}
spark.addEventListener("click", () => openMenu(menu.hidden));
menu.addEventListener("click", (event) => {
  const job = event.target.closest("button");
  if (!job) return;
  openMenu(false);
  use(job.dataset.result, job.dataset.done);
});
menu.addEventListener("keydown", (event) => {
  const jobs = [...menu.querySelectorAll("button")];
  const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
  if (step) {
    event.preventDefault();
    jobs[(jobs.indexOf(document.activeElement) + step + jobs.length) % jobs.length].focus();
  } else if (event.key === "Escape") {
    openMenu(false);
    spark.focus();
  }
});
after.querySelector("button").addEventListener("click", () => use());

// The message in a chat and the ways to say it: a prepared example too.
const [mine, ways, again] = [".mine", ".ways", ".again"].map((name) => document.querySelector(name));
function say(version) {
  mine.textContent = version ?? mine.dataset.draft;
  mine.classList.toggle("sent", Boolean(version));
  ways.hidden = Boolean(version);
  again.hidden = !version;
  (version ? again : ways.querySelector("button")).focus({ preventScroll: true });
}
ways.addEventListener("click", (event) => {
  const way = event.target.closest("button");
  if (way) say(way.querySelector("span").textContent);
});
again.addEventListener("click", () => say());

// The newest build, from the feed the app itself reads. Without it the buttons open the list of
// builds.
try {
  // Not from a cache: for ten minutes after a release it would still give the build before.
  const minute = Math.floor(Date.now() / 60000);
  const feed = await fetch(`https://waynedevvn.github.io/LynkKey/appcast.xml?${minute}`, { cache: "no-store" });
  const url = new DOMParser().parseFromString(await feed.text(), "text/xml").querySelector("enclosure")?.getAttribute("url");
  if (feed.ok && url?.startsWith("https://github.com/waynedevvn/LynkKey/releases/download/"))
    for (const link of document.querySelectorAll("[data-download]")) link.href = url;
} catch {}
