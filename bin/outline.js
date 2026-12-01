const outline = document.querySelector(".page-outline");
const details = outline.querySelector("details");
const list = details.querySelector("ul");
const wide = window.matchMedia("(min-width: 62rem)");
const sections = Array.from(list.querySelectorAll("a"), link => ({
  link,
  heading: document.getElementById(link.getAttribute("href").slice(1)),
}));

let current;
let scheduled = false;

function updateCurrent() {
  scheduled = false;
  const first = sections[0];
  const readingLine = parseFloat(getComputedStyle(first.heading).scrollMarginTop) + 1;
  let next = sections.findLast(({ heading }) => heading.getBoundingClientRect().top <= readingLine);
  if (!next && first.heading.getBoundingClientRect().top < window.innerHeight) next = first;

  if (Math.ceil(window.scrollY + window.innerHeight) >= document.documentElement.scrollHeight) {
    // A fragment near the end can reach the bottom before it reaches the reading line.
    const target = document.querySelector(":target");
    const selected = sections.find(({ heading }) =>
      heading === target && heading.getBoundingClientRect().top >= 0
    );
    next = selected ?? (window.scrollY > 0 ? sections.at(-1) : next);
  }

  if (next !== current) {
    current?.link.removeAttribute("aria-current");
    current = next;
    current?.link.setAttribute("aria-current", "location");
  }

  if (current && wide.matches && details.open && list.scrollHeight > list.clientHeight) {
    const linkBox = current.link.getBoundingClientRect();
    const listBox = list.getBoundingClientRect();
    if (linkBox.top < listBox.top) list.scrollTop += linkBox.top - listBox.top;
    else if (linkBox.bottom > listBox.bottom) list.scrollTop += linkBox.bottom - listBox.bottom;
  }
}

function scheduleUpdate() {
  if (scheduled) return;
  scheduled = true;
  requestAnimationFrame(updateCurrent);
}

function setLayout() {
  details.open = wide.matches;
  scheduleUpdate();
}

list.addEventListener("click", event => {
  const modified = event.ctrlKey || event.metaKey || event.shiftKey || event.altKey;
  if (!wide.matches && !modified && event.target.closest("a")) details.open = false;
});

wide.addEventListener("change", setLayout);
details.addEventListener("toggle", scheduleUpdate);
window.addEventListener("scroll", scheduleUpdate, { passive: true });
window.addEventListener("resize", scheduleUpdate);
window.addEventListener("hashchange", scheduleUpdate);
window.addEventListener("pageshow", scheduleUpdate);
setLayout();
