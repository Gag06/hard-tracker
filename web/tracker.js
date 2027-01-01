// Saves progress and photos in this browser. Nothing is uploaded anywhere.
(() => {
  const KEY = 'hard_tracker_state';
  const openDb = () => new Promise((ok, bad) => {
    const r = indexedDB.open('hard_tracker', 1);
    r.onupgradeneeded = () => r.result.createObjectStore('photos');
    r.onsuccess = () => ok(r.result);
    r.onerror = () => bad(r.error);
  });
  const run = async (mode, fn) => {
    const db = await openDb();
    try {
      return await new Promise((ok, bad) => {
        const tx = db.transaction('photos', mode);
        const req = fn(tx.objectStore('photos'));
        tx.oncomplete = () => ok(req.result ?? null);
        tx.onerror = tx.onabort = () => bad(tx.error);
      });
    } finally { db.close(); }
  };
  const shrink = async (file) => {
    const url = URL.createObjectURL(file);
    try {
      const img = new Image();
      img.src = url;
      await img.decode();
      const s = Math.min(1, 1000 / Math.max(img.naturalWidth, img.naturalHeight));
      const c = document.createElement('canvas');
      c.width = Math.round(img.naturalWidth * s);
      c.height = Math.round(img.naturalHeight * s);
      c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
      return c.toDataURL('image/jpeg', 0.8);
    } finally { URL.revokeObjectURL(url); }
  };
  window.trackerStore = {
    load: () => localStorage.getItem(KEY),
    save: (json) => localStorage.setItem(KEY, json),
    getPhoto: (key) => run('readonly', (s) => s.get(key)),
    // Mirrors a saved photo left to right, saves it, returns it.
    flipPhoto: async (key) => {
      const img = new Image();
      img.src = await run('readonly', (s) => s.get(key));
      await img.decode();
      const c = document.createElement('canvas');
      c.width = img.naturalWidth;
      c.height = img.naturalHeight;
      const g = c.getContext('2d');
      g.translate(c.width, 0);
      g.scale(-1, 1);
      g.drawImage(img, 0, 0);
      const data = c.toDataURL('image/jpeg', 0.9);
      await run('readwrite', (s) => s.put(data, key));
      return data;
    },
    // Opens the camera/photo picker, saves the photo, returns it (null if cancelled).
    pickPhoto: (key) => new Promise((ok, bad) => {
      const input = document.createElement('input');
      input.type = 'file';
      input.accept = 'image/*';
      input.style.display = 'none';
      document.body.appendChild(input);
      const done = (fn, v) => { input.remove(); fn(v); };
      input.addEventListener('cancel', () => done(ok, null));
      input.addEventListener('change', async () => {
        try {
          const file = input.files[0];
          if (!file) return done(ok, null);
          const data = await shrink(file);
          await run('readwrite', (s) => s.put(data, key));
          done(ok, data);
        } catch (e) { done(bad, e); }
      });
      input.click();
    }),
  };
})();
