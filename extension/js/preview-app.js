// ============================================================================
// Local Twitch Player & Extension Preview Harness (local_preview.html)
// ============================================================================

const stage = document.getElementById('preview-stage');
const viewSelect = document.getElementById('view-select');
const delaySlider = document.getElementById('delay-slider');
const delayLabel = document.getElementById('delay-label');
const statusLabel = document.getElementById('preview-status');

let currentView = 'component';
let currentIframe = null;

function renderView() {
  const delay = Number(delaySlider.value || 0);
  if (currentView === 'component') {
    stage.innerHTML = `
      <div class="stream-canvas">
        <div class="stream-watermark">SIMULATED 16:9 TWITCH STREAM — MINECRAFT 1.16.1 ALL ADVANCEMENTS</div>
        <iframe id="ext-frame" class="preview-iframe" src="video_component.html?channel=demo-channel&expanded=1&delay=${delay}"></iframe>
      </div>`;
  } else if (currentView === 'obs') {
    stage.innerHTML = `
      <div class="stream-canvas">
        <div class="stream-watermark">SIMULATED 16:9 STREAM — OBS BROWSER SOURCE OVERLAY (ROW)</div>
        <iframe id="ext-frame" class="preview-iframe" src="obs_overlay.html?channel=demo-channel&layout=row"></iframe>
      </div>`;
  } else if (currentView === 'obs-col') {
    stage.innerHTML = `
      <div class="stream-canvas">
        <div class="stream-watermark">SIMULATED 16:9 STREAM — OBS BROWSER SOURCE OVERLAY (COLUMN)</div>
        <iframe id="ext-frame" class="preview-iframe" src="obs_overlay.html?channel=demo-channel&layout=col&bg=pill"></iframe>
      </div>`;
  } else if (currentView === 'panel') {
    stage.innerHTML = `
      <div class="panel-preview-frame">
        <iframe id="ext-frame" class="preview-iframe" src="panel.html?channel=demo-channel&delay=${delay}"></iframe>
      </div>`;
  } else {
    stage.innerHTML = `
      <div class="config-preview-frame">
        <iframe id="ext-frame" class="preview-iframe" src="config.html?channel=demo-channel"></iframe>
      </div>`;
  }
  currentIframe = document.getElementById('ext-frame');
}

async function sendDemoCommand(command) {
  try {
    const resp = await fetch(`/api/demo/demo-channel/${command}`, { method: 'POST' });
    const data = await resp.json();
    statusLabel.textContent = data.sent
      ? `Sent ${command} to Demo Companion`
      : 'Start Companion (--demo) to use demo controls';
  } catch {
    statusLabel.textContent = 'Could not reach EBS';
  }
}

viewSelect.addEventListener('change', () => {
  currentView = viewSelect.value;
  renderView();
});

delaySlider.addEventListener('input', () => {
  const sec = Number(delaySlider.value || 0);
  delayLabel.textContent = `${sec}s`;
  currentIframe?.contentWindow?.postMessage({ type: 'SET_SIMULATED_DELAY', seconds: sec }, '*');
});

document.getElementById('btn-demo-step').addEventListener('click', () => sendDemoCommand('demo_step'));
document.getElementById('btn-demo-pause').addEventListener('click', () => sendDemoCommand('demo_pause'));
document.getElementById('btn-demo-reset').addEventListener('click', () => sendDemoCommand('demo_reset'));

renderView();
