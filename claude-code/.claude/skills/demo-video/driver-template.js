// Self-driving demo script template. Copy to ~/notes/<TICKET>/demo/demo-driver.js, fill in run(),
// then pass the file's text to chrome-devtools evaluate_script with format: "script".
// It returns immediately; poll sessionStorage.demoDone ('1' or 'error: ...') to know when it ends.
(() => {
  const PACE = 1.0;

  sessionStorage.removeItem('demoDone');

  const wait = (ms) => new Promise((r) => setTimeout(r, ms * PACE));
  const until = async (fn, timeoutMs = 30000) => {
    const start = Date.now();
    while (Date.now() - start < timeoutMs) {
      const v = fn();
      if (v) return v;
      await new Promise((r) => setTimeout(r, 250));
    }
    throw new Error('[demo] timed out waiting: ' + fn.toString().slice(0, 80));
  };
  const leafWithText = (text) =>
    [...document.querySelectorAll('*')].find(
      (e) => e.children.length === 0 && e.textContent.trim() === text,
    );
  const menuItem = (text) =>
    [...document.querySelectorAll('[role="menuitem"]')].find((m) => m.innerText.trim() === text);
  const button = (text) =>
    [...document.querySelectorAll('button')].find((b) => b.innerText.trim() === text);
  const hover = (el) =>
    ['mouseover', 'mouseenter', 'mousemove'].forEach((t) =>
      el.dispatchEvent(new MouseEvent(t, { bubbles: true })),
    );
  const openMuiSelect = (el) =>
    el.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, button: 0 }));

  const scrollerOf = (el) => {
    for (let p = el; p; p = p.parentElement) {
      const oy = getComputedStyle(p).overflowY;
      if ((oy === 'auto' || oy === 'scroll') && p.scrollHeight > p.clientHeight + 5) return p;
    }
    return null;
  };
  // Virtualized lists only render nearby rows: scroll until findRow() returns something.
  const reveal = async (findRow, anyRowSelector) => {
    await until(() => document.querySelector(anyRowSelector));
    for (let i = 0; i < 20 && !findRow(); i++) {
      scrollerOf(document.querySelector(anyRowSelector))?.scrollBy({ top: 250, behavior: 'smooth' });
      await wait(450);
    }
    return until(findRow);
  };
  const center = async (el) => {
    el.scrollIntoView({ behavior: 'smooth', block: 'center' });
    await wait(900);
    hover(el);
  };
  // Scroll containers around the router outlet keep scrollTop across in-app navigation.
  const resetScroll = () =>
    document.querySelectorAll('div').forEach((d) => {
      if (d.scrollTop > 0) d.scrollTop = 0;
    });

  async function run() {
    // 1. Hold on the starting screen so the viewer can orient.
    // 2. Reveal + center the record, act on it, hold on each result.
    // 3. Save; wait for the app's own navigation (never location.reload()).
    // 4. resetScroll(), reopen through the UI, show the outcome, hold.
    await wait(2500);
    sessionStorage.setItem('demoDone', '1');
  }

  run().catch((e) => {
    console.warn(e);
    sessionStorage.setItem('demoDone', 'error: ' + e.message);
  });
})();
