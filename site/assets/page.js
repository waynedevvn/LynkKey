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
  const isFull = () => keyList.scrollWidth > keyList.clientWidth || keyList.scrollHeight > keyList.clientHeight;
  // The oldest word goes as a whole; one word alone loses its first keys.
  while (isFull()) {
    const end = [...keyList.children].findIndex((one) => one.className === "gap");
    const isAlone = end < 0 || end === keyList.children.length - 1;
    for (const one of [...keyList.children].slice(0, isAlone ? 1 : end + 1)) one.remove();
  }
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

// The message in a chat and the ways to say it: ↑ and ↓ light another one, as in the app.
const [talk, mine, ways, again] = [".talk", ".mine", ".ways", ".again"].map((name) => document.querySelector(name));
const versions = [...ways.querySelectorAll("li button")];
function light(index) {
  versions.forEach((one, place) => {
    one.setAttribute("aria-current", String(place === index));
    one.tabIndex = place === index ? 0 : -1;
  });
}
function say(version) {
  mine.textContent = version ?? mine.dataset.draft;
  mine.classList.toggle("sent", Boolean(version));
  ways.hidden = Boolean(version);
  again.hidden = !version;
  light(0);
  (version ? again : versions[0]).focus({ preventScroll: true });
}
light(0);
ways.addEventListener("click", (event) => {
  const way = event.target.closest("li button");
  if (way) say(way.querySelector("span").textContent);
});
talk.addEventListener("keydown", (event) => {
  const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
  if (!step || ways.hidden) return;
  event.preventDefault();
  const now = versions.findIndex((one) => one.getAttribute("aria-current") === "true");
  const next = Math.min(Math.max(now + step, 0), versions.length - 1);
  light(next);
  versions[next].focus({ preventScroll: true });
});
again.addEventListener("click", () => say());

// The next words: one click puts them in, another takes them out again.
const [offer, next] = [document.querySelector(".offer"), document.querySelector(".next span")];
offer.addEventListener("click", () => (next.textContent = next.textContent ? "" : offer.dataset.add));

// The kinds of text and what each says, and the two systems. After Lucian UX/UI Prompt #039 · MIT
// License (c) 2026 Seokwoooo · https://lucianlabs.dev/uxui-prompt/#039
function makeTabs(tabList) {
  const [tabs, pill] = [[...tabList.querySelectorAll("[role=tab]")], tabList.querySelector(".pill")];
  let shown = 0;
  function movePill(isAnimated) {
    const tab = tabs[shown];
    if (!isAnimated) pill.style.transition = "none";
    pill.style.setProperty("--x", `${tab.offsetLeft}px`);
    pill.style.setProperty("--y", `${tab.offsetTop - 5}px`);
    pill.style.setProperty("--w", `${tab.offsetWidth}px`);
    if (!isAnimated) {
      void pill.offsetWidth;
      pill.style.transition = "";
    }
  }
  function show(index, hasFocus = false, isAnimated = true) {
    shown = index;
    tabs.forEach((tab, place) => {
      const isShown = place === index;
      tab.setAttribute("aria-selected", String(isShown));
      tab.tabIndex = isShown ? 0 : -1;
      const panel = document.getElementById(tab.getAttribute("aria-controls"));
      panel.hidden = !isShown;
      if (isShown && isAnimated) panel.querySelector(".answer")?.classList.add("opens");
    });
    movePill(isAnimated);
    if (hasFocus) tabs[index].focus();
  }
  tabs.forEach((tab, index) => tab.addEventListener("click", () => show(index)));
  tabList.addEventListener("keydown", (event) => {
    const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
    if (!step) return;
    event.preventDefault();
    show((shown + step + tabs.length) % tabs.length, true);
  });
  show(0, false, false);
  new ResizeObserver(() => movePill(false)).observe(tabList);
  return show;
}
const [, showSteps] = [...document.querySelectorAll(".tabs")].map(makeTabs);

// The computer of the visitor comes first: its button, and how to install there.
if (/Windows/.test(navigator.userAgent)) {
  showSteps(1, false, false);
  for (const link of document.querySelectorAll("[data-download=windows]")) link.parentElement.prepend(link);
}

for (const button of document.querySelectorAll("[data-copy]"))
  button.addEventListener("click", async () => {
    const answer = button.closest(".answer");
    try {
      await navigator.clipboard.writeText(answer.querySelector("[data-text]").textContent.trim());
    } catch {
      return;
    }
    const toast = answer.querySelector(".toast");
    toast.classList.add("shown");
    setTimeout(() => toast.classList.remove("shown"), 1600);
  });

// The newest build, from the feed the app itself reads. Without it the buttons open the list of
// builds.
// Asked again when the visitor comes back to a page left open, which may be older than the last release.
let askedIn = 0;
async function findNewest() {
  // Not from a cache: for ten minutes after a release it would still give the build before.
  const minute = Math.floor(Date.now() / 60000);
  if (minute === askedIn) return;
  askedIn = minute;
  try {
    for (const [system, name] of [["mac", "appcast.xml"], ["windows", "windows-appcast.xml"]]) {
      const feed = await fetch(`https://waynedevvn.github.io/LynkKey/${name}?${minute}`, { cache: "no-store" });
      const url = new DOMParser().parseFromString(await feed.text(), "text/xml").querySelector("enclosure")?.getAttribute("url");
      if (feed.ok && url?.startsWith("https://github.com/waynedevvn/LynkKey/releases/download/"))
        for (const link of document.querySelectorAll(`[data-download=${system}]`)) link.href = url;
    }
  } catch {
    askedIn = 0;
  }
}
document.addEventListener("visibilitychange", () => document.hidden || findNewest());
addEventListener("focus", findNewest);
for (const link of document.querySelectorAll("[data-download]")) {
  link.addEventListener("pointerenter", findNewest);
  link.addEventListener("focus", findNewest);
}
findNewest();
