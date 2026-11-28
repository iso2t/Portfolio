const contact = document.querySelector(".contact");
const games = contact.dataset.games.split("/").filter(Boolean);
const intro = contact.querySelector("#contact-intro");
const challenge = contact.querySelector("#contact-challenge");
const result = contact.querySelector("#contact-result");
const board = contact.querySelector("#contact-game");
const checkbox = contact.querySelector("#human-check");
const another = contact.querySelector("#another-game");
const status = contact.querySelector("#contact-status");
const email = contact.querySelector("#contact-email");
const retry = contact.querySelector("#retry-email");

let remaining = [];
let currentGame;
let cleanup;

function show(panel) {
  for (const section of [intro, challenge, result]) section.hidden = section !== panel;
  status.textContent = "";
  panel.querySelector("h2").focus();
}

function clearGame() {
  board.replaceChildren();
  cleanup?.();
  cleanup = undefined;
}

async function revealEmail() {
  retry.hidden = true;
  status.textContent = "Retrieving email…";
  try {
    const response = await fetch(new URL("./address.json", import.meta.url));
    if (!response.ok) throw new Error("Email unavailable");
    const { local, domain } = await response.json();
    if (!local || !domain) throw new Error("Incomplete address");
    const address = `${local}@${domain}`;
    email.textContent = address;
    email.href = `mailto:${address}`;
    contact.querySelector(".email-actions").hidden = false;
    status.textContent = "";
    email.focus();
  } catch {
    status.textContent = "You’re verified. The email address didn’t load.";
    retry.hidden = false;
    retry.focus();
  }
}

function pass(verdict) {
  clearGame();
  contact.querySelector("#contact-verdict").textContent = verdict;
  show(result);
  revealEmail();
}

async function startGame() {
  clearGame();
  show(challenge);
  another.hidden = true;
  if (!remaining.length) remaining = games.filter(name => name !== currentGame);
  const index = Math.floor(Math.random() * remaining.length);
  currentGame = remaining.splice(index, 1)[0];
  const surface = document.createElement("div");
  board.append(surface);
  status.textContent = "Preparing verification…";
  try {
    const game = await import(`./games/${encodeURIComponent(currentGame)}/index.js`);
    const dispose = game.mount(surface, verdict => {
      if (surface.isConnected) pass(verdict);
    });
    if (!surface.isConnected) {
      dispose?.();
      return;
    }
    cleanup = dispose;
  } catch {
    surface.innerHTML = '<p>The verification didn’t load. <a href="/contact/">Reload verification</a></p>';
  }
  status.textContent = "";
  another.hidden = games.length < 2;
}

checkbox.checked = false;
checkbox.disabled = false;
checkbox.addEventListener("change", startGame, { once: true });
another.addEventListener("click", startGame);
retry.addEventListener("click", revealEmail);
contact.querySelector("#copy-email").addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(email.textContent);
    status.textContent = "Email copied.";
  } catch {
    const range = document.createRange();
    range.selectNodeContents(email);
    const selection = window.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    status.textContent = "Address selected. Use your device’s copy command.";
  }
});
