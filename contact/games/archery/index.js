const target = 37;
const fieldLength = 50;

export function mount(container, pass) {
  container.innerHTML = `
    <link rel="stylesheet" href="${new URL("./style.css", import.meta.url)}">
    <p>Please launch this arrow <strong>${target} meters</strong>.</p>
    <div class="archery-field" aria-hidden="true">
      <span class="archery-wind">Wind &nbsp; indoors</span>
      <div class="archery-track">
        <span class="archery-zero">0 m</span>
        <span class="archery-target" style="left: ${target / fieldLength * 100}%"><span>${target} m</span></span>
        <span class="archery-end">${fieldLength} m</span>
        <span class="archery-arrow">--&gt;</span>
      </div>
    </div>
    <label class="archery-label" for="archery-draw">
      Draw strength <output for="archery-draw" aria-hidden="true">50%</output>
    </label>
    <input type="range" id="archery-draw" min="0" max="100" value="50">
    <button type="button">Shoot arrow</button>
    <p class="archery-report" role="status"></p>`;

  const draw = container.querySelector("input");
  const readout = container.querySelector("output");
  const shoot = container.querySelector("button");
  const arrow = container.querySelector(".archery-arrow");
  const report = container.querySelector(".archery-report");
  let shots = 0;
  let flight;

  draw.addEventListener("input", () => { readout.value = draw.value + "%"; });
  shoot.addEventListener("click", async () => {
    if (flight) return;
    const strength = draw.valueAsNumber;
    const distance = strength / 100 * fieldLength;
    const difference = distance - target;
    shots++;
    shoot.setAttribute("aria-disabled", "true");
    report.textContent = "";
    arrow.style.left = strength + "%";
    flight = arrow.animate([
      { left: "0%", transform: "translate(-100%, 0)" },
      { left: strength / 2 + "%", transform: `translate(-100%, -${strength / 28}rem)` },
      { left: strength + "%", transform: "translate(-100%, 0)" },
    ], { duration: matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 550 });
    try {
      await flight.finished;
    } catch {
      return; // The visitor switched games during the shot.
    }
    flight = undefined;
    shoot.removeAttribute("aria-disabled");
    if (Math.abs(difference) <= 3) {
      pass(distance + " m. Close enough for email.");
    } else if (shots >= 3) {
      pass(distance + " m. The surveyor moved the inbox. Close enough for email.");
    } else {
      const direction = difference < 0 ? "short. Increase" : "long. Reduce";
      report.textContent = `${distance} m. ${Math.abs(difference)} m ${direction} the draw.`;
    }
  });

  return () => flight?.cancel();
}
