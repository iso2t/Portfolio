const roadHeight = 46;
const curb = 40;
const parkedRow = 34;
const neighbors = [21, 80];
const bay = { left: 33, right: 67 };
const halfLength = 8;
const halfWidth = 4;
const start = { x: 79, y: 15, angle: 0 };
const heightPercent = y => (100 * y / roadHeight) + "%";

function obstruction({ x, y, angle }) {
  const radians = angle * Math.PI / 180;
  const cos = Math.cos(radians);
  const sin = Math.sin(radians);
  const reachX = halfLength * Math.abs(cos) + halfWidth * Math.abs(sin);
  const reachY = halfLength * Math.abs(sin) + halfWidth * Math.abs(cos);
  if (y + reachY > curb) return "The curb has vetoed that maneuver. Try countersteering.";
  if (x - reachX < 0 || y - reachY < 0) return "You’re leaving the exam. Pull forward to undo a step.";

  // Check both cars' axes so an angled bumper can clear the corner of a parked car.
  for (const parkedX of neighbors) {
    const dx = parkedX - x;
    const dy = parkedRow - y;
    if (Math.abs(dx) < halfLength + reachX && Math.abs(dy) < halfWidth + reachY &&
        Math.abs(dx * cos + dy * sin) < halfLength + reachX &&
        Math.abs(dy * cos - dx * sin) < halfWidth + reachY) {
      return "That ampersand would like your insurance details. Pull forward and try again.";
    }
  }
}

function parked({ x, y, angle }) {
  return angle === 0 && Math.abs(y - parkedRow) <= 3 &&
    x - halfLength >= bay.left && x + halfLength <= bay.right;
}

export function mount(container, pass) {
  const street = `
    <div class="parking-road">
      <span class="parking-curb" style="top:${heightPercent(curb)}"></span>
      <span class="parking-bay" style="left:${bay.left}%; width:${bay.right - bay.left}%; bottom:${heightPercent(roadHeight - curb)}"></span>
      ${neighbors.map(x => `<span class="parking-car" style="left:${x}%; top:${heightPercent(parkedRow)}">&amp;</span>`).join("")}
      <span class="parking-car parking-at">@</span>
    </div>`;
  container.innerHTML = `
    <link rel="stylesheet" href="${new URL("./style.css", import.meta.url)}">
    <p>Please parallel park the <strong>@</strong> between the two ampersands.</p>
    <div class="parking-display" aria-hidden="true" style="--road-ratio:100 / ${roadHeight}; --car-length:${2 * halfLength}%; --car-width:${heightPercent(2 * halfWidth)}">
      ${street}
      <div class="parking-camera">Backup camera${street}</div>
    </div>
    <div class="parking-controls">
      <div class="parking-moves">
        <button type="button" value="back">Back in</button>
        <button type="button" value="steer">Countersteer</button>
        <button type="button" value="forward" disabled>Pull forward</button>
      </div>
      <button type="button" value="park" hidden>Set handbrake</button>
    </div>
    <p class="parking-report" role="status"></p>`;

  const display = container.querySelector(".parking-display");
  const controls = container.querySelector(".parking-controls");
  const moves = controls.querySelector(".parking-moves");
  const forward = controls.querySelector('[value="forward"]');
  const brake = controls.querySelector('[value="park"]');
  const report = container.querySelector(".parking-report");
  const path = [start];

  function render() {
    const pose = path.at(-1);
    display.style.setProperty("--at-x", pose.x + "%");
    display.style.setProperty("--at-y", heightPercent(pose.y));
    display.style.setProperty("--at-angle", pose.angle + "deg");
    if (path.length === 1 && document.activeElement === forward) {
      controls.querySelector('[value="back"]').focus({ preventScroll: true });
    }
    forward.disabled = path.length === 1;
    const ready = parked(pose);
    moves.hidden = ready;
    brake.hidden = !ready;
    if (ready) {
      report.textContent = "Parallel enough. Set the handbrake to make it official.";
      brake.focus({ preventScroll: true });
    } else if (pose.x < bay.left + halfLength || pose.angle > 0) {
      report.textContent = "Wide of the space. Pull forward to retrace your last move.";
    } else if (pose.y >= 29) {
      report.textContent = "The nose is sticking out. Countersteer a little more.";
    } else if (pose.y >= 23) {
      report.textContent = "The rear is in the space. Countersteer to bring the nose around.";
    } else {
      report.textContent = path.length === 1
        ? "Beside the front ampersand. Back in toward the curb."
        : "Still in the lane. Keep backing in.";
    }
  }

  function reverse(turn) {
    let pose = path.at(-1);
    // Inspect the arc before committing the move. Pulling forward retraces it.
    for (let step = 0; step < 4; step++) {
      const angle = Math.max(-60, Math.min(60, pose.angle + turn * 7.5));
      const midpoint = (pose.angle + angle) * Math.PI / 360;
      pose = { x: pose.x - 2.5 * Math.cos(midpoint), y: pose.y - 2.5 * Math.sin(midpoint), angle };
      const message = obstruction(pose);
      if (message) {
        report.textContent = message;
        return;
      }
    }
    path.push(pose);
    render();
  }

  function maneuver(event) {
    switch (event.target.value) {
      case "back": reverse(-1); break;
      case "steer": reverse(1); break;
      case "forward":
        if (path.length > 1) path.pop();
        render();
        break;
      case "park":
        if (parked(path.at(-1))) pass("Parking validated. Your @ is licensed for use in an email address.");
        break;
    }
  }

  controls.addEventListener("click", maneuver);
  render();
  return () => controls.removeEventListener("click", maneuver);
}
