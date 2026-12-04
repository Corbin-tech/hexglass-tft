export function with_request_deadline(run) {
  const { fetch, setTimeout, clearTimeout } = globalThis;
  let callback;
  let signal;
  let millis;
  let cleared = false;
  let dispatched = 0;
  globalThis.setTimeout = (fn, delay) => {
    callback = fn;
    millis = delay;
    return 1;
  };
  globalThis.clearTimeout = () => { cleared = true; };
  globalThis.fetch = (request) => {
    signal = request.signal;
    return new Promise(() => {});
  };
  try {
    run(() => { callback(); callback(); }, () => { dispatched++; });
    return millis === 10000 && signal.aborted && cleared && dispatched === 1;
  } finally {
    Object.assign(globalThis, { fetch, setTimeout, clearTimeout });
  }
}
