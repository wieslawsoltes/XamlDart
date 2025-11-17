(function () {
  const vscode = acquireVsCodeApi();
  const state = {
    panelId: (window.previewBootstrap && window.previewBootstrap.panelId) || '',
    frame: null,
    pending: [],
  };

  function postToFrame(kind, payload) {
    const envelope = {
      kind,
      panelId: state.panelId,
      payload: payload || {},
    };
    if (!state.frame || !state.frame.contentWindow) {
      state.pending.push(envelope);
      return;
    }
    state.frame.contentWindow.postMessage(JSON.stringify(envelope), '*');
  }

  function flushPending() {
    if (!state.frame || !state.frame.contentWindow) {
      return;
    }
    while (state.pending.length) {
      const next = state.pending.shift();
      state.frame.contentWindow.postMessage(JSON.stringify(next), '*');
    }
  }

  window.addEventListener('message', (event) => {
    const data = event.data;
    if (typeof data === 'string') {
      handleFrameMessage(data);
      return;
    }
    if (!data || typeof data !== 'object') {
      return;
    }
    if (data.command === 'preview.bootstrap') {
      if (typeof data.panelId === 'string') {
        state.panelId = data.panelId;
      }
      postToFrame('bootstrap', data.payload || {});
    } else if (data.command === 'preview.update') {
      postToFrame('updateDocument', data.payload || {});
    }
  });

  function handleFrameMessage(raw) {
    try {
      const message = JSON.parse(raw);
      if (message.kind === 'ready') {
        flushPending();
      }
      vscode.postMessage(message);
    } catch (error) {
      console.error('Failed to parse preview message', error);
    }
  }

  window.addEventListener('DOMContentLoaded', () => {
    state.frame = document.getElementById('preview-frame');
    if (state.frame) {
      state.frame.addEventListener('load', flushPending);
    }
  });
})();
