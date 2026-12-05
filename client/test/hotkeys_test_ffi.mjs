export function simulate_omnibox_return_focus(capture) {
  const originalDocument = globalThis.document;
  const originalFrame = globalThis.requestAnimationFrame;
  const doc = { body: {}, documentElement: {} };
  const target = name => ({
    name,
    isConnected: true,
    focus() { doc.activeElement = this; },
  });
  const query = target("query");
  const search = target("search");
  const omnibox = target("omnibox");
  doc.querySelector = selector =>
    selector === '[data-test-id="open-omnibox-btn"]' ? search : null;
  globalThis.document = doc;
  globalThis.requestAnimationFrame = callback => callback();

  try {
    function restoreFrom(start, remove = false) {
      doc.activeElement = start;
      const restore = capture();
      doc.activeElement = omnibox;
      if (remove) start.isConnected = false;
      restore();
      return doc.activeElement.name;
    }
    return [restoreFrom(query), restoreFrom(doc.body), restoreFrom(query, true)];
  } finally {
    globalThis.document = originalDocument;
    globalThis.requestAnimationFrame = originalFrame;
  }
}
